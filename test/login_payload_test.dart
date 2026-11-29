import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/login.dart' as account;
import 'package:jmcomic3/l10n/app_localizations.dart';

const _channel = MethodChannel('methods');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, Object?> identity;
  late List<String> requests;
  bool missingPreLoginIdentity = false;

  setUp(() {
    requests = [];
    missingPreLoginIdentity = false;
    identity = {
      'uid': 42,
      'username': 'Fixture',
      'email': '',
      'emailverified': '',
      'photo': '',
      'fname': '',
      'gender': '',
      'message': '',
      'coin': 0,
      'album_favorites': 0,
      // A cookie-only login has no token in the normalized Dart payload.
      's': '',
      'level_name': '',
      'level': 1,
      'nextLevelExp': 100,
      'exp': '0',
      'expPercent': 0.0,
      'badges': <Object>[],
      'album_favorites_max': 100,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          final method = request['method'] as String;
          requests.add(method);
          final Object response;
          switch (method) {
            case 'load_property':
            case 'save_property':
              response = '';
            case 'login':
              response = identity;
            case 'pre_login':
              response = {
                'pre_set': true,
                'pre_login': true,
                'self_info': missingPreLoginIdentity ? null : identity,
                'message': '',
              };
            case 'favorite':
              response = {
                'total': 0,
                'count': 0,
                'list': <Object>[],
                'folder_list': <Object>[],
              };
            case 'pro_info_all':
              response = {
                'pro_info_af': {'is_pro': false, 'expire': 0},
                'pro_info_pat': {'is_pro': false},
              };
            default:
              throw StateError('Unexpected method: $method');
          }
          return jsonEncode({
            'error_message': '',
            'response_data': response is String
                ? response
                : jsonEncode(response),
          });
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  Future<BuildContext> mount(WidgetTester tester) async {
    late BuildContext result;
    await tester.pumpWidget(
      MaterialApp(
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
            return const Scaffold();
          },
        ),
      ),
    );
    return result;
  }

  for (final automatic in [false, true]) {
    final route = automatic ? 'pre-login' : 'interactive login';
    for (final uid in <Object?>[0, -1, null, 1.5, '42', <String, Object>{}]) {
      testWidgets(
        '$route rejects invalid UID $uid before account publication',
        (tester) async {
          final context = await mount(tester);
          identity['uid'] = uid;
          if (automatic) {
            await account.initLogin(context);
          } else {
            await account.login('fixture', 'fixture', context);
          }
          await tester.pumpAndSettle();
          expect(account.hasJwtAccess, isFalse);
          expect(account.loginStatus, account.LoginStatus.loginField);
          expect(account.loginMessage, contains('invalid data'));
          expect(requests, isNot(contains('save_property')));
          expect(requests, isNot(contains('favorite')));
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets('$route accepts positive UID without a Dart token', (
      tester,
    ) async {
      final context = await mount(tester);
      if (automatic) {
        await account.initLogin(context);
      } else {
        await account.login('fixture', 'fixture', context);
      }
      await tester.pumpAndSettle();
      expect(account.hasJwtAccess, isTrue);
      expect(account.selfInfo.uid, 42);
      expect(requests, contains('save_property'));
      expect(requests, contains('favorite'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('pre-login success without an identity is rejected', (
    tester,
  ) async {
    final context = await mount(tester);
    missingPreLoginIdentity = true;
    await account.initLogin(context);
    await tester.pumpAndSettle();
    expect(account.hasJwtAccess, isFalse);
    expect(account.loginMessage, contains('invalid data'));
    expect(requests, isNot(contains('save_property')));
    expect(requests, isNot(contains('favorite')));
  });
}
