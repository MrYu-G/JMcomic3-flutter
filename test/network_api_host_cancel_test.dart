import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/network_api_host.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

const _channel = MethodChannel('methods');
const _initialHost = 'api.example.invalid';

Future<void> _openManualEditor(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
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
            onPressed: () => chooseApiHost(context),
            child: const Text('Open routing'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open routing'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Manual input'));
  await tester.tap(find.text('Manual input'));
  await tester.pumpAndSettle();
  expect(find.byType(AlertDialog), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> savedHosts;

  setUp(() async {
    savedHosts = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          final String response;
          switch (request['method']) {
            case 'load_api_host':
              response = _initialHost;
            case 'load_api_host_list':
              response = '[]';
            case 'ping_server':
              response = '120';
            case 'save_api_host':
              savedHosts.add(request['params'] as String);
              response = '';
            default:
              throw StateError('Unexpected method: ${request['method']}');
          }
          return jsonEncode({'error_message': '', 'response_data': response});
        });
    await initApiHost();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  for (final dismissal in ['Cancel', 'Back', 'barrier']) {
    testWidgets('manual API $dismissal preserves the chooser and saved host', (
      tester,
    ) async {
      await _openManualEditor(tester);
      await tester.enterText(find.byType(TextField), 'unsaved.example.invalid');
      switch (dismissal) {
        case 'Cancel':
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Cancel'),
            ),
          );
        case 'Back':
          await tester.binding.handlePopRoute();
        case 'barrier':
          await tester.tapAt(const Offset(5, 5));
      }
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SimpleDialog), findsOneWidget);
      expect(currentApiHostName, _initialHost);
      expect(savedHosts, isEmpty);

      await tester.tap(find.text('Manual input'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        _initialHost,
      );
    });
  }

  testWidgets('manual API confirmation saves the entered host once', (
    tester,
  ) async {
    await _openManualEditor(tester);
    await tester.enterText(find.byType(TextField), 'confirmed.example.invalid');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SimpleDialog), findsNothing);
    expect(currentApiHostName, 'confirmed.example.invalid');
    expect(savedHosts, ['confirmed.example.invalid']);
  });
}
