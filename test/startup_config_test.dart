import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/configs.dart';
import 'package:jmcomic3/configs/reader_preload.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final fail in [false, true]) {
    testWidgets(
      'independent preferences overlap, login waits (failure=$fail)',
      (tester) async {
        late Completer<void> firstRead;
        late Completer<void> secondRead;
        late Completer<void> firstBatchRead;
        late Completer<void> secondBatchRead;
        final requests = <String>[];
        const channel = MethodChannel('methods');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'invoke') return null;
          final request = jsonDecode(call.arguments as String) as Map;
          final method = request['method'];
          final params = request['params'];
          requests.add('$method:$params');
          Object? data = '';
          var error = '';
          switch (method) {
            case 'load_property':
              if (params == 'pager_controller_mode') {
                await firstRead.future;
                if (fail) error = 'Synthetic preference failure';
              }
              if (params == 'readerPreloadCount') data = '4';
              if (params == 'readerPreloadDirection') firstBatchRead.complete();
              if (params == 'auto_clean') data = '0';
              if (params == 'WebDavPassword') await secondRead.future;
              if (params == 'noAnimation') secondBatchRead.complete();
              if (params == 'checkVersionPeriod') data = '-1';
            case 'pro_info_all':
              data = {
                'pro_info_af': {'is_pro': true},
                'pro_info_pat': {'is_pro': true},
              };
            case 'pre_login':
              data = {'pre_set': false, 'pre_login': false};
            case 'config_links':
              data = <String, Object>{};
            case 'load_api_host_list':
              data = <String>[];
            case 'load_download_thread':
              data = '2';
          }
          return jsonEncode({
            'error_message': error,
            'response_data': data is String ? data : jsonEncode(data),
          });
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        late BuildContext context;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (value) {
                context = value;
                return const SizedBox();
              },
            ),
          ),
        );
        // Asset loading needs real async I/O. Keep the gates and initialization
        // in that same zone so no fake-clock Future can block runAsync.
        await tester.runAsync(() async {
          firstRead = Completer<void>();
          secondRead = Completer<void>();
          firstBatchRead = Completer<void>();
          secondBatchRead = Completer<void>();
          Object? failure;
          final initialization = initConfigs(context).then<void>(
            (_) {},
            onError: (Object error) {
              failure = error;
            },
          );
          await firstBatchRead.future;
          expect(requests, contains('load_property:readerPreloadDirection'));
          expect(currentReaderPreloadCount, 4);
          expect(
            requests.any((request) => request.startsWith('pre_login:')),
            isFalse,
          );
          firstRead.complete();
          if (!fail) {
            await secondBatchRead.future;
            expect(requests, contains('load_property:noAnimation'));
            expect(
              requests.any((request) => request.startsWith('pre_login:')),
              isFalse,
            );
            secondRead.complete();
          }
          await initialization;
          expect(failure, fail ? isA<StateError>() : isNull);
          expect(
            requests.any((request) => request.startsWith('pre_login:')),
            !fail,
          );
          // Configuration loading does not start WebDAV; InitScreen owns it.
          expect(
            requests.any((request) => request.startsWith('sync_webdav:')),
            isFalse,
          );
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
}
