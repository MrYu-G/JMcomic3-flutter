import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/pager_column_number.dart';
import 'package:jmcomic3/configs/pager_controller_mode.dart';
import 'package:jmcomic3/configs/pager_cover_rate.dart';
import 'package:jmcomic3/configs/pager_view_mode.dart';
import 'package:jmcomic3/configs/theme.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/browser_screen.dart';
import 'package:jmcomic3/screens/components/comic_list.dart';
import 'package:jmcomic3/screens/components/floating_search_bar.dart';

const _channel = MethodChannel('methods');
Future<void> Function(String name, WidgetTester tester)? browseCheckpoint;

List<int> _batch(int page) => List.generate(80, (index) => page * 100 + index);

class _Fixture {
  _Fixture(this.mode, this.overrides, this.failOnceOnPage, this.pageGates);

  final PagerControllerMode mode;
  final Map<int, List<int>> overrides;
  final int? failOnceOnPage;
  final Map<int, Future<void>> pageGates;
  final pages = <int>[];
  final pendingCover = Completer<String>();

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    final Object response;
    switch (request['method']) {
      case 'logout':
        response = '';
        break;
      case 'load_property':
        response =
            <String, String>{
              'pager_controller_mode': mode.toString(),
              'pager_view_mode': PagerViewMode.titleAndCover.toString(),
              'pager_cover_rate': PagerCoverRate.rate3x4.toString(),
              'pager_column_number': '3',
            }[request['params']] ??
            '';
        break;
      case 'categories':
        response = {
          'categories': [
            {'id': 1, 'name': 'Latest', 'slug': '', 'total_albums': 640},
          ],
          'blocks': <dynamic>[],
        };
        break;
      case 'comics':
        final params = jsonDecode(request['params'] as String) as Map;
        expectSync(params['categories_slug'], '');
        expectSync(params['sort_by'], '');
        final page = params['page'] as int;
        pages.add(page);
        await pageGates[page];
        if (page == failOnceOnPage &&
            pages.where((p) => p == page).length == 1) {
          return jsonEncode({
            'error_message': 'Synthetic page failure',
            'response_data': '',
          });
        }
        // Live /categories/filter has no page_size field. Keep that shape,
        // reducing content to model filtering without changing its total.
        final ids = overrides[page] ?? (page <= 8 ? _batch(page) : <int>[]);
        response = {
          'total': 640,
          'content': [
            for (final id in ids) {'id': id, 'name': 'Comic $id'},
          ],
        };
        break;
      case 'jm_3x4_cover':
        return pendingCover.future;
      default:
        throw StateError('Unexpected fixture method: ${request['method']}');
    }
    return jsonEncode({
      'error_message': '',
      'response_data': response is String ? response : jsonEncode(response),
    });
  }
}

Future<_Fixture> _mount(
  WidgetTester tester, {
  required PagerControllerMode mode,
  Map<int, List<int>> overrides = const {},
  int? failOnceOnPage,
  Map<int, Future<void>> pageGates = const {},
  bool compact = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = compact
      ? const Size(390, 780)
      : const Size(1200, 800);
  final fixture = _Fixture(mode, overrides, failOnceOnPage, pageGates);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, fixture.handle);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await methods.logout();
    messenger.setMockMethodCallHandler(_channel, null);
    tester.view.resetDevicePixelRatio();
    tester.view.resetPhysicalSize();
  });
  await methods.logout(); // Clear only fixture response caches between cases.
  await initPagerControllerMode();
  await initPagerViewMode();
  await initPagerCoverRate();
  await initPagerColumnCount();
  await tester.pumpWidget(
    MaterialApp(
      theme: compact ? lightTheme : darkTheme,
      locale: Locale(compact ? 'zh' : 'en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => RepaintBoundary(
        key: const ValueKey('browse-pagination-preview'),
        child: child!,
      ),
      home: BrowserScreen(searchBarController: FloatingSearchBarController()),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return fixture;
}

Future<void> _next(WidgetTester tester, PagerControllerMode mode) async {
  if (mode == PagerControllerMode.stream) {
    _scrollToEnd(tester);
  } else {
    await tester.tap(find.byIcon(Icons.chevron_right));
  }
  await tester.pumpAndSettle();
}

void _scrollToEnd(WidgetTester tester) {
  final controller = tester.widget<GridView>(find.byType(GridView)).controller!;
  controller.jumpTo(controller.position.maxScrollExtent);
}

void main() {
  for (final mode in PagerControllerMode.values) {
    for (final firstPage in [
      <int>[],
      [100, 101, 102],
    ]) {
      testWidgets(
        'browse $mode passes a ${firstPage.length}-item first page and sparse sixth page',
        (tester) async {
          final fixture = await _mount(
            tester,
            mode: mode,
            overrides: {
              1: firstPage,
              6: [600, 601],
            },
          );
          for (var attempt = 0; attempt < 10; attempt++) {
            await _next(tester, mode);
          }
          expect(fixture.pages, List.generate(8, (i) => i + 1));
          expect(
            find.text(
              mode == PagerControllerMode.stream ? '已加载 8 / 8 页' : '第 8 / 8 页',
            ),
            findsOneWidget,
          );
          final ids = tester
              .widget<ComicList>(find.byType(ComicList))
              .data
              .map((comic) => comic.id);
          expect(ids, contains(800));
          expect(ids.toSet().length, ids.length);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final compact in [true, false]) {
    testWidgets(
      'browse automatically skips repeated sixth page and retries errors at ${compact ? 'compact' : 'expanded'} size',
      (tester) async {
        final fixture = await _mount(
          tester,
          mode: PagerControllerMode.stream,
          overrides: {
            6: _batch(5),
            7: [500, ..._batch(7).skip(1)],
          },
          compact: compact,
          failOnceOnPage: 7,
        );
        for (var attempt = 0; attempt < 5; attempt++) {
          await _next(tester, PagerControllerMode.stream);
        }
        expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7]);
        expect(
          find.text(compact ? '已加载 7 / 8 页' : 'Loaded 7 / 8 pages'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.sync_problem_rounded), findsOneWidget);
        await _next(tester, PagerControllerMode.stream);
        expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7]);
        await browseCheckpoint?.call(
          compact ? 'auto-skip-error-compact' : 'auto-skip-error-expanded',
          tester,
        );
        await tester.tap(find.byIcon(Icons.sync_problem_rounded));
        await tester.pumpAndSettle();
        expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7, 7]);
        expect(
          tester.widget<ComicList>(find.byType(ComicList)).data,
          hasLength(479),
        );
        expect(
          find.text(compact ? '已加载 7 / 8 页' : 'Loaded 7 / 8 pages'),
          findsOneWidget,
        );
        expect(
          find.text(compact ? '已加载 479 / 640 项' : 'Loaded 479 / 640 items'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.sync_problem_rounded), findsNothing);
        await browseCheckpoint?.call(
          compact
              ? 'auto-skip-recovered-compact'
              : 'auto-skip-recovered-expanded',
          tester,
        );
        await _next(tester, PagerControllerMode.stream);
        expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7, 7, 8]);
        expect(
          find.text(compact ? '已加载 8 / 8 页' : 'Loaded 8 / 8 pages'),
          findsOneWidget,
        );
        final ids = tester
            .widget<ComicList>(find.byType(ComicList))
            .data
            .map((comic) => comic.id);
        expect(ids, hasLength(559));
        expect(ids.toSet(), hasLength(559));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final compact in [true, false]) {
    testWidgets(
      'browse pauses on third repeated page and resets after new data at ${compact ? 'compact' : 'expanded'} size',
      (tester) async {
        final fixture = await _mount(
          tester,
          mode: PagerControllerMode.stream,
          compact: compact,
          overrides: {
            2: _batch(1),
            3: _batch(1),
            4: _batch(1),
            6: _batch(5),
            7: _batch(5),
          },
        );
        await _next(tester, PagerControllerMode.stream);
        expect(fixture.pages, [1, 2, 3, 4]);
        expect(
          find.text(compact ? '已加载 4 / 8 页' : 'Loaded 4 / 8 pages'),
          findsOneWidget,
        );
        expect(
          tester.widget<ComicList>(find.byType(ComicList)).data,
          hasLength(80),
        );
        final manualNext = find.text(compact ? '手动下一页' : 'Next page');
        expect(manualNext, findsOneWidget);
        await _next(tester, PagerControllerMode.stream);
        expect(fixture.pages, [1, 2, 3, 4]);
        await browseCheckpoint?.call(
          compact ? 'no-new-limit-compact' : 'no-new-limit-expanded',
          tester,
        );
        await tester.tap(manualNext);
        await tester.pumpAndSettle();
        expect(fixture.pages, [1, 2, 3, 4, 5]);
        expect(
          tester.widget<ComicList>(find.byType(ComicList)).data,
          hasLength(160),
        );
        expect(manualNext, findsNothing);
        await _next(tester, PagerControllerMode.stream);
        expect(fixture.pages, List.generate(8, (i) => i + 1));
        expect(
          find.text(compact ? '已加载 8 / 8 页' : 'Loaded 8 / 8 pages'),
          findsOneWidget,
        );
        final ids = tester
            .widget<ComicList>(find.byType(ComicList))
            .data
            .map((comic) => comic.id);
        expect(ids, [..._batch(1), ..._batch(5), ..._batch(8)]);
        expect(ids.toSet(), hasLength(240));
        expect(manualNext, findsNothing);
        await browseCheckpoint?.call(
          compact
              ? 'no-new-limit-recovered-compact'
              : 'no-new-limit-recovered-expanded',
          tester,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'browse errors preserve the shared empty and repeated page budget',
    (tester) async {
      final fixture = await _mount(
        tester,
        mode: PagerControllerMode.stream,
        failOnceOnPage: 3,
        overrides: {2: _batch(1), 3: [], 4: _batch(1)},
      );
      await _next(tester, PagerControllerMode.stream);
      expect(fixture.pages, [1, 2, 3]);
      expect(find.byIcon(Icons.sync_problem_rounded), findsOneWidget);
      await _next(tester, PagerControllerMode.stream);
      expect(fixture.pages, [1, 2, 3]);
      await tester.tap(find.byIcon(Icons.sync_problem_rounded));
      await tester.pumpAndSettle();
      expect(fixture.pages, [1, 2, 3, 3, 4]);
      expect(find.text('已加载 4 / 8 页'), findsOneWidget);
      expect(find.text('已加载 80 / 640 项'), findsOneWidget);
      expect(find.byIcon(Icons.sync_problem_rounded), findsNothing);
      expect(find.text('手动下一页'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('browse exhausts repeated pages without requesting past total', (
    tester,
  ) async {
    final fixture = await _mount(
      tester,
      mode: PagerControllerMode.stream,
      overrides: {for (var page = 2; page <= 8; page++) page: _batch(1)},
    );
    await _next(tester, PagerControllerMode.stream);
    expect(fixture.pages, [1, 2, 3, 4]);
    await tester.tap(find.text('手动下一页'));
    await tester.pumpAndSettle();
    expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7]);
    await tester.tap(find.text('手动下一页'));
    await tester.pumpAndSettle();
    expect(fixture.pages, List.generate(8, (i) => i + 1));
    expect(
      tester.widget<ComicList>(find.byType(ComicList)).data,
      hasLength(80),
    );
    expect(find.text('已加载 8 / 8 页'), findsOneWidget);
    expect(find.text('已加载 80 / 640 项'), findsOneWidget);
    expect(find.text('手动下一页'), findsNothing);
    await _next(tester, PagerControllerMode.stream);
    expect(fixture.pages, List.generate(8, (i) => i + 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'browse automatic skip prevents reentry and stops after disposal',
    (tester) async {
      final gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      final fixture = await _mount(
        tester,
        mode: PagerControllerMode.stream,
        overrides: {6: _batch(5)},
        pageGates: {7: gate.future},
      );
      for (var attempt = 0; attempt < 4; attempt++) {
        await _next(tester, PagerControllerMode.stream);
      }
      _scrollToEnd(tester);
      for (var frame = 0; frame < 3; frame++) {
        await tester.pump();
      }
      expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7]);
      expect(find.text('已加载 7 / 8 页'), findsOneWidget);
      for (var attempt = 0; attempt < 3; attempt++) {
        _scrollToEnd(tester);
        await tester.pump();
      }
      expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7]);
      await tester.pumpWidget(const SizedBox.shrink());
      gate.complete();
      await tester.pumpAndSettle();
      expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'browse jumps from a scrolled page and shows the requested page',
    (tester) async {
      final fixture = await _mount(
        tester,
        mode: PagerControllerMode.stream,
        overrides: {4: _batch(3), 5: _batch(3), 6: _batch(3)},
      );
      for (var attempt = 0; attempt < 5; attempt++) {
        await _next(tester, PagerControllerMode.stream);
      }
      expect(fixture.pages, [1, 2, 3, 4, 5, 6]);
      expect(find.text('手动下一页'), findsOneWidget);
      await tester.tap(find.text('已加载 6 / 8 页'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '7');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7]);
      expect(find.text('已加载 7 / 8 页'), findsOneWidget);
      expect(find.text('已加载 80 / 640 项'), findsOneWidget);
      expect(find.text('手动下一页'), findsNothing);
      expect(
        tester.widget<GridView>(find.byType(GridView)).controller!.offset,
        0,
      );
      await browseCheckpoint?.call('jump-from-six-to-seven', tester);
      await _next(tester, PagerControllerMode.stream);
      expect(fixture.pages, [1, 2, 3, 4, 5, 6, 7, 8]);
      expect(find.text('已加载 8 / 8 页'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
