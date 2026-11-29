import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/login.dart' as account;
import 'package:jmcomic3/configs/no_animation.dart';
import 'package:jmcomic3/configs/proxy.dart';
import 'package:jmcomic3/configs/two_page_direction.dart';
import 'package:jmcomic3/configs/volume_key_control.dart';
import 'package:jmcomic3/configs/web_dav_password.dart';
import 'package:jmcomic3/configs/web_dav_sync_switch.dart';
import 'package:jmcomic3/configs/web_dav_url.dart';
import 'package:jmcomic3/configs/web_dav_username.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/settings_screen.dart';

const _channel = MethodChannel('methods');
Future<void> Function(String name, WidgetTester tester)? logoutCheckpoint;

class _Fixture {
  final requests = <String>[];
  final gates = <String, Completer<void>>{};
  final failures = <String>{};

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    final method = request['method'] as String;
    requests.add(method);
    await gates[method]?.future;
    Object response = '';
    switch (method) {
      case 'load_property':
      case 'save_property':
      case 'get_proxy':
      case 'logout':
        break;
      case 'pre_login':
        response = {
          'pre_set': true,
          'pre_login': true,
          'self_info': _self,
          'message': '',
        };
      case 'login':
        response = _self;
      case 'favorite':
        response = {
          'total': 0,
          'count': 0,
          'list': <Object>[],
          'folder_list': [
            {'FID': 3, 'UID': 42, 'name': 'Saved fixture'},
          ],
        };
      case 'pro_info_all':
        response = {
          'pro_info_af': {'is_pro': true, 'expire': 4102444800},
          'pro_info_pat': {'is_pro': true},
        };
      default:
        throw StateError('Unexpected method: $method');
    }
    return jsonEncode({
      'error_message': failures.contains(method) ? 'Synthetic failure' : '',
      'response_data': response is String ? response : jsonEncode(response),
    });
  }

  static final _self = {
    'uid': 42,
    'username': 'Fixture',
    'email': 'fixture@example.invalid',
    'emailverified': 'yes',
    'photo': '?v=0?v=',
    'fname': 'Fixture',
    'gender': '',
    'message': '',
    'coin': 0,
    'album_favorites': 0,
    's': '',
    'level_name': 'Reader',
    'level': 1,
    'nextLevelExp': 100,
    'exp': '0',
    'expPercent': 0.0,
    'badges': <Object>[],
    'album_favorites_max': 100,
  };
}

Future<BuildContext> _mount(WidgetTester tester) async {
  late BuildContext result;
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) =>
          RepaintBoundary(key: const ValueKey('logout-preview'), child: child!),
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          result = context;
          return Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
              child: const Text('Open settings'),
            ),
          );
        },
      ),
    ),
  );
  await account.initLogin(result);
  await tester.pumpAndSettle();
  expect(account.hasJwtAccess, isTrue);
  expect(account.favData.single.name, 'Saved fixture');
  return result;
}

Future<void> _openSettings(WidgetTester tester) async {
  await initProxy();
  await initNoAnimation();
  await initTwoPageDirection();
  await initVolumeKeyControl();
  await initWebDavSyncSwitch();
  await initWebDavUrl();
  await initWebDavUserName();
  await initWebDavPassword();
  await tester.tap(find.text('Open settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Account & Network'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Clear Account Data'));
}

Future<void> _confirmLogout(WidgetTester tester) async {
  await tester.tap(find.text('Clear Account Data'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Confirm'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Fixture fixture;
  setUp(() {
    fixture = _Fixture();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, fixture.handle);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets(
    'logout clears shared state after UI closes and rejects old folders',
    (tester) async {
      final context = await _mount(tester);
      fixture.gates['favorite'] = Completer<void>();
      final favorite = account.fav(context);
      await tester.pump();
      fixture.gates['logout'] = Completer<void>();
      final pending = account.logout();
      var changes = 0;
      void changed(_) => changes++;
      account.loginEvent.subscribe(changed);
      try {
        await tester.pumpWidget(const SizedBox.shrink());
        fixture.gates['logout']!.complete();
        await pending;
        expect(account.hasJwtAccess, isFalse);
        expect(account.loginStatus, account.LoginStatus.notSet);
        expect(account.favData, isEmpty);
        expect(account.loginMessage, isEmpty);
        expect(changes, 1);
        fixture.gates['favorite']!.complete();
        expect(await favorite, isFalse);
        expect(account.favData, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        account.loginEvent.unsubscribe(changed);
      }
    },
  );

  for (final method in ['pre_login', 'login']) {
    for (final fail in [false, true]) {
      testWidgets(
        'old $method ${fail ? 'error' : 'success'} cannot undo logout',
        (tester) async {
          final context = await _mount(tester);
          fixture.gates[method] = Completer<void>();
          final pending = method == 'pre_login'
              ? account.initLogin(context)
              : account.login('fixture', 'synthetic', context);
          await tester.pump();
          await account.logout();
          if (fail) fixture.failures.add(method);
          fixture.gates[method]!.complete();
          await pending;
          await tester.pumpAndSettle();
          expect(account.loginStatus, account.LoginStatus.notSet);
          expect(account.loginMessage, isEmpty);
          expect(account.favData, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'logout is single flight and failure preserves account for retry',
    (tester) async {
      await _mount(tester);
      fixture.failures.add('logout');
      fixture.gates['logout'] = Completer<void>();
      final first = account.logout();
      final second = account.logout();
      expect(identical(first, second), isTrue);
      final failure = expectLater(first, throwsA(isA<StateError>()));
      fixture.gates['logout']!.complete();
      await failure;
      expect(fixture.requests.where((m) => m == 'logout'), hasLength(1));
      expect(account.selfInfo.uid, 42);
      expect(account.hasJwtAccess, isTrue);
      expect(account.favData, hasLength(1));
      fixture.failures.remove('logout');
      await account.logout();
      expect(fixture.requests.where((m) => m == 'logout'), hasLength(2));
      expect(account.hasJwtAccess, isFalse);
    },
  );

  testWidgets('new sign-in waits for a pending logout before starting', (
    tester,
  ) async {
    final context = await _mount(tester);
    fixture.gates['logout'] = Completer<void>();
    final pendingLogout = account.logout();
    final pendingLogin = account.login('fixture', 'synthetic', context);
    await tester.pump();
    expect(fixture.requests.where((m) => m == 'login'), isEmpty);
    fixture.gates['logout']!.complete();
    await pendingLogout;
    await pendingLogin;
    await tester.pumpAndSettle();
    expect(account.hasJwtAccess, isTrue);
    expect(account.favData, hasLength(1));
  });

  testWidgets(
    'settings prevents duplicate logout and can close during request',
    (tester) async {
      final context = await _mount(tester);
      await _openSettings(tester);
      fixture.gates['logout'] = Completer<void>();
      final tile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Clear Account Data'),
      );
      tile.onTap!();
      tile.onTap!();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Processing…'), findsOneWidget);
      await logoutCheckpoint?.call('settings-logout-pending', tester);
      expect(
        tester
            .widget<ListTile>(
              find.widgetWithText(ListTile, 'Clear Account Data'),
            )
            .onTap,
        isNull,
      );
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      fixture.gates['logout']!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Open settings'), findsOneWidget);
      expect(account.hasJwtAccess, isFalse);
      expect(account.favData, isEmpty);
      expect(fixture.requests.where((m) => m == 'logout'), hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('settings reports failed logout and offers another attempt', (
    tester,
  ) async {
    await _mount(tester);
    await _openSettings(tester);
    fixture.failures.add('logout');
    await _confirmLogout(tester);
    expect(find.text('Unable to clear the account. Retry.'), findsOneWidget);
    await logoutCheckpoint?.call('settings-logout-failed', tester);
    expect(account.hasJwtAccess, isTrue);
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Clear Account Data'))
          .onTap,
      isNotNull,
    );
    await tester.pump(const Duration(seconds: 5));
    await _confirmLogout(tester);
    expect(fixture.requests.where((m) => m == 'logout'), hasLength(2));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });
}
