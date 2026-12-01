import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/quiet_reading_mode.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/reader/reader_quiet_mode_setting.dart';
import 'package:jmcomic3/screens/reader/reader_setting_tile.dart';

Future<void> Function(String name, WidgetTester tester)? quietModeCheckpoint;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('methods');
  var storedValue = '';
  var saves = 0;
  Completer<void>? saveGate;
  var failSave = false;

  setUp(() async {
    storedValue = '';
    saves = 0;
    saveGate = null;
    failSave = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          // Native UI callbacks may run outside the matcher's test zone.
          if (call.method != 'invoke') {
            throw StateError('Unexpected property call: ${call.method}');
          }
          final payload = jsonDecode(call.arguments as String) as Map;
          var response = '';
          if (payload['method'] == 'load_property') {
            if (payload['params'] != 'quietReadingMode') {
              throw StateError('Unexpected property key');
            }
            response = storedValue;
          } else if (payload['method'] == 'save_property') {
            final params = jsonDecode(payload['params'] as String) as Map;
            if (params['k'] != 'quietReadingMode') {
              throw StateError('Unexpected property key');
            }
            saves++;
            await saveGate?.future;
            if (failSave) throw PlatformException(code: 'fixture-save-failed');
            storedValue = params['v'] as String;
          } else {
            throw StateError('Unexpected property method');
          }
          return jsonEncode({'error_message': '', 'response_data': response});
        });
    await initQuietReadingMode();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'quiet mode defaults off and saved enabled value survives reload',
    () async {
      expect(quietReadingMode.value, isFalse);
      await setQuietReadingMode(true);
      expect(storedValue, 'true');
      expect(quietReadingMode.value, isTrue);
      await initQuietReadingMode();
      expect(quietReadingMode.value, isTrue);
      storedValue = 'invalid';
      await initQuietReadingMode();
      expect(quietReadingMode.value, isFalse);
      storedValue = '"true"';
      await initQuietReadingMode();
      expect(quietReadingMode.value, isTrue);
    },
  );

  test('failed persistence retains the current visible state', () async {
    failSave = true;
    await expectLater(
      setQuietReadingMode(true),
      throwsA(isA<PlatformException>()),
    );
    expect(quietReadingMode.value, isFalse);
    expect(storedValue, isEmpty);
  });

  Widget setting({
    Locale locale = const Locale('en'),
    bool readerPanel = false,
  }) => RepaintBoundary(
    key: const ValueKey('quiet-mode-setting-surface'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: app_theme.lightTheme,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        backgroundColor: readerPanel ? const Color(0xDD000000) : null,
        body: SizedBox(
          width: 300,
          height: 200,
          child: ReaderQuietModeSetting(readerPanel: readerPanel),
        ),
      ),
    ),
  );

  for (final locale in [const Locale('en'), const Locale('zh')]) {
    testWidgets(
      'quiet switch saves once and localizes ${locale.languageCode}',
      (tester) async {
        saveGate = Completer<void>();
        await tester.pumpWidget(setting(locale: locale));
        await tester.pumpAndSettle();
        expect(
          find.text(locale.languageCode == 'zh' ? '沉浸阅读' : 'Immersive reading'),
          findsOneWidget,
        );
        await quietModeCheckpoint?.call(
          'quiet-setting-off-${locale.languageCode}',
          tester,
        );
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(saves, 1);
        expect(
          tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
          isNull,
        );
        await tester.tap(find.byType(Switch));
        expect(saves, 1);
        saveGate!.complete();
        await tester.pumpAndSettle();
        expect(storedValue, 'true');
        expect(
          tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isTrue,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await initQuietReadingMode();
        await tester.pumpWidget(setting(locale: locale, readerPanel: true));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ReaderSettingTile>(find.byType(ReaderSettingTile))
              .toggled,
          isTrue,
        );
        expect(tester.takeException(), isNull);
        await quietModeCheckpoint?.call(
          'quiet-tile-on-${locale.languageCode}',
          tester,
        );
      },
    );
  }

  testWidgets('reader setting exposes toggle and saving-disabled semantics', (
    tester,
  ) async {
    await setQuietReadingMode(true);
    await tester.pumpWidget(setting(readerPanel: true));
    await tester.pumpAndSettle();
    final tile = find.byType(ReaderSettingTile);
    final toggleSemantics = find.descendant(
      of: tile,
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.toggled != null,
      ),
    );
    expect(
      tester.getSemantics(toggleSemantics),
      isSemantics(
        hasToggledState: true,
        isToggled: true,
        isButton: false,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    saveGate = Completer<void>();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(toggleSemantics),
      isSemantics(
        isToggled: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    saveGate!.complete();
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(toggleSemantics),
      isSemantics(isToggled: false, isEnabled: true, hasTapAction: true),
    );
  });

  testWidgets('failed switch save reports the error and allows retry', (
    tester,
  ) async {
    failSave = true;
    await tester.pumpWidget(setting());
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Unable to save. Retry.'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    failSave = false;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving during save does not update a disposed setting', (
    tester,
  ) async {
    saveGate = Completer<void>();
    await tester.pumpWidget(setting());
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    saveGate!.complete();
    await tester.pumpAndSettle();
    expect(quietReadingMode.value, isTrue);
    expect(tester.takeException(), isNull);
  });
}
