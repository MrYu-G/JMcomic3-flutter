import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/daily_sign.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/app_screen.dart';

const _channel = MethodChannel('methods');

class _Fixture {
  int uid = 42;
  bool fail = false;
  final dailyUids = <int>[];
  Completer<void>? dailyGate;

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    Object? response = '';
    var error = '';
    switch (request['method']) {
      case 'load_property':
      case 'save_property':
        break;
      case 'pre_login':
        response = {
          'pre_set': true,
          'pre_login': true,
          'message': '',
          'self_info': {
            'uid': uid,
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
          },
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
          'pro_info_af': {'is_pro': true, 'expire': 4102444800},
          'pro_info_pat': {'is_pro': true},
        };
      case 'daily':
        dailyUids.add(int.parse(request['params'] as String));
        await dailyGate?.future;
        error = fail ? 'Synthetic daily failure' : '';
        response = 'Daily confirmed';
      case 'categories':
        response = {'categories': <Object>[], 'blocks': <Object>[]};
      case 'comics':
        response = {'total': 0, 'content': <Object>[]};
      case 'last_search_histories':
        response = <Object>[];
      default:
        throw StateError('Unexpected method: ${request['method']}');
    }
    return jsonEncode({
      'error_message': error,
      'response_data': response is String ? response : jsonEncode(response),
    });
  }
}

Future<BuildContext> _mount(WidgetTester tester) async {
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
          return const Scaffold(body: Text('Daily fixture'));
        },
      ),
    ),
  );
  await initLogin(result);
  await tester.pumpAndSettle();
  dailySignStatus = DailySignStatus.unchecked;
  return result;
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
    dailySignStatus = DailySignStatus.unchecked;
  });

  testWidgets('daily request is single flight and keeps the captured account', (
    tester,
  ) async {
    final context = await _mount(tester);
    fixture.dailyGate = Completer<void>();
    final pending = checkDailySignStatus(context, toast: true);
    await checkDailySignStatus(context, toast: true);
    expect(fixture.dailyUids, [42]);
    expect(dailySignStatus, DailySignStatus.checking);
    fixture.uid = 43;
    await initLogin(context);
    refreshDailySignScope();
    fixture.dailyGate!.complete();
    await pending;
    await tester.pumpAndSettle();
    expect(dailySignStatus, DailySignStatus.unchecked);
    expect(find.text('Daily confirmed'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'daily completion updates shared state after initiating UI closes',
    (tester) async {
      final context = await _mount(tester);
      fixture.dailyGate = Completer<void>();
      final pending = checkDailySignStatus(context, toast: true);
      await tester.pumpWidget(const SizedBox.shrink());
      fixture.dailyGate!.complete();
      await pending;
      await tester.pumpAndSettle();
      expect(dailySignStatus, DailySignStatus.signed);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed daily call remains manually retryable', (tester) async {
    final context = await _mount(tester);
    fixture.fail = true;
    await checkDailySignStatus(context, toast: true);
    await tester.pumpAndSettle();
    expect(dailySignStatus, DailySignStatus.error);
    fixture.fail = false;
    await checkDailySignStatus(context, toast: true);
    await tester.pumpAndSettle();
    expect(fixture.dailyUids, [42, 42]);
    expect(dailySignStatus, DailySignStatus.signed);
    expect(find.text('Daily confirmed'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('app foreground and account changes recheck the current scope', (
    tester,
  ) async {
    await _mount(tester);
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(fixture.dailyUids, [42]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    dailySignStatus = DailySignStatus.unchecked;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(fixture.dailyUids, [42, 42]);
    fixture.uid = 43;
    await initLogin(tester.element(find.byType(AppScreen)));
    await tester.pumpAndSettle();
    expect(fixture.dailyUids, [42, 42, 43]);
    expect(dailySignStatus, DailySignStatus.signed);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
