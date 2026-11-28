import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_comments_list.dart';

const _channel = MethodChannel('methods');

Map<String, Object?> _comment() => {
  'AID': 101,
  'CID': 201,
  'UID': 42,
  'username': 'Fixture',
  'nickname': 'Fixture reader',
  'likes': 0,
  'gender': '',
  'update_at': '',
  'addtime': '2026-11-29',
  'parent_CID': 0,
  'expinfo': {
    'level_name': 'Reader',
    'level': 1,
    'nextLevelExp': 100,
    'exp': '0',
    'expPercent': 0.0,
    'uid': 42,
    'badges': <Object>[],
  },
  'name': 'Fixture comic',
  'content': 'Existing parent comment',
  'photo': '?v=0?v=',
  'spoiler': 0,
  'replys': <Object>[],
};

class _Fixture {
  final requests = <Map<String, dynamic>>[];
  Completer<void>? postGate;
  String result = 'success';

  int count(String method) =>
      requests.where((request) => request['method'] == method).length;

  String response(Object? value, {String error = ''}) => jsonEncode({
    'error_message': error,
    'response_data': value is String ? value : jsonEncode(value),
  });

  Future<String> handle(MethodCall call) async {
    final request = Map<String, dynamic>.from(
      jsonDecode(call.arguments as String),
    );
    requests.add(request);
    switch (request['method']) {
      case 'load_property':
      case 'save_property':
        return response('');
      case 'pre_login':
        return response({
          'pre_set': true,
          'pre_login': true,
          'message': '',
          'self_info': {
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
          },
        });
      case 'favorite':
        return response({
          'total': 0,
          'count': 0,
          'list': <Object>[],
          'folder_list': <Object>[],
        });
      case 'pro_info_all':
        return response({
          'pro_info_af': {'is_pro': true, 'expire': 4102444800},
          'pro_info_pat': {'is_pro': true},
        });
      case 'forum':
        return response({
          'total': 1,
          'list': [_comment()],
        });
      case 'comment':
      case 'child_comment':
        await postGate?.future;
        return response({
          'status': result == 'success' ? 'ok' : 'failed',
          'cid': result == 'success' ? 301 : 0,
          'aid': 101,
          'msg': '',
        }, error: result == 'error' ? 'Synthetic request failure' : '');
      default:
        throw StateError('Unexpected method: ${request['method']}');
    }
  }
}

Future<void> _openComments(WidgetTester tester, {bool replies = false}) async {
  late BuildContext loginContext;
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
          loginContext = context;
          return Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => const Scaffold(
                    body: SingleChildScrollView(
                      child: ComicCommentsList(mode: null, aid: 101),
                    ),
                  ),
                ),
              ),
              child: const Text('Open comments'),
            ),
          );
        },
      ),
    ),
  );
  await initLogin(loginContext);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open comments'));
  await tester.pumpAndSettle();
  if (replies) {
    await tester.tap(find.text('Existing parent comment'));
    await tester.pumpAndSettle();
  }
}

Future<void> _submit(WidgetTester tester) async {
  await tester.tap(find.text('Say something'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), 'A synthetic comment');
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

  for (final replies in [false, true]) {
    for (final result in ['success', 'rejected', 'error']) {
      testWidgets('late $result after closing replies=$replies is ignored', (
        tester,
      ) async {
        fixture.postGate = Completer<void>();
        fixture.result = result;
        await _openComments(tester, replies: replies);
        await _submit(tester);
        expect(fixture.count(replies ? 'child_comment' : 'comment'), 1);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        fixture.postGate!.complete();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(fixture.count('forum'), 1);
        expect(find.text('Comment posted'), findsNothing);
        expect(find.text('Comment failed'), findsNothing);
        expect(
          find.text(replies ? 'Say something' : 'Open comments'),
          findsOneWidget,
        );
      });
    }
  }

  testWidgets('mounted successful post still refreshes the list', (
    tester,
  ) async {
    await _openComments(tester);
    await _submit(tester);
    expect(fixture.count('comment'), 1);
    expect(fixture.count('forum'), 2);
    expect(find.text('Comment posted'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('mounted rejected post keeps the list and reports failure', (
    tester,
  ) async {
    fixture.result = 'rejected';
    await _openComments(tester);
    await _submit(tester);
    expect(fixture.count('comment'), 1);
    expect(fixture.count('forum'), 1);
    expect(find.text('Comment failed'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });
}
