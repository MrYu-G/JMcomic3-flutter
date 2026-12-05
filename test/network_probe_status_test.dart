import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/network_probe_status.dart';

Widget _host(Future<int> probe) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: NetworkProbeStatus(probe: probe)),
);

void main() {
  for (final (latency, color) in [
    (200, Colors.green),
    (201, Colors.yellow),
    (500, Colors.yellow),
    (501, Colors.orange),
  ]) {
    testWidgets('host probe displays $latency ms after loading', (
      tester,
    ) async {
      final pending = Completer<int>();
      await tester.pumpWidget(_host(pending.future));
      expect(find.text(' Testing'), findsOneWidget);

      pending.complete(latency);
      await tester.pump();
      expect(find.text(' ${latency}ms'), findsOneWidget);
      expect(tester.widget<Text>(find.text('\u2022')).style?.color, color);
    });
  }

  testWidgets('host probe failure replaces loading without retrying', (
    tester,
  ) async {
    final pending = Completer<int>();
    await tester.pumpWidget(_host(pending.future));
    pending.completeError(StateError('Host is unavailable'));
    await tester.pump();
    await tester.pumpWidget(_host(pending.future));

    expect(find.text(' Testing'), findsNothing);
    expect(find.text(' Failed'), findsOneWidget);
    expect(tester.widget<Text>(find.text('\u2022')).style?.color, Colors.red);
    expect(tester.takeException(), isNull);
  });
}
