import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/categories_sort.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';

Future<void> Function(String name, WidgetTester tester)? categorySaveCheckpoint;

const _channel = MethodChannel('methods');

class _PopObserver extends NavigatorObserver {
  int pops = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops++;
  }
}

Future<void> _openPanel(WidgetTester tester, _PopObserver observer) async {
  await tester.binding.setSurfaceSize(const Size(420, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('category-save-preview'),
      child: MaterialApp(
        theme: app_theme.lightTheme,
        navigatorObservers: [observer],
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (context) => Scaffold(
                    body: TextButton(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (context) => CategoriesSortPanel([
                            Categories(
                              id: 1,
                              name: 'Alpha',
                              slug: 'alpha',
                              totalAlbums: 1,
                            ),
                            Categories(
                              id: 2,
                              name: 'Beta',
                              slug: 'beta',
                              totalAlbums: 1,
                            ),
                          ]),
                        ),
                      ),
                      child: const Text('Edit order'),
                    ),
                  ),
                ),
              ),
              child: const Text('Open settings'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit order'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Alpha'));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _PopObserver observer;
  late List<List<int>> writes;
  Completer<void>? saveGate;
  var fail = false;

  setUp(() async {
    observer = _PopObserver();
    writes = [];
    saveGate = null;
    fail = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          switch (request['method']) {
            case 'load_property':
              expect(request['params'], 'categoriesSort');
              return jsonEncode({'error_message': '', 'response_data': '[]'});
            case 'save_property':
              final params = jsonDecode(request['params'] as String) as Map;
              expect(params['k'], 'categoriesSort');
              writes.add(
                (jsonDecode(params['v'] as String) as List).cast<int>(),
              );
              await saveGate?.future;
              return jsonEncode({
                'error_message': fail ? 'Synthetic storage error' : '',
                'response_data': '',
              });
            default:
              throw StateError('Unexpected method: ${request['method']}');
          }
        });
    await initCategoriesSort();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('category save runs once and freezes the submitted selection', (
    tester,
  ) async {
    saveGate = Completer<void>();
    await _openPanel(tester, observer);
    await categorySaveCheckpoint?.call('category-selected-en', tester);
    await tester.tap(find.byTooltip('Save'));
    await tester.tap(find.byTooltip('Save'));
    await tester.tap(find.text('Beta'));
    await tester.pump();
    expect(writes, [
      [1],
    ]);
    expect(getCategoriesSort(), isEmpty);
    expect(find.byTooltip('Saving…'), findsOneWidget);
    await categorySaveCheckpoint?.call('category-saving-en', tester);
    saveGate!.complete();
    await tester.pumpAndSettle();

    expect(getCategoriesSort(), [1]);
    expect(observer.pops, 1);
    expect(find.text('Edit order'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final disposeFully in [false, true]) {
    testWidgets(
      'save completion after Back (disposed: $disposeFully) stays put',
      (tester) async {
        saveGate = Completer<void>();
        await _openPanel(tester, observer);
        await tester.tap(find.byTooltip('Save'));
        await tester.pump();
        await tester.binding.handlePopRoute();
        if (disposeFully) {
          await tester.pumpAndSettle();
        } else {
          await tester.pump();
        }
        saveGate!.complete();
        await tester.pumpAndSettle();

        expect(observer.pops, 1);
        expect(find.text('Edit order'), findsOneWidget);
        expect(getCategoriesSort(), [1]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('failed category save keeps prior order and permits retry', (
    tester,
  ) async {
    fail = true;
    await _openPanel(tester, observer);
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(getCategoriesSort(), isEmpty);
    expect(observer.pops, 0);
    expect(
      find.text('Unable to save category order. Please try again.'),
      findsOneWidget,
    );
    await categorySaveCheckpoint?.call('category-save-failed-en', tester);
    fail = false;
    await tester.tap(find.text('Beta'));
    await tester.pump();
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();

    expect(writes, [
      [1],
      [1, 2],
    ]);
    expect(getCategoriesSort(), [1, 2]);
    expect(observer.pops, 1);
    expect(tester.takeException(), isNull);
  });
}
