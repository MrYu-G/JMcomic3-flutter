import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_comments_list.dart';

const _channel = MethodChannel('methods');

Future<void> Function(String name, WidgetTester tester)? replyRefreshCheckpoint;

Map<String, Object?> _comment({bool refreshed = false, bool child = false}) => {
  'AID': 101,
  'CID': child ? 301 : 201,
  'UID': 42,
  'username': 'Fixture',
  'nickname': 'Fixture reader',
  'likes': 0,
  'gender': '',
  'update_at': '',
  'addtime': '2026-11-29',
  'parent_CID': child ? 201 : 0,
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
  'content': child
      ? 'A synthetic reply'
      : refreshed
      ? 'Updated parent comment'
      : 'Existing parent comment',
  'photo': '?v=0?v=',
  'spoiler': 0,
  'replys': refreshed && !child ? [_comment(child: true)] : <Object>[],
};

class _Fixture {
  final requests = <Map<String, dynamic>>[];
  Completer<void>? refreshGate;
  String result = 'success';
  bool posted = false;
  bool failRefresh = false;
  bool missingParent = false;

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
        if (posted) await refreshGate?.future;
        return response({
          'total': 2,
          'list': posted && missingParent
              ? <Object>[]
              : [_comment(refreshed: posted)],
        }, error: posted && failRefresh ? 'Synthetic refresh failure' : '');
      case 'comment':
      case 'child_comment':
        posted = result == 'success';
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

Future<void> _openComments(
  WidgetTester tester, {
  bool nextPage = false,
  bool chineseDark = false,
}) async {
  await tester.binding.setSurfaceSize(
    chineseDark ? const Size(1100, 800) : const Size(420, 900),
  );
  addTearDown(() => tester.binding.setSurfaceSize(null));
  late BuildContext loginContext;
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('comment-reply-preview'),
      child: MaterialApp(
        theme: chineseDark ? app_theme.darkTheme : app_theme.lightTheme,
        locale: Locale(chineseDark ? 'zh' : 'en'),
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
                        child: ComicCommentsList(
                          mode: 'manhua',
                          aid: null,
                          uid: 42,
                        ),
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
    ),
  );
  await initLogin(loginContext);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open comments'));
  await tester.pumpAndSettle();
  if (nextPage) {
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Existing parent comment'));
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester, {bool chinese = false}) async {
  await tester.tap(find.text(chinese ? '我有话要讲' : 'Say something'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), 'A synthetic reply');
  final confirm = tester.element(find.byType(TextField)).l10n.confirm;
  await tester.tap(find.text(confirm));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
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
    'confirmed reply refreshes child and parent using original scope',
    (tester) async {
      await _openComments(tester, nextPage: true);
      await _submit(tester);
      await tester.pumpAndSettle();
      expect(fixture.count('child_comment'), 1);
      expect(find.text('A synthetic reply'), findsOneWidget);
      expect(find.text('Updated parent comment'), findsOneWidget);
      expect(find.text('Comment posted'), findsOneWidget);
      final queries = fixture.requests
          .where((request) => request['method'] == 'forum')
          .map((request) => jsonDecode(request['params'] as String))
          .toList();
      expect(queries.last, {
        'mode': 'manhua',
        'aid': null,
        'uid': 42,
        'page': 2,
      });
      await replyRefreshCheckpoint?.call('reply-refreshed-en', tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Updated parent comment'), findsOneWidget);
      expect(fixture.count('forum'), 3);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('rejected reply does not reload or append a reply', (
    tester,
  ) async {
    fixture.result = 'rejected';
    await _openComments(tester);
    await _submit(tester);
    await tester.pumpAndSettle();
    expect(fixture.count('forum'), 1);
    expect(find.text('A synthetic reply'), findsNothing);
    expect(find.text('Comment failed'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  for (final missingParent in [false, true]) {
    testWidgets(
      'refresh failure (missing parent: $missingParent) retries only read',
      (tester) async {
        fixture.failRefresh = !missingParent;
        fixture.missingParent = missingParent;
        await _openComments(tester);
        await _submit(tester);
        await tester.pumpAndSettle();
        expect(find.text('Comment posted'), findsOneWidget);
        expect(find.text('Comment failed'), findsNothing);
        expect(find.text('Existing parent comment'), findsOneWidget);
        expect(
          find.text('Reply posted. Unable to refresh replies.'),
          findsOneWidget,
        );
        expect(find.text('Retry refresh'), findsOneWidget);
        await replyRefreshCheckpoint?.call(
          missingParent ? 'reply-target-missing-en' : 'reply-refresh-error-en',
          tester,
        );
        fixture.failRefresh = false;
        fixture.missingParent = false;
        fixture.refreshGate = Completer<void>();
        await tester.tap(find.text('Retry refresh'));
        await tester.tap(find.text('Retry refresh'));
        expect(fixture.count('forum'), 3);
        fixture.refreshGate!.complete();
        await tester.pumpAndSettle();
        expect(fixture.count('child_comment'), 1);
        expect(fixture.count('forum'), 3);
        expect(find.text('A synthetic reply'), findsOneWidget);
        expect(find.text('Retry refresh'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 5));
      },
    );
  }

  testWidgets('refresh is single flight and may finish after leaving replies', (
    tester,
  ) async {
    fixture.refreshGate = Completer<void>();
    await _openComments(tester);
    await _submit(tester);
    expect(find.text('Refreshing replies…'), findsOneWidget);
    expect(find.text('Say something'), findsNothing);
    expect(fixture.count('forum'), 2);
    await replyRefreshCheckpoint?.call('reply-refreshing-en', tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    fixture.refreshGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Updated parent comment'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Chinese refresh feedback stays recoverable on expanded layout', (
    tester,
  ) async {
    fixture.failRefresh = true;
    await _openComments(tester, chineseDark: true);
    await _submit(tester, chinese: true);
    await tester.pumpAndSettle();
    expect(find.text('回复已发表，但暂时无法刷新回复列表。'), findsOneWidget);
    expect(find.text('评论成功'), findsOneWidget);
    await replyRefreshCheckpoint?.call('reply-refresh-error-zh-dark', tester);
    fixture.failRefresh = false;
    await tester.tap(find.text('重试刷新'));
    await tester.pumpAndSettle();
    expect(find.text('A synthetic reply'), findsOneWidget);
    expect(fixture.count('child_comment'), 1);
    expect(tester.takeException(), isNull);
    await replyRefreshCheckpoint?.call('reply-refreshed-zh-dark', tester);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('pending reply refresh may finish after all owners dispose', (
    tester,
  ) async {
    fixture.refreshGate = Completer<void>();
    await _openComments(tester);
    await _submit(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    fixture.refreshGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Open comments'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });
}
