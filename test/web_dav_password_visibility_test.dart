import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/configs/web_dav_password.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

Future<void> Function(String name, WidgetTester tester)? webDavCheckpoint;

const _channel = MethodChannel('methods');
const _syntheticPassword = 'Synthetic-webdav-secret';

Future<void> _pumpSetting(WidgetTester tester, {bool chinese = false}) async {
  await tester.binding.setSurfaceSize(const Size(420, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('webdav-password-preview'),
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
        home: Scaffold(body: webDavPasswordSetting()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String storedPassword;
  late List<String> writes;

  setUp(() async {
    storedPassword = _syntheticPassword;
    writes = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          String response = '';
          switch (request['method']) {
            case 'load_property':
              expect(request['params'], 'WebDavPassword');
              response = storedPassword;
            case 'save_property':
              final params = jsonDecode(request['params'] as String) as Map;
              expect(params['k'], 'WebDavPassword');
              storedPassword = params['v'] as String;
              writes.add(storedPassword);
            default:
              throw StateError('Unexpected method: ${request['method']}');
          }
          return jsonEncode({'error_message': '', 'response_data': response});
        });
    await initWebDavPassword();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets(
    'WebDAV summary conceals saved password and editor preserves it',
    (tester) async {
      await _pumpSetting(tester);
      expect(find.text('Configured'), findsOneWidget);
      expect(find.text(_syntheticPassword), findsNothing);
      await webDavCheckpoint?.call('webdav-configured-en', tester);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.obscureText, isTrue);
      expect(field.controller!.text, _syntheticPassword);
      await webDavCheckpoint?.call('webdav-editor-masked-en', tester);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(writes, isEmpty);
      expect(currentWebDavPassword, _syntheticPassword);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(writes, [_syntheticPassword]);
      expect(find.text('Configured'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('WebDAV clearing transitions to localized unset state', (
    tester,
  ) async {
    await _pumpSetting(tester, chinese: true);
    expect(find.text('已设置'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(writes, ['']);
    expect(currentWebDavPassword, '');
    expect(find.text('未设置'), findsOneWidget);
    await webDavCheckpoint?.call('webdav-unset-zh-dark', tester);
    expect(tester.takeException(), isNull);
  });
}
