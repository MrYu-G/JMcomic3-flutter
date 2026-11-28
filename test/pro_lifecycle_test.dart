import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/is_pro.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/access_key_replace_screen.dart';
import 'package:jmcomic3/screens/pro_oh_screen.dart';
import 'package:jmcomic3/screens/pro_screen.dart';

const _channel = MethodChannel('methods');
Future<void> Function(String name, WidgetTester tester)? proCheckpoint;

class _Fixture {
  final calls = <String>[];
  final gates = <String, Completer<void>>{};
  final failures = <String>{};
  bool savedPat = false;
  String username = 'Fixture';
  String binding = '';
  String server = 'HK';

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    final method = request['method'] as String;
    calls.add(method);
    await gates[method]?.future;
    Object response = '';
    if (!failures.contains(method)) {
      switch (method) {
        case 'loadLastLoginUsername':
          response = username;
        case 'get_pro_server_name':
          response = server;
        case 'set_pro_server_name':
          server = request['params'] as String;
        case 'pro_info_all':
          response = {
            'pro_info_af': {'is_pro': true, 'expire': 4102444800},
            'pro_info_pat': {
              'is_pro': true,
              'access_key': savedPat ? 'synthetic-key' : '',
              'pat_id': savedPat ? 'fixture@example.invalid' : '',
              'bind_uid': binding,
              'request_delete': 0,
              're_bind': 0,
              'error_type': 0,
              'error_msg': '',
            },
          };
        case 'check_pat':
          response = {
            'email': 'fixture@example.invalid',
            'bind_user': binding,
            'fd': true,
            're_bind': 0,
          };
        case 'reload_pro':
        case 'input_cd_key':
        case 'reload_pat_account':
          break;
        case 'bind_pat':
          savedPat = true;
          binding = username;
        case 'clear_pat':
          savedPat = false;
          binding = '';
        default:
          throw StateError('Unexpected method: $method');
      }
    }
    return jsonEncode({
      'error_message': failures.contains(method) ? 'Synthetic failure' : '',
      'response_data': response is String ? response : jsonEncode(response),
    });
  }
}

Future<void> _mount(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(420, 900),
  String language = 'en',
  bool dark = false,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: app_theme.lightTheme,
      darkTheme: app_theme.darkTheme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(language),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => RepaintBoundary(
        key: const ValueKey('pro-preview'),
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => screen)),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pump();
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Fixture fixture;
  setUp(() async {
    fixture = _Fixture();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, fixture.handle);
    await reloadIsPro();
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('late account and server loads are safe after page closes', (
    tester,
  ) async {
    fixture.gates['loadLastLoginUsername'] = Completer<void>();
    fixture.gates['get_pro_server_name'] = Completer<void>();
    await _mount(tester, const ProScreen());
    expect(find.text('Loading account…'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    for (final gate in fixture.gates.values) {
      gate.complete();
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('account and server failures expose working retry actions', (
    tester,
  ) async {
    fixture.failures.addAll(['loadLastLoginUsername', 'get_pro_server_name']);
    await _mount(tester, const ProScreen());
    expect(find.text('Account unavailable. Retry'), findsOneWidget);
    await _tap(tester, 'Support server');
    expect(
      fixture.calls.where((m) => m == 'get_pro_server_name'),
      hasLength(2),
    );
    await proCheckpoint?.call('pro-load-failure-compact-en', tester);
    fixture.failures.clear();
    await _tap(tester, 'Support server');
    await _tap(tester, 'Account unavailable. Retry');
    expect(find.text('Fixture'), findsOneWidget);
    expect(find.text('Wind power (HK)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final alternate in [false, true]) {
    testWidgets(
      'support sync single flight and disposal alternate=$alternate',
      (tester) async {
        fixture.gates['reload_pro'] = Completer<void>();
        await _mount(
          tester,
          alternate ? const ProOhScreen() : const ProScreen(),
        );
        final tile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Sync support status'),
        );
        tile.onTap!();
        tile.onTap!();
        await tester.pump();
        expect(fixture.calls.where((m) => m == 'reload_pro'), hasLength(1));
        expect(
          tester
              .widget<ListTile>(
                find.widgetWithText(ListTile, 'Sync support status'),
              )
              .onTap,
          isNull,
        );
        if (alternate) expect(find.text('PAT membership'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        fixture.gates['reload_pro']!.complete();
        await tester.pumpAndSettle();
        expect(fixture.calls.where((m) => m == 'pro_info_all'), hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'support failure restores controls and redeem reserves one prompt',
    (tester) async {
      fixture.failures.add('reload_pro');
      await _mount(tester, const ProScreen());
      await _tap(tester, 'Sync support status');
      expect(find.text('Operation failed. Retry.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Redeem gift code'),
      );
      tile.onTap!();
      tile.onTap!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'synthetic-gift');
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(fixture.calls.where((m) => m == 'input_cd_key'), hasLength(1));
      expect(find.text('Operation complete'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('server save failure keeps previous value and allows retry', (
    tester,
  ) async {
    await _mount(tester, const ProOhScreen());
    fixture.failures.add('set_pro_server_name');
    await _tap(tester, 'Support server');
    await _tap(tester, 'Hydropower (US)');
    expect(find.text('Wind power (HK)'), findsOneWidget);
    expect(find.text('Unable to save. Retry.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    fixture.failures.clear();
    await _tap(tester, 'Support server');
    await _tap(tester, 'Hydropower (US)');
    expect(find.text('Hydropower (US)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final failure in [false, true]) {
    testWidgets('late server save failure=$failure is safe after disposal', (
      tester,
    ) async {
      fixture.gates['set_pro_server_name'] = Completer<void>();
      if (failure) fixture.failures.add('set_pro_server_name');
      await _mount(tester, const ProOhScreen());
      await _tap(tester, 'Support server');
      await _tap(tester, 'Hydropower (US)');
      expect(find.text('Saving…'), findsOneWidget);
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Support server'))
            .onTap,
        isNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      fixture.gates['set_pro_server_name']!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'saved PAT operations refresh shared metadata and recover from errors',
    (tester) async {
      fixture.savedPat = true;
      fixture.binding = 'Fixture';
      await reloadIsPro();
      await _mount(tester, const ProScreen());
      fixture.failures.add('clear_pat');
      await _tap(tester, 'PAT membership');
      await _tap(tester, 'Clear PAT information');
      expect(find.text('Operation failed. Retry.'), findsOneWidget);
      expect(proInfoPat.accessKey, isNotEmpty);
      await tester.pump(const Duration(seconds: 5));
      fixture.failures.clear();
      await _tap(tester, 'PAT membership');
      await _tap(tester, 'Clear PAT information');
      expect(proInfoPat.accessKey, isEmpty);
      expect(find.text('Tap to connect PAT membership'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PAT verification failure retries and does not pop another route',
    (tester) async {
      fixture.failures.add('check_pat');
      await _mount(
        tester,
        const AccessKeyReplaceScreen(accessKey: 'synthetic-key'),
      );
      expect(find.text('Unable to verify the key. Retry.'), findsOneWidget);
      await proCheckpoint?.call('pat-verify-failed-compact-en', tester);
      fixture.failures.clear();
      await _tap(tester, 'Retry');
      expect(find.text('Key verified'), findsOneWidget);
      expect(fixture.calls.where((m) => m == 'check_pat'), hasLength(2));
      await proCheckpoint?.call('pat-ready-compact-en', tester);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('PAT check completion is ignored after disposal', (tester) async {
    fixture.gates['check_pat'] = Completer<void>();
    await _mount(
      tester,
      const AccessKeyReplaceScreen(accessKey: 'synthetic-key'),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    fixture.gates['check_pat']!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'PAT binding is single flight and refreshes after page disposal',
    (tester) async {
      fixture.gates['bind_pat'] = Completer<void>();
      await _mount(
        tester,
        const AccessKeyReplaceScreen(accessKey: 'synthetic-key'),
      );
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Bind to current account'),
      );
      button.onPressed!();
      button.onPressed!();
      await tester.pump();
      expect(fixture.calls.where((m) => m == 'bind_pat'), hasLength(1));
      expect(find.text('Saving…'), findsOneWidget);
      await proCheckpoint?.call('pat-binding-compact-en', tester);
      await tester.pumpWidget(const SizedBox.shrink());
      fixture.gates['bind_pat']!.complete();
      await tester.pumpAndSettle();
      expect(proInfoPat.accessKey, 'synthetic-key');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('PAT save failure retries and returns after success', (
    tester,
  ) async {
    fixture.binding = 'Fixture';
    fixture.failures.add('bind_pat');
    await _mount(
      tester,
      const AccessKeyReplaceScreen(accessKey: 'synthetic-key'),
    );
    await _tap(tester, 'Save key');
    expect(find.text('Unable to save. Retry.'), findsOneWidget);
    expect(find.text('Verify PAT key'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    fixture.failures.clear();
    await _tap(tester, 'Save key');
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
    expect(fixture.calls.where((m) => m == 'bind_pat'), hasLength(2));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PAT without account explains disabled binding at large text', (
    tester,
  ) async {
    fixture.username = '';
    await _mount(
      tester,
      const AccessKeyReplaceScreen(accessKey: 'synthetic-key'),
      size: const Size(320, 780),
      scale: 2,
    );
    await tester.scrollUntilVisible(find.text('Bind to current account'), 300);
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Bind to current account'),
          )
          .onPressed,
      isNull,
    );
    expect(find.text('Sign in before binding a key'), findsOneWidget);
    await proCheckpoint?.call('pat-no-account-large-text-en', tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese wide dark support and PAT preserve localized actions', (
    tester,
  ) async {
    await _mount(
      tester,
      const ProScreen(),
      language: 'zh',
      dark: true,
      size: const Size(1100, 800),
    );
    expect(find.text('发电中心'), findsOneWidget);
    await _tap(tester, 'PAT会员');
    expect(find.text('输入PAT授权码'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.obscureText, isTrue);
    await tester.enterText(find.byType(TextField), 'synthetic-key');
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('验证PAT密钥'), findsOneWidget);
    expect(find.text('绑定到当前账号'), findsOneWidget);
    await proCheckpoint?.call('pat-ready-wide-dark-zh', tester);
    Navigator.of(tester.element(find.byType(AccessKeyReplaceScreen))).pop();
    await tester.pumpAndSettle();
    await proCheckpoint?.call('pro-ready-wide-dark-zh', tester);
    expect(tester.takeException(), isNull);
  });
}
