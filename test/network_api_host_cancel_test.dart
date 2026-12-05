import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/network_api_host.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';

const _channel = MethodChannel('methods');
const _initialHost = 'api.example.invalid';

Future<void> Function(String name, WidgetTester tester)? apiHostCheckpoint;

Future<void> _openChooser(
  WidgetTester tester, {
  Size size = const Size(1000, 1200),
  bool dark = false,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('api-host-preview'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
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
    ),
  );
  await tester.tap(find.text('Open routing'));
  await tester.pumpAndSettle();
}

Future<void> _openManualEditor(
  WidgetTester tester, {
  bool capture = false,
}) async {
  await _openChooser(tester);
  if (capture) await apiHostCheckpoint?.call('api-chooser-wide', tester);
  await tester.ensureVisible(find.text('Manual input'));
  await tester.tap(find.text('Manual input'));
  await tester.pumpAndSettle();
  expect(find.byType(AlertDialog), findsOneWidget);
  if (capture) await apiHostCheckpoint?.call('api-manual-wide', tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> savedHosts;
  late Future<int> Function(String host) probe;

  setUp(() async {
    savedHosts = [];
    probe = (_) async => 120;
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
              response = '${await probe(request['params'] as String)}';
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
    await _openManualEditor(tester, capture: true);
    await tester.enterText(find.byType(TextField), 'confirmed.example.invalid');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SimpleDialog), findsNothing);
    expect(currentApiHostName, 'confirmed.example.invalid');
    expect(savedHosts, ['confirmed.example.invalid']);
  });

  testWidgets('overlapping API editors keep independent input', (tester) async {
    await _openManualEditor(tester);
    await tester.enterText(find.byType(TextField), 'first.example.invalid');

    chooseApiDialog<void>(tester.element(find.byType(Scaffold))).ignore();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Manual input').last);
    await tester.tap(find.text('Manual input').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'second.example.invalid',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SimpleDialog).last,
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'first.example.invalid',
    );
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(savedHosts, ['first.example.invalid']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('API chooser retains probe results across manual input', (
    tester,
  ) async {
    final ready = Completer<void>();
    final hosts = <String>[];
    probe = (host) async {
      final index = hosts.length;
      hosts.add(host);
      await ready.future;
      if (index == 0) throw StateError('Synthetic probe failure');
      return index == 1 ? 300 : 120;
    };
    await _openChooser(tester, size: const Size(390, 844), dark: true);
    expect(find.text(' Testing'), findsWidgets);
    await apiHostCheckpoint?.call('api-probes-pending-compact-dark', tester);

    ready.complete();
    await tester.pumpAndSettle();
    expect(find.text(' Failed'), findsOneWidget);
    expect(find.text(' 300ms'), findsOneWidget);
    expect(find.text(' 120ms'), findsWidgets);
    await apiHostCheckpoint?.call('api-probes-ready-compact-dark', tester);
    final requests = hosts.length;

    await tester.ensureVisible(find.text('Manual input'));
    await tester.tap(find.text('Manual input'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'unsaved.example.invalid');
    await apiHostCheckpoint?.call('api-manual-compact-dark', tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();
    expect(hosts.length, requests);
    expect(find.text(' Failed'), findsOneWidget);
    expect(savedHosts, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
