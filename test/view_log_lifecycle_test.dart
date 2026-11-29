import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/pager_column_number.dart';
import 'package:jmcomic3/configs/pager_controller_mode.dart';
import 'package:jmcomic3/configs/pager_cover_rate.dart';
import 'package:jmcomic3/configs/pager_view_mode.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/view_log_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final fail in [false, true]) {
    testWidgets('history clear completion after disposal failure=$fail', (
      tester,
    ) async {
      final pending = Completer<String>();
      const channel = MethodChannel('methods');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        final req = jsonDecode(call.arguments as String) as Map;
        if (req['method'] == 'clear_view_log') return pending.future;
        final data = req['method'] == 'page_view_log'
            ? jsonEncode({'total': 0, 'page_size': 80, 'content': []})
            : '';
        return jsonEncode({'error_message': '', 'response_data': data});
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await initPagerControllerMode();
      await initPagerViewMode();
      await initPagerCoverRate();
      await initPagerColumnCount();
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: ViewLogScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.auto_delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      pending.complete(
        jsonEncode({
          'error_message': fail ? 'Synthetic failure' : '',
          'response_data': '',
        }),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
