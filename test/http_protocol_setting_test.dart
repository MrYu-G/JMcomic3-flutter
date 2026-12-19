import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/http_protocol.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/network_setting_screen.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('methods');

String _response(Object data) => jsonEncode({
  'error_message': '',
  'response_data': data is String ? data : jsonEncode(data),
});

Widget _host(Widget child, {Locale locale = const Locale('zh')}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

void main() {
  test(
    'parseHttpProtocolMode normalizes canonical values and defaults to auto',
    () {
      expect(parseHttpProtocolMode(''), HttpProtocolMode.auto);
      expect(parseHttpProtocolMode('auto'), HttpProtocolMode.auto);
      expect(parseHttpProtocolMode('unexpected'), HttpProtocolMode.auto);
      expect(parseHttpProtocolMode('http1'), HttpProtocolMode.http1);
      expect(parseHttpProtocolMode('"HTTP1"'), HttpProtocolMode.http1);
      expect(parseHttpProtocolMode('http2'), HttpProtocolMode.http2);
      expect(parseHttpProtocolMode('"HTTP2"'), HttpProtocolMode.http2);
    },
  );

  testWidgets(
    'protocol setting persists selection and preserves value on save failure',
    (tester) async {
      final properties = <String, String>{};
      var failSave = false;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_channel, (call) async {
        final request = jsonDecode(call.arguments as String) as Map;
        switch (request['method']) {
          case 'load_property':
            return _response(properties[request['params']] ?? '');
          case 'save_property':
            if (failSave) {
              return jsonEncode({
                'error_message': 'fixture save failed',
                'response_data': '',
              });
            }
            final params = jsonDecode(request['params'] as String) as Map;
            properties[params['k'] as String] = params['v'] as String;
            return _response('');
          default:
            return _response('');
        }
      });
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        httpProtocolModeNotifier.value = HttpProtocolMode.auto;
        messenger.setMockMethodCallHandler(_channel, null);
      });

      await initHttpProtocol();
      expect(currentHttpProtocolMode, HttpProtocolMode.auto);

      await tester.pumpWidget(_host(Scaffold(body: httpProtocolSetting())));
      expect(find.text('请求协议'), findsOneWidget);
      expect(find.text('自动（优先 HTTP/2，异常降级 HTTP/1.1）'), findsOneWidget);

      // Failed save keeps current value and notifies the user.
      failSave = true;
      await tester.tap(find.byKey(const ValueKey('http-protocol-setting')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('仅 HTTP/1.1'));
      await tester.pumpAndSettle();
      expect(currentHttpProtocolMode, HttpProtocolMode.auto);
      expect(find.text('保存失败，请重试'), findsOneWidget);

      // Successful save persists wire value and updates subtitle.
      failSave = false;
      await tester.tap(find.byKey(const ValueKey('http-protocol-setting')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('仅 HTTP/1.1'));
      await tester.pumpAndSettle();
      expect(currentHttpProtocolMode, HttpProtocolMode.http1);
      expect(properties['http_protocol'], 'http1');
      expect(find.text('仅 HTTP/1.1'), findsOneWidget);

      // Re-init restores persisted mode.
      httpProtocolModeNotifier.value = HttpProtocolMode.auto;
      await initHttpProtocol();
      expect(currentHttpProtocolMode, HttpProtocolMode.http1);
    },
  );

  testWidgets(
    'NetworkSettingScreen exposes localized request protocol setting',
    (tester) async {
      httpProtocolModeNotifier.value = HttpProtocolMode.http2;
      addTearDown(() => httpProtocolModeNotifier.value = HttpProtocolMode.auto);

      await tester.pumpWidget(
        _host(const NetworkSettingScreen(), locale: const Locale('en')),
      );
      expect(find.text('Request protocol'), findsOneWidget);
      expect(find.text('Prefer HTTP/2'), findsOneWidget);
    },
  );
}
