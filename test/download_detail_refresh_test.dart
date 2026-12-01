import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/comic_reader_screen.dart';
import 'package:jmcomic3/screens/components/chapter_flow.dart';
import 'package:jmcomic3/screens/components/comic_detail_chapters.dart';
import 'package:jmcomic3/screens/download_album_screen.dart';

/// The native wrapper captures the same asserted offline chapter states.
Future<void> Function(String name, WidgetTester tester)?
downloadDetailCheckpoint;

const _channel = MethodChannel('methods');
final _album = DownloadAlbum.fromJson({
  'id': 72001,
  'name': 'Offline fixture',
  'author': '[]',
  'tags': '[]',
  'works': '[]',
  'dl_status': 1,
  'image_count': 2,
  'dled_image_count': 2,
});

class _Observer extends NavigatorObserver {
  Route<dynamic>? last;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) last = route;
  }
}

class _Fixture {
  final observer = _Observer();
  final navigator = GlobalKey<NavigatorState>();
  var chapters = [
    {'id': 72101, 'name': 'First', 'sort': '1'},
    {'id': 72102, 'name': 'Second', 'sort': '2'},
  ];
  int chapter = 72101;
  int page = 0;
  int histories = 0;
  int details = 0;

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    Object? data;
    switch (request['method']) {
      case 'download_by_id':
        details++;
        data = {
          'album': {
            'id': 72001,
            'name': 'Offline fixture',
            'author': [],
            'tags': [],
            'works': [],
          },
          'chapters': chapters,
        };
      case 'find_view_log':
        histories++;
        data = {
          'id': 72001,
          'name': 'Offline fixture',
          'last_view_chapter_id': chapter,
          'last_view_page': page,
          'last_view_time': 0,
        };
      case 'download_album_by_id':
        data = _album.toJson();
      case 'jm_3x4_cover':
        return jsonEncode({
          'error_message': 'Synthetic missing cover',
          'response_data': '',
        });
      default:
        throw StateError('Unexpected operation ${request['method']}');
    }
    return jsonEncode({'error_message': '', 'response_data': jsonEncode(data)});
  }
}

Future<_Fixture> _prepare(
  WidgetTester tester, {
  Size size = const Size(800, 600),
  bool dark = false,
  Locale locale = const Locale('en'),
  double textScale = 1,
  void Function(_Fixture fixture)? configure,
}) async {
  final fixture = _Fixture();
  configure?.call(fixture);
  await tester.binding.setSurfaceSize(size);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, fixture.handle);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    messenger.setMockMethodCallHandler(_channel, null);
    await tester.binding.setSurfaceSize(null);
  });
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: fixture.navigator,
      navigatorObservers: [fixture.observer],
      theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: RepaintBoundary(
          key: const ValueKey('download-detail-preview'),
          child: child!,
        ),
      ),
      home: DownloadAlbumScreen(_album),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

Finder _chapterButton(int id) =>
    find.byKey(ValueKey('download-detail-chapter-$id'));

Semantics _chapterSemantics(WidgetTester tester, int id) => tester
    .widgetList<Semantics>(
      find.ancestor(of: _chapterButton(id), matching: find.byType(Semantics)),
    )
    .firstWhere((widget) => widget.properties.selected != null);

ComicReaderScreen _reader(WidgetTester tester, _Fixture fixture) =>
    (fixture.observer.last as MaterialPageRoute).builder(
      tester.element(find.byType(DownloadAlbumScreen)),
    ) as ComicReaderScreen;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'returning from offline reader reloads history for the next reader entry',
    (tester) async {
      final fixture = await _prepare(tester);
      await tester.tap(find.text('Continue reading'));
      final first = (fixture.observer.last as MaterialPageRoute).builder(
        tester.element(find.byType(DownloadAlbumScreen)),
      ) as ComicReaderScreen;
      expect(first.chapterId, 72101);
      expect(first.initRank, 0);
      fixture.chapter = 72102;
      fixture.page = 5;
      fixture.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(fixture.histories, 2);
      expect(fixture.details, 2);
      await tester.tap(find.text('Continue reading'));
      final second = (fixture.observer.last as MaterialPageRoute).builder(
        tester.element(find.byType(DownloadAlbumScreen)),
      ) as ComicReaderScreen;
      expect(second.chapterId, 72102);
      expect(second.initRank, 5);
      fixture.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('returning from online details reloads newly added chapters', (
    tester,
  ) async {
    final fixture = await _prepare(tester);
    await tester.tap(find.byIcon(Icons.settings_ethernet_outlined));
    fixture.chapters = [
      ...fixture.chapters,
      {'id': 72103, 'name': 'Third', 'sort': '3'},
    ];
    fixture.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('3 - Third'), findsOneWidget);
    expect(fixture.details, 2);
    expect(fixture.histories, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline chapter chips open the chosen ID at page zero', (
    tester,
  ) async {
    final fixture = await _prepare(
      tester,
      configure: (fixture) {
        fixture.page = 12;
        fixture.chapters = [
          {'id': 72102, 'name': 'Second first', 'sort': '2'},
          {'id': 72101, 'name': 'First second', 'sort': '1'},
          {'id': 72103, 'name': 'Third', 'sort': '3'},
        ];
      },
    );
    expect(find.byType(ComicChapterButtons), findsOneWidget);
    expect(find.byType(ChapterFlow), findsOneWidget);
    final panel = tester.getRect(find.byType(ComicChapterButtons));
    final first = tester.getRect(_chapterButton(72102));
    final middle = tester.getRect(_chapterButton(72101));
    final last = tester.getRect(_chapterButton(72103));
    expect(first.top, closeTo(middle.top, .001));
    expect(last.top, closeTo(first.top, .001));
    expect(first.left, closeTo(panel.left + 12, .001));
    expect(last.right, closeTo(panel.right - 12, .001));
    expect(middle.left, greaterThan(first.right));
    expect(last.left, greaterThan(middle.right));
    expect(_chapterSemantics(tester, 72101).properties.selected, isTrue);
    expect(_chapterSemantics(tester, 72103).properties.selected, isFalse);
    await tester.ensureVisible(_chapterButton(72103));
    await tester.tap(_chapterButton(72103));
    final chosen = _reader(tester, fixture);
    expect(chosen.chapterId, 72103);
    expect(chosen.initRank, 0);
    expect(chosen.series.map((chapter) => chapter.id), [72102, 72101, 72103]);
    expect(chosen.loadChapter, isNotNull);
    fixture.chapter = 72103;
    fixture.page = 7;
    fixture.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(fixture.histories, 2);
    expect(fixture.details, 2);
    expect(_chapterSemantics(tester, 72103).properties.selected, isTrue);
    expect(_chapterSemantics(tester, 72101).properties.selected, isFalse);
    await tester.ensureVisible(find.text('Continue reading'));
    await tester.tap(find.text('Continue reading'));
    final resumed = _reader(tester, fixture);
    expect(resumed.chapterId, 72103);
    expect(resumed.initRank, 7);
    fixture.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'removed offline history falls back to the first stored chapter',
    (tester) async {
      final fixture = await _prepare(
        tester,
        configure: (fixture) {
          fixture.chapter = 99999;
          fixture.page = 15;
          fixture.chapters = [
            {'id': 72102, 'name': 'Second first', 'sort': '2'},
            {'id': 72101, 'name': 'First second', 'sort': '1'},
          ];
        },
      );
      expect(find.text('Last read'), findsNothing);
      expect(_chapterSemantics(tester, 72101).properties.selected, isFalse);
      expect(_chapterSemantics(tester, 72102).properties.selected, isFalse);
      await tester.tap(find.text('Start from beginning'));
      final reader = _reader(tester, fixture);
      expect(reader.chapterId, 72102);
      expect(reader.initRank, 0);
      fixture.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  for (final scenario in [
    (width: 390.0, dark: false, locale: const Locale('en'), scale: 1.0),
    (width: 1100.0, dark: true, locale: const Locale('en'), scale: 1.0),
    (width: 320.0, dark: false, locale: const Locale('zh'), scale: 1.8),
    (width: 1100.0, dark: true, locale: const Locale('zh'), scale: 1.8),
  ]) {
    testWidgets(
      'offline chapter flow at ${scenario.width} ${scenario.locale.languageCode} ${scenario.scale}x',
      (tester) async {
        final longName = '山海之间的旅途，穿过春日山谷与雨后海岸，每一段文字都应该完整显示。' * 5;
        await _prepare(
          tester,
          size: Size(scenario.width, 844),
          dark: scenario.dark,
          locale: scenario.locale,
          textScale: scenario.scale,
          configure: (fixture) {
            fixture.chapters = [
              {'id': 72101, 'name': '', 'sort': '1'},
              {'id': 72102, 'name': longName, 'sort': '2'},
              {'id': 72103, 'name': '', 'sort': '3'},
            ];
          },
        );
        await tester.ensureVisible(_chapterButton(72101));
        await tester.pumpAndSettle();
        final panel = tester.getRect(find.byType(ComicChapterButtons));
        final first = tester.getRect(_chapterButton(72101));
        final long = tester.getRect(_chapterButton(72102));
        final last = tester.getRect(_chapterButton(72103));
        for (final rect in [first, long, last]) {
          expect(rect.left, closeTo(panel.left + 12, .001));
          expect(rect.right, closeTo(panel.right - 12, .001));
        }
        expect(long.top, greaterThan(first.bottom));
        expect(last.top, greaterThan(long.bottom));
        final titleFinder = find.text('2 - $longName');
        expect(tester.widget<Text>(titleFinder).maxLines, isNull);
        expect(
          tester.renderObject<RenderParagraph>(titleFinder).didExceedMaxLines,
          isFalse,
        );
        expect(_chapterSemantics(tester, 72101).properties.selected, isTrue);
        expect(
          find.descendant(
            of: _chapterButton(72101),
            matching: find.text(
              scenario.locale.languageCode == 'zh' ? '上次阅读' : 'Last read',
            ),
          ),
          findsOneWidget,
        );
        final button = tester.widget<OutlinedButton>(_chapterButton(72102));
        final theme = Theme.of(tester.element(_chapterButton(72102)));
        expect(
          button.style!.foregroundColor!.resolve({}),
          theme.colorScheme.onSurface,
        );
        if (scenario.dark) {
          expect(
            button.style!.backgroundColor!.resolve({}),
            isNot(Colors.white),
          );
        }
        expect(tester.takeException(), isNull);
        await downloadDetailCheckpoint?.call(
          'offline-chapter-flow-${scenario.width.toInt()}-${scenario.locale.languageCode}-${scenario.dark ? 'dark' : 'light'}',
          tester,
        );
        await tester.ensureVisible(_chapterButton(72103));
        await tester.pumpAndSettle();
        expect(_chapterButton(72103).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await downloadDetailCheckpoint?.call(
          'offline-chapter-flow-scrolled-${scenario.width.toInt()}-${scenario.locale.languageCode}-${scenario.dark ? 'dark' : 'light'}',
          tester,
        );
      },
    );
  }

  testWidgets('an empty offline task has no reader or chapter actions', (
    tester,
  ) async {
    await _prepare(tester, configure: (fixture) => fixture.chapters = []);
    expect(find.byType(ComicChapterButtons), findsNothing);
    expect(find.text('Continue reading'), findsNothing);
    expect(find.text('Start from beginning'), findsNothing);
    expect(
      find.text('No readable chapters are available yet.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
