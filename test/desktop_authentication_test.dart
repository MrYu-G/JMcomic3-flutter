import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/DesktopAuthenticationScreen.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

const _channel = MethodChannel('methods');
const _password = 'synthetic-password';

class _AuthenticationFixture {
  Completer<void>? gate;
  bool fail = false;
  int loads = 0;
  int saves = 0;
  String? savedPassword;

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    switch (request['method']) {
      case 'load_property':
        expect(request['params'], 'desktopAuthPassword');
        loads++;
      case 'save_property':
        final params = jsonDecode(request['params'] as String) as Map;
        expect(params['k'], 'desktopAuthPassword');
        savedPassword = params['v'] as String;
        saves++;
      default:
        throw StateError('Unexpected method: ${request['method']}');
    }
    await gate?.future;
    return jsonEncode({
      'error_message': fail ? 'Synthetic storage failure' : '',
      'response_data': request['method'] == 'load_property' ? _password : '',
    });
  }
}

class _PopObserver extends NavigatorObserver {
  int pops = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops++;
  }
}

Future<void> _openAuthentication(
  WidgetTester tester,
  _PopObserver observer, {
  bool setPassword = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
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
                    onPressed: () => Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (context) => setPassword
                            ? const SetPassword()
                            : const VerifyPassword(),
                      ),
                    ),
                    child: const Text('Open authentication'),
                  ),
                ),
              ),
            ),
            child: const Text('Open settings'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open authentication'));
  await tester.pumpAndSettle();
  for (final field in find.byType(TextField).evaluate()) {
    await tester.enterText(find.byWidget(field.widget), _password);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _AuthenticationFixture fixture;
  late _PopObserver observer;

  setUp(() {
    fixture = _AuthenticationFixture();
    observer = _PopObserver();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, fixture.handle);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('repeated verification runs once and pops only its own route', (
    tester,
  ) async {
    fixture.gate = Completer<void>();
    await _openAuthentication(tester, observer);
    await tester.tap(find.text('Confirm'));
    await tester.tap(find.text('Confirm'));
    await tester.pump();

    expect(fixture.loads, 1);
    expect(find.text('Verifying…'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    fixture.gate!.complete();
    await tester.pumpAndSettle();

    expect(observer.pops, 1);
    expect(find.text('Open authentication'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('verification completion during Back does not pop settings', (
    tester,
  ) async {
    fixture.gate = Completer<void>();
    await _openAuthentication(tester, observer);
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    fixture.gate!.complete();
    await tester.pumpAndSettle();

    expect(observer.pops, 1);
    expect(find.text('Open authentication'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('verification storage failure allows retry', (tester) async {
    fixture.fail = true;
    await _openAuthentication(tester, observer);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(
      find.text('Unable to verify password. Please try again.'),
      findsOneWidget,
    );
    expect(observer.pops, 0);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    fixture.fail = false;
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(fixture.loads, 2);
    expect(observer.pops, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('save is single-flight and cannot be cancelled while pending', (
    tester,
  ) async {
    fixture.gate = Completer<void>();
    await _openAuthentication(tester, observer, setPassword: true);
    await tester.tap(find.text('Set password'));
    await tester.tap(find.text('Set password'));
    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(fixture.saves, 1);
    expect(fixture.savedPassword, _password);
    expect(find.text('Saving…'), findsOneWidget);
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(observer.pops, 0);
    fixture.gate!.complete();
    await tester.pumpAndSettle();

    expect(observer.pops, 1);
    expect(find.text('Open authentication'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'save failure preserves input and enables retry and cancellation',
    (tester) async {
      fixture.fail = true;
      await _openAuthentication(tester, observer, setPassword: true);
      await tester.tap(find.text('Set password'));
      await tester.pumpAndSettle();

      expect(
        find.text('Unable to save password. Please try again.'),
        findsOneWidget,
      );
      expect(observer.pops, 0);
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.enabled, isTrue);
      }
      expect(find.text(_password), findsNWidgets(2));
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Cancel'),
            )
            .onPressed,
        isNotNull,
      );
      fixture.fail = false;
      await tester.tap(find.text('Set password'));
      await tester.pumpAndSettle();

      expect(fixture.saves, 2);
      expect(observer.pops, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'save completion after forced disposal has no navigation effect',
    (tester) async {
      fixture.gate = Completer<void>();
      await _openAuthentication(tester, observer, setPassword: true);
      await tester.tap(find.text('Set password'));
      await tester.pump();
      final context = tester.element(find.byType(SetPassword));
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      fixture.gate!.complete();
      await tester.pumpAndSettle();

      expect(observer.pops, 1);
      expect(find.text('Open authentication'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
