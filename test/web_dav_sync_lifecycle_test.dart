import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/web_dav_sync.dart';
import 'package:jmcomic3/configs/web_dav_password.dart';
import 'package:jmcomic3/configs/web_dav_url.dart';
import 'package:jmcomic3/configs/web_dav_username.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('methods');
  late Completer<String> pending;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          if (request['method'] == 'sync_webdav') return pending.future;
          if (request['method'] == 'load_property') {
            return jsonEncode({'error_message': '', 'response_data': ''});
          }
          throw StateError('Unexpected method ${request['method']}');
        });
    await initWebDavUrl();
    await initWebDavUserName();
    await initWebDavPassword();
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  for (final action in <String, Future Function(BuildContext)>{
    'merge': webDavSync,
    'upload': webDavSyncUpload,
    'download': webDavSyncDownload,
  }.entries) {
    for (final fail in [false, true]) {
      testWidgets('${action.key} completion after disposal (failure=$fail)', (
        tester,
      ) async {
        pending = Completer<String>();
        late BuildContext owner;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                owner = context;
                return const SizedBox();
              },
            ),
          ),
        );
        final operation = action.value(owner);
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        pending.complete(
          jsonEncode({
            'error_message': fail ? 'Synthetic failure' : '',
            'response_data': '',
          }),
        );
        await tester.pumpAndSettle();
        await operation;
        expect(tester.takeException(), isNull);
      });
    }
  }
}
