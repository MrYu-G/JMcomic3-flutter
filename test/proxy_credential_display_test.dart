import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/proxy.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';

Future<void> Function(String name, WidgetTester tester)? proxyCheckpoint;

const _channel = MethodChannel('methods');
const _credentialProxy =
    'socks5://fixture-user:synthetic%40secret@127.0.0.1:1080/';

Future<void> _pumpSetting(WidgetTester tester, {bool chinese = false}) async {
  await tester.binding.setSurfaceSize(const Size(1100, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('proxy-credential-preview'),
      child: MaterialApp(
        theme: chinese ? app_theme.darkTheme : app_theme.lightTheme,
        locale: Locale(chinese ? 'zh' : 'en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: proxySetting()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String storedProxy;
  late List<String> writes;

  setUp(() async {
    storedProxy = _credentialProxy;
    writes = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          String response = '';
          switch (request['method']) {
            case 'get_proxy':
              response = storedProxy;
            case 'set_proxy':
              storedProxy = request['params'] as String;
              writes.add(storedProxy);
            default:
              throw StateError('Unexpected method: ${request['method']}');
          }
          return jsonEncode({'error_message': '', 'response_data': response});
        });
    await initProxy();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets(
    'proxy summary removes credentials while edit preserves exact URI',
    (tester) async {
      await _pumpSetting(tester);
      expect(find.text('socks5://127.0.0.1:1080/'), findsOneWidget);
      expect(find.text(_credentialProxy), findsNothing);
      await proxyCheckpoint?.call('proxy-redacted-en', tester);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.obscureText, isTrue);
      expect(field.controller!.text, _credentialProxy);
      await proxyCheckpoint?.call('proxy-editor-masked-en', tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(writes, isEmpty);

      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(writes, [_credentialProxy]);
      expect(find.text('socks5://127.0.0.1:1080/'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  final summaries = <String, String>{
    'http://fixture-user:secret@[::1]:8080/': 'http://[::1]:8080/',
    'http://fixture-user:p%3Ass%40word@proxy.example.invalid:8080/':
        'http://proxy.example.invalid:8080/',
    'http://proxy.example.invalid:8080/': 'http://proxy.example.invalid:8080/',
    '127.0.0.1:1080': '127.0.0.1:1080',
    'http://fixture-user:secret@[broken': 'Configured (credentials hidden)',
  };
  for (final example in summaries.entries) {
    testWidgets('proxy summary safely handles ${example.key}', (tester) async {
      storedProxy = example.key;
      await initProxy();
      await _pumpSetting(tester);
      expect(find.text(example.value), findsOneWidget);
      expect(writes, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('clearing a proxy shows localized unset state', (tester) async {
    await _pumpSetting(tester, chinese: true);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(writes, ['']);
    expect(find.text('未设置'), findsOneWidget);
    await proxyCheckpoint?.call('proxy-unset-zh-dark', tester);
    expect(tester.takeException(), isNull);
  });
}
