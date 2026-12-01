import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/basic/navigator.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/comic_download_screen.dart';

/// Shared native regression captures the same states asserted by widget tests.
Future<void> Function(String name, WidgetTester tester)? downloadCheckpoint;

const _channel = MethodChannel('methods');
const _albumId = 9200;
const _firstChapter = 9201;
const _startKey = ValueKey('start-download');

AlbumResponse _album({
  int chapterCount = 8,
  bool noSeries = false,
  List<String>? titles,
}) => AlbumResponse.fromJson({
  'id': _albumId,
  'name': '山海之间 · A Journey Beyond the Horizon',
  'author': ['山间工作室'],
  'images': <Object>[],
  'description': 'A synthetic download selection fixture.',
  'total_views': 200,
  'likes': 12,
  'series': noSeries
      ? <Object>[]
      : List.generate(
          titles?.length ?? chapterCount,
          (index) => {
            'id': _firstChapter + index,
            'sort': '${index + 1}',
            'name': titles != null
                ? titles[index]
                : index == 0
                ? '春山的来信 — A long chapter title that should wrap without hiding its download status'
                : '山海之间 · Chapter ${index + 1}',
          },
        ),
  'series_id': _albumId,
  'comment_total': 0,
  'tags': ['冒险'],
  'works': ['山海之间'],
  'related_list': <Object>[],
  'liked': false,
  'is_favorite': false,
});

String _response(Object? data, {String error = ''}) => jsonEncode({
  'error_message': error,
  'response_data': data is String ? data : jsonEncode(data),
});

class _DownloadFixture {
  AlbumResponse album = _album();
  final statuses = <int, int?>{};
  final progress = <int, ({int downloaded, int total})>{};
  final submissions = <Map<String, dynamic>>[];
  int loadCalls = 0;
  int createCalls = 0;
  int loadFailures = 0;
  int createFailures = 0;
  Completer<void>? loadGate;
  Completer<void>? createGate;

  Map<String, dynamic> get _albumMetadata => {
    'id': album.id,
    'name': album.name,
    'author': album.author,
    'tags': album.tags,
    'works': album.works,
    'description': album.description,
  };

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    switch (request['method']) {
      case 'download_by_id':
        loadCalls++;
        await loadGate?.future;
        if (loadFailures > 0) {
          loadFailures--;
          return _response('', error: 'Synthetic status failure');
        }
        if (statuses.isEmpty) return _response(null);
        return _response({
          'album': _albumMetadata,
          'chapters': statuses.entries.map((entry) {
            final matching = album.series.where((item) => item.id == entry.key);
            final chapter = matching.isEmpty ? null : matching.first;
            return {
              'id': entry.key,
              'name': chapter?.name ?? album.name,
              'sort': chapter?.sort ?? '1',
              if (entry.value != null) 'dl_status': entry.value,
              if (progress[entry.key] case final counts?) ...{
                'downloaded_images': counts.downloaded,
                'total_images': counts.total,
              },
            };
          }).toList(),
        });
      case 'create_download':
        createCalls++;
        final payload = Map<String, dynamic>.from(
          jsonDecode(request['params'] as String) as Map,
        );
        await createGate?.future;
        if (createFailures > 0) {
          createFailures--;
          return _response('', error: 'Synthetic create failure');
        }
        submissions.add(payload);
        for (final chapter in payload['chapters'] as List) {
          statuses[chapter['id'] as int] = 0;
        }
        return _response('');
      default:
        throw StateError('Unexpected download operation: ${request['method']}');
    }
  }
}

Future<void> _pumpPage(
  WidgetTester tester,
  _DownloadFixture fixture, {
  Size size = const Size(420, 900),
  bool dark = false,
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool boldText = false,
  bool settle = true,
}) async {
  await tester.binding.setSurfaceSize(size);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      navigatorObservers: [routeObserver],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          boldText: boldText,
        ),
        child: RepaintBoundary(
          key: const ValueKey('download-selection-preview'),
          child: child!,
        ),
      ),
      home: ComicDownloadScreen(fixture.album),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Finder _chapter(int id) => find.byKey(ValueKey('download-chapter-$id'));

Finder _chapterLabel(int id, String label) =>
    find.descendant(of: _chapter(id), matching: find.text(label));

Semantics _chapterSemantics(WidgetTester tester, int id) => tester
    .widgetList<Semantics>(
      find.ancestor(of: _chapter(id), matching: find.byType(Semantics)),
    )
    .firstWhere((widget) => widget.properties.selected != null);

CircularProgressIndicator _progressRing(WidgetTester tester, int id) =>
    tester.widget<CircularProgressIndicator>(
      find.byKey(ValueKey('download-progress-$id')),
    );

FilledButton _startButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(_startKey));

Future<void> _selectChapter(WidgetTester tester, int id) async {
  await tester.ensureVisible(_chapter(id));
  await tester.pumpAndSettle();
  await tester.tap(_chapter(id));
  await tester.pumpAndSettle();
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _DownloadFixture fixture;
  setUp(() {
    fixture = _DownloadFixture();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, fixture.handle);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  for (final width in [390.0, 700.0, 1100.0]) {
    testWidgets(
      'existing downloads are labelled and excluded from selection at $width',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          fixture.statuses.addAll({9201: 1, 9202: 0, 9203: null});
          fixture.progress[9202] = (downloaded: 9, total: 20);
          await _pumpPage(tester, fixture, size: Size(width, 900));
          expect(_chapterLabel(9201, 'Downloaded'), findsOneWidget);
          expect(_chapterLabel(9202, 'Downloading · 45%'), findsOneWidget);
          expect(_progressRing(tester, 9202).value, .45);
          final first = tester.getRect(_chapter(9201));
          final second = tester.getRect(_chapter(9202));
          // Native fonts and the widget test font have different metrics.
          // Both must use the real next chip width and keep rows ordered.
          if ((first.top - second.top).abs() < 1) {
            expect(second.left - first.right, closeTo(8, 1));
          } else {
            expect(first.left, closeTo(second.left, 1));
            expect(first.bottom, lessThan(second.top));
            expect(
              first.width,
              closeTo(
                width < 600 ? width - 24 : (width > 1040 ? 1008 : width - 32),
                1,
              ),
            );
          }
          expect(find.byType(Checkbox), findsNothing);
          expect(find.byIcon(Icons.check_box_rounded), findsNothing);
          expect(
            find.byIcon(Icons.check_box_outline_blank_rounded),
            findsNothing,
          );
          for (final id in [9201, 9202, 9203]) {
            expect(tester.widget<InkWell>(_chapter(id)).onTap, isNull);
          }
          expect(_startButton(tester).onPressed, isNull);
          final buttonMaterial = find.descendant(
            of: find.byKey(_startKey),
            matching: find.byType(Material),
          );
          final disabledBackground = tester
              .widget<Material>(buttonMaterial)
              .color;
          expect(disabledBackground, isNotNull);
          await tester.tap(find.text('Select available'));
          await tester.pumpAndSettle();
          expect(_chapterSemantics(tester, 9204).properties.selected, isTrue);
          final selectedColor = tester
              .widget<Material>(
                find
                    .ancestor(
                      of: _chapter(9204),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .color;
          expect(selectedColor, isNotNull);
          expect(find.text('Clear selection'), findsOneWidget);
          final enabledBackground = tester
              .widget<Material>(buttonMaterial)
              .color;
          expect(enabledBackground, isNotNull);
          expect(enabledBackground, isNot(disabledBackground));
          await tester.tap(find.text('Clear selection'));
          await tester.pumpAndSettle();
          expect(_startButton(tester).onPressed, isNull);
          expect(
            tester.widget<Material>(buttonMaterial).color,
            disabledBackground,
          );
          expect(_chapterSemantics(tester, 9204).properties.selected, isFalse);
          await _selectChapter(tester, 9204);
          expect(_chapterSemantics(tester, 9204).properties.selected, isTrue);
          expect(
            tester.getSemantics(_chapter(9204)),
            isSemantics(isSelected: true, isButton: true, hasTapAction: true),
          );
          await downloadCheckpoint?.call(
            width < 600
                ? 'download-compact-light-statuses'
                : width < 760
                ? 'download-medium-light-statuses'
                : 'download-wide-light-statuses',
            tester,
          );
        } finally {
          semantics.dispose();
        }
        await _finish(tester);
      },
    );
  }

  for (final scenario in [
    (width: 320.0, bold: false),
    (width: 390.0, bold: false),
    (width: 1100.0, bold: false),
    (width: 390.0, bold: true),
  ]) {
    final width = scenario.width;
    testWidgets(
      'short chapter chips flow and select without reflow at $width${scenario.bold ? ' bold' : ''}',
      (tester) async {
        fixture.album = _album(titles: List.filled(83, ''));
        await _pumpPage(
          tester,
          fixture,
          size: Size(width, 844),
          locale: const Locale('zh'),
          boldText: scenario.bold,
        );
        final first = tester.getRect(_chapter(9201));
        final second = tester.getRect(_chapter(9202));
        expect(first.top, closeTo(second.top, .01));
        expect(first.right, lessThan(second.left));
        expect(first.height, greaterThanOrEqualTo(48));
        expect(find.text('83 个章节'), findsNothing);
        expect(find.text('83 个章节可下载'), findsOneWidget);
        final before = tester
            .widget<Material>(
              find
                  .ancestor(of: _chapter(9201), matching: find.byType(Material))
                  .first,
            )
            .color;
        await tester.tap(_chapter(9201));
        await tester.pumpAndSettle();
        expect(tester.getRect(_chapter(9201)), first);
        expect(tester.getRect(_chapter(9202)), second);
        final after = tester
            .widget<Material>(
              find
                  .ancestor(of: _chapter(9201), matching: find.byType(Material))
                  .first,
            )
            .color;
        expect(after, isNot(before));
        expect(_chapterSemantics(tester, 9201).properties.selected, isTrue);
        await downloadCheckpoint?.call(
          'download-fluid-numbered-${width.toInt()}${scenario.bold ? '-bold' : ''}',
          tester,
        );
        await _finish(tester);
      },
    );
  }

  for (final width in [320.0, 1100.0]) {
    testWidgets('short before overlong chapter fills its own row at $width', (
      tester,
    ) async {
      fixture.album = _album(
        titles: ['', List.filled(18, 'A long chapter title').join(' '), '', ''],
      );
      await _pumpPage(tester, fixture, size: Size(width, 1000), dark: true);
      final first = tester.getRect(_chapter(9201));
      final long = tester.getRect(_chapter(9202));
      expect(first.width, closeTo(width < 600 ? width - 24 : 1008, .01));
      expect(long.width, closeTo(first.width, .01));
      expect(long.left, first.left);
      expect(long.top, greaterThan(first.bottom));
      expect(tester.takeException(), isNull);
      await downloadCheckpoint?.call(
        'download-fluid-singleton-${width.toInt()}',
        tester,
      );
      await _finish(tester);
    });
  }

  testWidgets('confirmation submits once and immediately excludes new tasks', (
    tester,
  ) async {
    fixture.album = _album(chapterCount: 3);
    fixture.createGate = Completer<void>();
    await _pumpPage(tester, fixture);
    await _selectChapter(tester, 9201);
    await _selectChapter(tester, 9202);
    await tester.tap(find.byKey(_startKey));
    await tester.pump();
    await tester.pump();
    expect(fixture.createCalls, 1);
    expect(_startButton(tester).onPressed, isNull);
    await tester.tap(find.byKey(_startKey));
    await tester.pump();
    expect(fixture.createCalls, 1);
    await downloadCheckpoint?.call('download-submitting-compact', tester);
    fixture.createGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(ComicDownloadScreen), findsOneWidget);
    expect(find.text('Download started · 2 chapters added'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const ValueKey('feedback-bubble'))).bottom,
      lessThan(tester.getRect(find.byKey(_startKey)).top),
      reason: 'Download feedback must leave the fixed submit control visible.',
    );
    expect(_chapterLabel(9201, 'Queued'), findsOneWidget);
    expect(_chapterLabel(9202, 'Queued'), findsOneWidget);
    expect(_startButton(tester).onPressed, isNull);
    expect(tester.widget<InkWell>(_chapter(9201)).onTap, isNull);
    expect(fixture.submissions.single['chapters'], [
      {'id': 9201, 'name': fixture.album.series[0].name, 'sort': '1'},
      {'id': 9202, 'name': fixture.album.series[1].name, 'sort': '2'},
    ]);
    await downloadCheckpoint?.call('download-started-compact-bubble', tester);
    await _finish(tester);
  });

  testWidgets('failed creation preserves selection and allows retry', (
    tester,
  ) async {
    fixture.album = _album(chapterCount: 2);
    fixture.createFailures = 1;
    await _pumpPage(tester, fixture, dark: true);
    await _selectChapter(tester, 9201);
    await tester.tap(find.byKey(_startKey));
    await tester.pumpAndSettle();
    expect(_chapterSemantics(tester, 9201).properties.selected, isTrue);
    expect(_startButton(tester).onPressed, isNotNull);
    expect(fixture.submissions, isEmpty);
    expect(find.byKey(const ValueKey('feedback-bubble')), findsOneWidget);
    await downloadCheckpoint?.call('download-create-error-dark', tester);
    await tester.tap(find.byKey(_startKey));
    await tester.pumpAndSettle();
    expect(fixture.createCalls, 2);
    expect(fixture.submissions, hasLength(1));
    expect(_chapterLabel(9201, 'Queued'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('initial status failure blocks submission until retry succeeds', (
    tester,
  ) async {
    fixture.loadFailures = 1;
    await _pumpPage(tester, fixture);
    expect(find.text('Retry'), findsOneWidget);
    expect(_startButton(tester).onPressed, isNull);
    expect(fixture.createCalls, 0);
    await downloadCheckpoint?.call('download-status-error', tester);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(tester.widget<InkWell>(_chapter(9201)).onTap, isNotNull);
    expect(fixture.loadCalls, 2);
    await _finish(tester);
  });

  testWidgets('pending status load and late disposal remain safe', (
    tester,
  ) async {
    fixture.loadGate = Completer<void>();
    await _pumpPage(tester, fixture, settle: false);
    expect(_startButton(tester).onPressed, isNull);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await downloadCheckpoint?.call('download-status-loading', tester);
    await _finish(tester);
    fixture.loadGate!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'confirmation rechecks tasks and submits only remaining chapters',
    (tester) async {
      fixture.album = _album(chapterCount: 3);
      await _pumpPage(tester, fixture);
      await _selectChapter(tester, 9201);
      await _selectChapter(tester, 9202);
      fixture.statuses[9201] = 1;
      await tester.tap(find.byKey(_startKey));
      await tester.pumpAndSettle();
      expect(fixture.loadCalls, greaterThanOrEqualTo(2));
      expect(
        (fixture.submissions.single['chapters'] as List).map((e) => e['id']),
        [9202],
      );
      expect(_chapterLabel(9201, 'Downloaded'), findsOneWidget);
      expect(_chapterLabel(9202, 'Queued'), findsOneWidget);
      await _finish(tester);
    },
  );

  testWidgets(
    'confirmation skips creation when all selected tasks already exist',
    (tester) async {
      fixture.album = _album(chapterCount: 1);
      await _pumpPage(tester, fixture);
      await _selectChapter(tester, 9201);
      fixture.statuses[9201] = 0;
      await tester.tap(find.byKey(_startKey));
      await tester.pumpAndSettle();
      expect(fixture.createCalls, 0);
      expect(_startButton(tester).onPressed, isNull);
      expect(_chapterLabel(9201, 'Queued'), findsOneWidget);
      await _finish(tester);
    },
  );

  testWidgets('a failed preflight keeps selection and never creates a task', (
    tester,
  ) async {
    fixture.album = _album(chapterCount: 2);
    await _pumpPage(tester, fixture);
    await _selectChapter(tester, 9201);
    fixture.loadFailures = 1;
    await tester.tap(find.byKey(_startKey));
    await tester.pumpAndSettle();
    expect(fixture.createCalls, 0);
    expect(_chapterSemantics(tester, 9201).properties.selected, isTrue);
    expect(_startButton(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(_startKey));
    await tester.pumpAndSettle();
    expect(fixture.submissions, hasLength(1));
    await _finish(tester);
  });

  testWidgets(
    'manual and automatic refresh show real progress then completion',
    (tester) async {
      fixture.album = _album(chapterCount: 2);
      fixture.statuses[9201] = 0;
      fixture.progress[9201] = (downloaded: 1, total: 4);
      await _pumpPage(tester, fixture);
      expect(_chapterLabel(9201, 'Downloading · 25%'), findsOneWidget);
      expect(_progressRing(tester, 9201).value, .25);
      expect(
        find.descendant(
          of: _chapter(9201),
          matching: find.byIcon(Icons.arrow_downward_rounded),
        ),
        findsOneWidget,
      );
      fixture.progress[9201] = (downloaded: 3, total: 4);
      fixture.loadGate = Completer<void>();
      // Deliver both taps before rebuilding the disabled toolbar state.
      await tester.tap(find.byTooltip('Refresh download status'));
      await tester.tap(find.byTooltip('Refresh download status'));
      await tester.pump();
      expect(fixture.loadCalls, 2);
      await tester.pump(const Duration(seconds: 3));
      expect(
        fixture.loadCalls,
        2,
        reason: 'Polling must not overlap a pending manual refresh.',
      );
      fixture.loadGate!.complete();
      await tester.pumpAndSettle();
      expect(_chapterLabel(9201, 'Downloading · 75%'), findsOneWidget);
      expect(_progressRing(tester, 9201).value, .75);
      fixture.statuses[9201] = 1;
      fixture.progress[9201] = (downloaded: 4, total: 4);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(_chapterLabel(9201, 'Downloaded'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('download-progress-9201')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: _chapter(9201),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(tester.widget<InkWell>(_chapter(9201)).onTap, isNull);
      expect(tester.widget<InkWell>(_chapter(9202)).onTap, isNotNull);
      final completedCalls = fixture.loadCalls;
      await tester.pump(const Duration(seconds: 4));
      expect(
        fixture.loadCalls,
        completedCalls,
        reason: 'Completed tasks need no further polling.',
      );
      await _finish(tester);
    },
  );

  testWidgets(
    'automatic refresh pauses offscreen or inactive and stops after disposal',
    (tester) async {
      fixture.album = _album(chapterCount: 2);
      fixture.statuses[9201] = 0;
      fixture.progress[9201] = (downloaded: 2, total: 10);
      await _pumpPage(tester, fixture);
      final initialCalls = fixture.loadCalls;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await tester.pump(const Duration(seconds: 6));
      expect(fixture.loadCalls, initialCalls);
      fixture.progress[9201] = (downloaded: 7, total: 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(_progressRing(tester, 9201).value, .7);
      expect(fixture.loadCalls, greaterThan(initialCalls));
      final navigator = Navigator.of(tester.element(_chapter(9201)));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                const Scaffold(body: Text('Covered selection page')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final coveredCalls = fixture.loadCalls;
      await tester.pump(const Duration(seconds: 6));
      expect(fixture.loadCalls, coveredCalls);
      fixture.progress[9201] = (downloaded: 9, total: 10);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(_progressRing(tester, 9201).value, .9);
      await _finish(tester);
      final disposedCalls = fixture.loadCalls;
      await tester.pump(const Duration(seconds: 6));
      expect(fixture.loadCalls, disposedCalls);
    },
  );

  testWidgets(
    'returning during a pending refresh rechecks tasks after its stale response',
    (tester) async {
      fixture.album = _album(chapterCount: 1);
      fixture.statuses[9201] = 0;
      await _pumpPage(tester, fixture);
      final staleResponse = Completer<String>();
      var interceptNextLoad = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async {
            final request = jsonDecode(call.arguments as String) as Map;
            if (request['method'] == 'download_by_id' && interceptNextLoad) {
              interceptNextLoad = false;
              fixture.loadCalls++;
              return staleResponse.future;
            }
            return fixture.handle(call);
          });
      await tester.pump(const Duration(seconds: 2));
      expect(fixture.loadCalls, 2);
      final navigator = Navigator.of(tester.element(_chapter(9201)));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Manage downloads')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      fixture.statuses.clear();
      navigator.pop();
      await tester.pumpAndSettle();
      expect(
        fixture.loadCalls,
        2,
        reason: 'Returning must not overlap the pending status request.',
      );
      staleResponse.complete(
        _response({
          'album': fixture._albumMetadata,
          'chapters': [
            {
              'id': 9201,
              'name': fixture.album.series.single.name,
              'sort': '1',
              'dl_status': 1,
            },
          ],
        }),
      );
      await tester.pumpAndSettle();
      expect(
        fixture.loadCalls,
        3,
        reason:
            'A fresh read must replay even when the stale task is completed.',
      );
      expect(_chapterLabel(9201, 'Downloaded'), findsNothing);
      expect(tester.widget<InkWell>(_chapter(9201)).onTap, isNotNull);
      await _selectChapter(tester, 9201);
      expect(_chapterSemantics(tester, 9201).properties.selected, isTrue);
      expect(_startButton(tester).onPressed, isNotNull);
      await _finish(tester);
    },
  );

  testWidgets(
    'failed automatic refresh waits for explicit retry before polling again',
    (tester) async {
      fixture.album = _album(chapterCount: 2);
      fixture.statuses[9201] = 0;
      fixture.progress[9201] = (downloaded: 2, total: 10);
      await _pumpPage(tester, fixture);
      fixture.loadFailures = 1;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      expect(_startButton(tester).onPressed, isNull);
      final failedCalls = fixture.loadCalls;
      await tester.pump(const Duration(seconds: 6));
      expect(fixture.loadCalls, failedCalls);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 2));
      expect(
        fixture.loadCalls,
        failedCalls,
        reason: 'Returning to the page must not retry a failed request without user action.',
      );
      fixture.progress[9201] = (downloaded: 6, total: 10);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(_progressRing(tester, 9201).value, .6);
      expect(find.text('Retry'), findsNothing);
      fixture.statuses[9201] = 1;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(_chapterLabel(9201, 'Downloaded'), findsOneWidget);
      await _finish(tester);
    },
  );

  testWidgets('album without series still exposes one downloadable chapter', (
    tester,
  ) async {
    fixture.album = _album(noSeries: true);
    await _pumpPage(tester, fixture);
    await _selectChapter(tester, _albumId);
    await tester.tap(find.byKey(_startKey));
    await tester.pumpAndSettle();
    expect(
      (fixture.submissions.single['chapters'] as List).map((e) => e['id']),
      [_albumId],
    );
    expect(_chapterLabel(_albumId, 'Queued'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets(
    'late automatic status response cannot overwrite a newly accepted download',
    (tester) async {
      fixture.album = _album(chapterCount: 2);
      fixture.statuses[9201] = 0;
      fixture.progress[9201] = (downloaded: 2, total: 10);
      await _pumpPage(tester, fixture);
      await _selectChapter(tester, 9202);
      final staleResponse = Completer<String>();
      var interceptNextLoad = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async {
            final request = jsonDecode(call.arguments as String) as Map;
            if (request['method'] == 'download_by_id' && interceptNextLoad) {
              interceptNextLoad = false;
              return staleResponse.future;
            }
            return fixture.handle(call);
          });
      await tester.pump(const Duration(seconds: 2));
      expect(interceptNextLoad, isFalse);
      await tester.tap(find.byKey(_startKey));
      await tester.pumpAndSettle();
      expect(fixture.createCalls, 1);
      expect(_chapterLabel(9202, 'Queued'), findsOneWidget);
      staleResponse.complete(_response(null));
      await tester.pumpAndSettle();
      expect(_chapterLabel(9202, 'Queued'), findsOneWidget);
      expect(tester.widget<InkWell>(_chapter(9202)).onTap, isNull);
      expect(_chapterLabel(9201, 'Downloading · 20%'), findsOneWidget);
      await _finish(tester);
    },
  );

  testWidgets('wide dark layout distinguishes all retained task statuses', (
    tester,
  ) async {
    fixture.statuses.addAll({9201: 1, 9202: 0, 9203: 2, 9204: 4, 9205: 3});
    fixture.progress[9202] = (downloaded: 7, total: 16);
    await _pumpPage(tester, fixture, dark: true, size: const Size(1100, 800));
    final first = tester.getRect(_chapter(9201));
    final second = tester.getRect(_chapter(9202));
    if ((first.top - second.top).abs() < 1) {
      expect(second.left - first.right, closeTo(8, 1));
    } else {
      expect(first.left, closeTo(second.left, 1));
      expect(first.bottom, lessThan(second.top));
      expect(first.width, closeTo(1008, 1));
    }
    expect(_chapterLabel(9203, 'Failed'), findsOneWidget);
    expect(_chapterLabel(9204, 'Paused'), findsOneWidget);
    expect(_chapterLabel(9205, 'Deleting'), findsOneWidget);
    for (final id in fixture.statuses.keys) {
      expect(tester.widget<InkWell>(_chapter(id)).onTap, isNull);
    }
    await _selectChapter(tester, 9206);
    expect(_chapterSemantics(tester, 9206).properties.selected, isTrue);
    await downloadCheckpoint?.call('download-wide-dark-statuses', tester);
    await _finish(tester);
  });

  for (final width in [320.0, 390.0, 1100.0]) {
    testWidgets(
      'Chinese large text keeps chips in bounds and the submit action visible at $width',
      (tester) async {
        fixture.album = _album(chapterCount: 30);
        fixture.statuses.addAll({9201: 1, 9202: 0});
        fixture.progress[9202] = (downloaded: 11, total: 20);
        final size = Size(width, 844);
        await _pumpPage(
          tester,
          fixture,
          locale: const Locale('zh'),
          textScale: 1.8,
          size: size,
        );
        expect(_chapterLabel(9201, '已下载'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final firstChapterLeft = tester.getRect(_chapter(9201)).left;
        await downloadCheckpoint?.call(
          'download-large-text-header-${width.toInt()}',
          tester,
        );
        final initialAction = tester.getRect(find.byKey(_startKey));
        await tester.scrollUntilVisible(
          _chapter(9202),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          firstChapterLeft,
          closeTo(tester.getRect(_chapter(9202)).left, 1),
        );
        await tester.scrollUntilVisible(
          _chapter(9203),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await _selectChapter(tester, 9203);
        expect(_chapterSemantics(tester, 9203).properties.selected, isTrue);
        await tester.scrollUntilVisible(
          _chapter(9201),
          -350,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await downloadCheckpoint?.call(
          'download-${width < 600 ? 'compact' : 'wide'}-zh-large-text-${width.toInt()}',
          tester,
        );
        await tester.scrollUntilVisible(
          _chapter(9230),
          450,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(_chapter(9230));
        await tester.pumpAndSettle();
        final action = tester.getRect(find.byKey(_startKey));
        expect(action.top, closeTo(initialAction.top, 1));
        expect(action.bottom, lessThanOrEqualTo(size.height));
        expect(action.left, greaterThanOrEqualTo(0));
        expect(action.right, lessThanOrEqualTo(size.width));
        expect(_startButton(tester).onPressed, isNotNull);
        expect(tester.takeException(), isNull);
        await downloadCheckpoint?.call(
          'download-scrolled-zh-fixed-action-${width.toInt()}',
          tester,
        );
        await _finish(tester);
      },
    );
  }
}
