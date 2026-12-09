import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/quiet_reading_mode.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/reader/reader_info_bar.dart';

Future<void> Function(String name, WidgetTester tester)?
readerInfoBarCheckpoint;
bool runReaderInfoBarPollingTests = true;

Widget _surface(Widget child) => RepaintBoundary(
  key: const ValueKey('reader-info-bar-surface'),
  child: child,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('methods');
  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          return jsonEncode({'error_message': '', 'response_data': ''});
        });
    await initQuietReadingMode();
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  testWidgets(
    'chapter replacement ignores old status and refreshes on resume',
    (tester) async {
      expect(quietReadingMode.value, isFalse);
      final oldStatus = Completer<Map<String, dynamic>>();
      var requests = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            // Native UI callbacks may run outside the matcher's test zone.
            if (call.method != 'device_status') {
              throw StateError('Unexpected status method: ${call.method}');
            }
            requests++;
            if (requests == 1) return oldStatus.future;
            return {
              'battery_level': requests == 2 ? 85 : 14,
              'charging': false,
              'network': requests == 2 ? 'wifi' : 'none',
            };
          });
      Widget bar(
        String chapter, {
        double scale = 1,
        int page = 8,
        int total = 30,
      }) => _surface(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: app_theme.lightTheme,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ReaderInfoBar(
                      key: ValueKey(chapter),
                      page: page,
                      total: total,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(bar('old'));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderInfoBar), findsOneWidget);
      expect(find.text('8/30'), findsOneWidget);
      expect(requests, 1);
      await tester.pumpWidget(bar('new'));
      await tester.pumpAndSettle();
      expect(find.text('85%'), findsOneWidget);
      expect(find.byIcon(Icons.wifi), findsOneWidget);
      expect(find.byIcon(Icons.battery_5_bar), findsOneWidget);
      await readerInfoBarCheckpoint?.call('reader-info-bar-normal', tester);
      expect(
        tester.getCenter(find.text('8/30')).dx,
        closeTo(tester.getCenter(find.byType(ReaderInfoBar)).dx, .5),
      );
      oldStatus.complete({
        'battery_level': 10,
        'charging': true,
        'network': 'mobile',
      });
      await tester.pumpAndSettle();
      expect(find.text('85%'), findsOneWidget);
      expect(find.text('10%'), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('14%'), findsOneWidget);
      expect(find.byIcon(Icons.battery_alert), findsOneWidget);
      expect(find.byIcon(Icons.signal_wifi_off), findsOneWidget);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(bar('new', scale: 2.5, page: 999, total: 1000));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('999/1000')).dy,
        greaterThan(tester.getBottomLeft(find.text('14%')).dy),
      );
      expect(tester.takeException(), isNull);
      await readerInfoBarCheckpoint?.call('reader-info-bar-large-text', tester);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('disabled status bar does not poll or resume native requests', (
    tester,
  ) async {
    var requests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'device_status') {
            requests++;
            return {'battery_level': 85, 'network': 'wifi'};
          }
          return jsonEncode({'error_message': '', 'response_data': ''});
        });
    await setQuietReadingMode(true);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [AppLocalizations.delegate],
        home: Scaffold(body: ReaderInfoBar(page: 3, total: 10)),
      ),
    );
    await tester.pump(const Duration(minutes: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(requests, 0);
    expect(find.byType(Text), findsNothing);
    expect(find.byType(Icon), findsNothing);
    expect(tester.getSize(find.byType(ReaderInfoBar)), Size.zero);
    expect(tester.takeException(), isNull);
  }, skip: !runReaderInfoBarPollingTests);

  testWidgets(
    'disabling cancels polling and discards a pending status response',
    (tester) async {
      final oldStatus = Completer<Map<String, dynamic>>();
      var requests = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method != 'device_status') {
              return jsonEncode({'error_message': '', 'response_data': ''});
            }
            requests++;
            if (requests == 1) return oldStatus.future;
            return {'battery_level': 85, 'charging': false, 'network': 'wifi'};
          });
      Widget bar(int page) => MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        home: Scaffold(body: ReaderInfoBar(page: page, total: 10)),
      );
      await tester.pumpWidget(bar(1));
      expect(requests, 1);
      await setQuietReadingMode(true);
      await tester.pump();
      oldStatus.complete({'battery_level': 10, 'network': 'mobile'});
      await tester.pump(const Duration(minutes: 2));
      expect(requests, 1);
      expect(find.byType(Text), findsNothing);
      await tester.pumpWidget(bar(4));
      await setQuietReadingMode(false);
      await tester.pump();
      await tester.pump();
      expect(requests, 2);
      expect(find.text('4/10'), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);
      expect(find.text('10%'), findsNothing);
      await tester.pump(const Duration(seconds: 30));
      expect(requests, 3);
      await setQuietReadingMode(true);
      await tester.pump();
      await tester.pump(const Duration(minutes: 2));
      expect(requests, 3);
      expect(tester.takeException(), isNull);
    },
    skip: !runReaderInfoBarPollingTests,
  );
}
