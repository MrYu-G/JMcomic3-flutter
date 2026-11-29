import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_comments_list.dart';

Future<void> Function(String name, WidgetTester tester)? commentLikeCheckpoint;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('like count is part of the comment row without an inert action', (
    tester,
  ) async {
    final requests = <String>[];
    const channel = MethodChannel('methods');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          requests.add(request['method'] as String);
          expect(request['method'], 'forum');
          return jsonEncode({
            'error_message': '',
            'response_data': jsonEncode({
              'total': 1,
              'list': [
                {
                  'AID': 101,
                  'CID': 201,
                  'UID': 42,
                  'username': 'Fixture',
                  'nickname': 'Fixture reader',
                  'likes': 7,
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
                  'content': 'Existing comment',
                  'photo': '?v=0?v=',
                  'spoiler': 0,
                  'replys': <Object>[],
                },
              ],
            }),
          });
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('comment-like-preview'),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ComicCommentsList(mode: 'manhua', aid: null),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Say something'), findsNothing);
    await commentLikeCheckpoint?.call('comment-like-count', tester);
    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pumpAndSettle();
    expect(find.text('Say something'), findsOneWidget);
    expect(find.textContaining('7', findRichText: true), findsOneWidget);
    await commentLikeCheckpoint?.call('comment-like-opens-replies', tester);
    expect(requests, ['forum']);
    expect(tester.takeException(), isNull);
  });
}
