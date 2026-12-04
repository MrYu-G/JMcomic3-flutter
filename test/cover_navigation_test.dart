import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/page_image_provider.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/images.dart';

const _channel = MethodChannel('methods');
Future<void> Function(String name, WidgetTester tester)?
coverNavigationCheckpoint;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final square in [false, true]) {
    testWidgets(
      '${square ? 'square' : 'portrait'} failed cover keeps navigation, long press and reentry',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(() {
          tester.view.resetDevicePixelRatio();
          tester.view.resetPhysicalSize();
        });
        var requests = 0;
        final requestMethods = <String>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          requestMethods.add(request['method'] as String);
          requests++;
          return jsonEncode({
            'error_message': 'Synthetic cover failure',
            'response_data': '',
          });
        });
        clearAllImageMemoryCaches();
        addTearDown(() {
          clearAllImageMemoryCaches();
          messenger.setMockMethodCallHandler(_channel, null);
        });
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('cover-navigation-$square'),
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => RepaintBoundary(
              key: const ValueKey('cover-navigation-preview'),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: SizedBox(
                  height: 320,
                  child: ListView.builder(
                    controller: controller,
                    cacheExtent: 0,
                    itemExtent: 140,
                    itemCount: 30,
                    itemBuilder: (_, index) => index == 0
                        ? GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    const Scaffold(body: Text('Comic details')),
                              ),
                            ),
                            child: square
                                ? const JMSquareCover(
                                    comicId: 748201,
                                    width: 100,
                                    height: 100,
                                  )
                                : const JM3x4Cover(
                                    comicId: 748201,
                                    width: 90,
                                    height: 120,
                                  ),
                          )
                        : Text('Row $index'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(requestMethods, [square ? 'jm_square_cover' : 'jm_3x4_cover']);
        expect(requests, 1);
        await tester.tap(find.byIcon(Icons.error_outline));
        await tester.pumpAndSettle();
        expect(find.text('Comic details'), findsOneWidget);
        expect(
          requests,
          1,
          reason: 'A tap opens details without issuing a retry.',
        );
        Navigator.of(tester.element(find.text('Comic details'))).pop();
        await tester.pumpAndSettle();
        await tester.longPress(find.byIcon(Icons.error_outline));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reload'));
        await tester.pumpAndSettle();
        expect(requests, 2);
        controller.jumpTo(1400);
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.error_outline), findsNothing);
        controller.jumpTo(0);
        await tester.pumpAndSettle();
        expect(
          requests,
          3,
          reason: 'Failed paths are evicted and reloaded on viewport reentry.',
        );
        await coverNavigationCheckpoint?.call(
          '${square ? 'square' : 'portrait'}-cover-reentry',
          tester,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
    for (final wrapped in [false, true]) {
      testWidgets(
        '${square ? 'square' : 'portrait'} failed cover retries on retained ${wrapped ? 'Wrap' : 'cached list'} reentry',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(() {
            tester.view.resetDevicePixelRatio();
            tester.view.resetPhysicalSize();
          });
          var requests = 0;
          final messenger =
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(_channel, (call) async {
            requests++;
            return jsonEncode({
              'error_message': 'Synthetic retained cover failure',
              'response_data': '',
            });
          });
          clearAllImageMemoryCaches();
          addTearDown(() {
            clearAllImageMemoryCaches();
            messenger.setMockMethodCallHandler(_channel, null);
          });
          final controller = ScrollController();
          addTearDown(controller.dispose);
          const coverKey = ValueKey('retained-cover');
          final rebuild = ValueNotifier(0);
          addTearDown(rebuild.dispose);
          Widget item(int index) => SizedBox(
            width: 390,
            height: 140,
            child: Align(
              alignment: Alignment.topCenter,
              child: index != 0
                  ? Text('Row $index')
                  : square
                  ? const JMSquareCover(
                      key: coverKey,
                      comicId: 748201,
                      width: 100,
                      height: 100,
                    )
                  : const JM3x4Cover(
                      key: coverKey,
                      comicId: 748201,
                      width: 90,
                      height: 120,
                    ),
            ),
          );
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: Padding(
                  // An item can leave this viewport while still lying inside
                  // the screen rectangle; screen-only visibility is incorrect.
                  padding: const EdgeInsets.only(top: 200),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      height: 320,
                      child: ValueListenableBuilder<int>(
                        valueListenable: rebuild,
                        builder: (context, value, child) => wrapped
                            ? SingleChildScrollView(
                                controller: controller,
                                child: Wrap(children: List.generate(30, item)),
                              )
                            : ListView.builder(
                                controller: controller,
                                cacheExtent: 2000,
                                itemExtent: 140,
                                itemCount: 30,
                                itemBuilder: (_, index) => item(index),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(requests, 1);
          final coverFinder = find.byKey(coverKey, skipOffstage: false);
          final originalElement = tester.element(coverFinder);
          controller.jumpTo(60);
          await tester.pumpAndSettle();
          controller.jumpTo(0);
          await tester.pumpAndSettle();
          expect(requests, 1, reason: 'Partial visibility never arms a retry.');
          rebuild.value++;
          await tester.pumpAndSettle();
          expect(requests, 1, reason: 'Rebuilding a visible failure is inert.');

          controller.jumpTo(160);
          await tester.pumpAndSettle();
          expect(tester.element(coverFinder), same(originalElement));
          expect(find.byIcon(Icons.error_outline).hitTestable(), findsNothing);
          expect(requests, 1, reason: 'Leaving the viewport does not load.');
          rebuild.value++;
          await tester.pumpAndSettle();
          controller.jumpTo(180);
          await tester.pumpAndSettle();
          expect(requests, 1, reason: 'Staying outside does not loop.');

          controller.jumpTo(0);
          await tester.pumpAndSettle();
          expect(tester.element(coverFinder), same(originalElement));
          expect(requests, 2, reason: 'The mounted cover retries on reentry.');
          rebuild.value++;
          await tester.pumpAndSettle();
          controller.jumpTo(30);
          await tester.pumpAndSettle();
          controller.jumpTo(0);
          await tester.pumpAndSettle();
          expect(
            requests,
            2,
            reason: 'A second failure waits for a full exit.',
          );
          controller.jumpTo(160);
          await tester.pumpAndSettle();
          controller.jumpTo(0);
          await tester.pumpAndSettle();
          expect(
            requests,
            3,
            reason: 'Each full exit and return permits one retry.',
          );

          // A queued scroll callback must become inert when the view closes.
          controller.jumpTo(160);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          expect(requests, 3);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
