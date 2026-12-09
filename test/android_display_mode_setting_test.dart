import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/android_display_mode.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/android_display_mode.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/android_display_mode_setting.dart';

Future<void> Function(String name, WidgetTester tester)? displayModeCheckpoint;

const _rawModes = [
  {'id': 1, 'width': 1080, 'height': 2400, 'refreshRate': 60.0},
  {'id': 2, 'width': 1080, 'height': 2400, 'refreshRate': 120.0},
  {'id': 3, 'width': 1440, 'height': 3200, 'refreshRate': 120.0},
];
const _legacy =
    '{id=99, width=1080, height=2400, refreshRate=120.0, '
    'alternativeRefreshRates=[60.0]}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('methods');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late String stored;
  late List<int> applied;
  late bool failApply;
  late bool failSave;
  Completer<void>? applying;

  setUp(() async {
    stored = '';
    applied = [];
    failApply = false;
    failSave = false;
    applying = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'androidGetModes') return _rawModes;
      if (call.method == 'androidSetMode') {
        final id = (call.arguments as Map)['modeId'] as int;
        applied.add(id);
        await applying?.future;
        if (failApply) throw PlatformException(code: 'display_mode');
        return null;
      }
      final request = jsonDecode(call.arguments as String) as Map;
      var response = '';
      switch (request['method']) {
        case 'load_property':
          if (request['params'] != 'androidDisplayMode') {
            throw StateError('Unexpected display property');
          }
          response = stored;
        case 'save_property':
          final params = jsonDecode(request['params'] as String) as Map;
          if (params['k'] != 'androidDisplayMode') {
            throw StateError('Unexpected display property');
          }
          if (failSave) throw PlatformException(code: 'synthetic_save');
          stored = params['v'] as String;
        default:
          throw StateError('Unexpected display fixture operation');
      }
      return jsonEncode({'error_message': '', 'response_data': response});
    });
    await androidDisplayMode.load();
    applied.clear();
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('typed native modes retain rates and distinguish resolutions', () async {
    final modes = await methods.loadAndroidModes();
    expect(modes.map((mode) => mode.label), [
      '60 Hz · 1080 × 2400',
      '120 Hz · 1080 × 2400',
      '120 Hz · 1440 × 3200',
    ]);
    expect(modes.map((mode) => mode.id), [1, 2, 3]);
    expect(
      AndroidDisplayMode.decode([
        {'id': 4, 'width': 1080, 'height': 2400, 'refreshRate': 59.94},
      ]).single.label,
      '59.94 Hz · 1080 × 2400',
    );
    expect(
      () => AndroidDisplayMode.decode([
        {'id': 1, 'width': 0, 'height': 2400, 'refreshRate': 60},
      ]),
      throwsFormatException,
    );
    expect(() => AndroidDisplayMode.decode(['120Hz']), throwsFormatException);
  });

  test(
    'native mode unavailability retains the established empty list policy',
    () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'unavailable'),
      );
      expect(await methods.loadAndroidModes(), isEmpty);
    },
  );

  test(
    'legacy mode text and nested saved values resolve current device IDs',
    () async {
      stored = jsonEncode(jsonEncode(_legacy));
      await androidDisplayMode.load();
      expect(androidDisplayMode.selected?.id, 2);
      expect(applied, [2]);
      await androidDisplayMode.select(androidDisplayMode.selected);
      expect(stored, '1080x2400@120.0');
      await androidDisplayMode.load();
      expect(androidDisplayMode.selected?.id, 2);
      stored = '1080x2400@144.0';
      await androidDisplayMode.load();
      expect(androidDisplayMode.selected, isNull);
      expect(applied.last, 0);
    },
  );

  test('failed native apply preserves selected and stored values', () async {
    failApply = true;
    await expectLater(
      androidDisplayMode.select(androidDisplayMode.modes[1]),
      throwsA(isA<PlatformException>()),
    );
    expect(stored, isEmpty);
    expect(androidDisplayMode.selected, isNull);
    expect(androidDisplayMode.applying, isFalse);
    expect(applied, [2]);
  });

  test('failed persistence restores the previous native request', () async {
    failSave = true;
    await expectLater(
      androidDisplayMode.select(androidDisplayMode.modes[1]),
      throwsA(isA<PlatformException>()),
    );
    expect(applied, [2, 0]);
    expect(stored, isEmpty);
    expect(androidDisplayMode.selected, isNull);
    expect(androidDisplayMode.applying, isFalse);
  });

  Future<void> pumpSetting(
    WidgetTester tester,
    String language, {
    bool dark = false,
    double width = 390,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('display-mode-preview'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const Scaffold(body: AndroidDisplayModeSetting()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final language in ['en', 'zh']) {
    testWidgets(
      'refresh options are readable and default/cancel remain distinct $language',
      (tester) async {
        final defaultLabel = language == 'en' ? 'System default' : '跟随系统';
        await pumpSetting(tester, language, dark: language == 'zh');
        expect(find.text(defaultLabel), findsOneWidget);
        await tester.tap(find.byType(ListTile));
        await tester.pumpAndSettle();
        expect(find.byType(SimpleDialogOption), findsNWidgets(4));
        expect(find.text('120 Hz · 1080 × 2400'), findsOneWidget);
        expect(find.textContaining('alternativeRefreshRates'), findsNothing);
        await displayModeCheckpoint?.call('refresh-options-$language', tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(applied, isEmpty);
        await tester.tap(find.byType(ListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.text('120 Hz · 1080 × 2400'));
        await tester.pumpAndSettle();
        expect(applied, [2]);
        expect(stored, '1080x2400@120.0');
        expect(find.text('120 Hz · 1080 × 2400'), findsOneWidget);
        await displayModeCheckpoint?.call('refresh-selected-$language', tester);
        await tester.tap(find.byType(ListTile));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(SimpleDialog),
            matching: find.text(defaultLabel),
          ),
        );
        await tester.pumpAndSettle();
        expect(applied, [2, 0]);
        expect(stored, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'pending mode apply disables reentry and survives setting disposal',
    (tester) async {
      await pumpSetting(tester, 'en', width: 1100);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      applying = Completer<void>();
      await tester.tap(find.text('120 Hz · 1080 × 2400'));
      await tester.pumpAndSettle();
      expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      applying!.complete();
      await tester.pumpAndSettle();
      expect(applied, [2]);
      expect(stored, '1080x2400@120.0');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('native failure displays feedback and allows retry', (
    tester,
  ) async {
    await pumpSetting(tester, 'en');
    failApply = true;
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('120 Hz · 1080 × 2400'));
    await tester.pumpAndSettle();
    expect(find.text('Could not apply setting. Please retry.'), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);
    expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNotNull);
    await displayModeCheckpoint?.call('refresh-failed-en', tester);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
