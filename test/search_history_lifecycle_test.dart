import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_floating_search_bar.dart';
import 'package:jmcomic3/screens/components/floating_search_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final fail in [false, true]) {
    testWidgets(
      'search history deletion survives owner disposal failure=$fail',
      (tester) async {
        final pending = Completer<String>();
        final controller = FloatingSearchBarController();
        const channel = MethodChannel('methods');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) => pending.future);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        searchHistories = [
          SearchHistory.fromJson({
            'search_query': 'Synthetic query',
            'last_search_time': 1,
          }),
        ];
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: ComicFloatingSearchBarScreen(
              controller: controller,
              child: const SizedBox(),
            ),
          ),
        );
        controller.display();
        await tester.pumpAndSettle();
        await tester.longPress(find.text('Synthetic query'));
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
        searchHistories = [];
      },
    );
  }
}
