import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_comments_list.dart';
import 'package:material_ui/material_ui.dart';

Future<void> Function(String name, WidgetTester tester)? paginationCheckpoint;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('methods');
  late List<int> pages;
  setUp(() {
    pages = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          expectSync(request['method'], 'forum');
          final params = jsonDecode(request['params'] as String) as Map;
          final page = params['page'] as int;
          pages.add(page);
          return jsonEncode({
            'error_message': '',
            'response_data': jsonEncode({
              'total': 100,
              'list': [
                {
                  'AID': 101,
                  'CID': 201,
                  'UID': 42,
                  'username': 'Fixture',
                  'nickname': '测试读者',
                  'likes': 7,
                  'gender': '',
                  'update_at': '',
                  'addtime': '2026-12-08',
                  'parent_CID': 0,
                  'expinfo': {
                    'level_name': 'Reader',
                    'level': 1,
                    'nextLevelExp': 100,
                    'exp': '0',
                    'expPercent': 0.0,
                    'uid': 42,
                    'badges': [],
                  },
                  'name': 'Fixture comic',
                  'content': '测试评论 $page',
                  'photo': '?v=0?v=',
                  'spoiler': 0,
                  'replys': [],
                },
              ],
            }),
          });
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  for (final scenario in [
    (width: 320.0, scale: 2.0, dark: false, locale: 'zh'),
    (width: 390.0, scale: 1.0, dark: false, locale: 'zh'),
    (width: 1100.0, scale: 1.0, dark: true, locale: 'en'),
  ]) {
    final name =
        '${scenario.width.toInt()}-${scenario.scale}-${scenario.locale}';
    testWidgets('comment pagination stays reachable and navigates at $name', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(scenario.width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('comment-pagination-preview'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: scenario.dark ? app_theme.darkTheme : app_theme.lightTheme,
            locale: Locale(scenario.locale),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scenario.scale)),
              child: child!,
            ),
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: ComicCommentsList(mode: 'manhua', aid: null),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final previous = find.widgetWithText(
        TextButton,
        scenario.locale == 'zh' ? '上一页' : 'Prev',
      );
      final next = find.widgetWithText(
        TextButton,
        scenario.locale == 'zh' ? '下一页' : 'Next',
      );
      expect(tester.widget<TextButton>(previous).onPressed, isNull);
      for (final control in [previous, find.text('1 / 100'), next]) {
        final rect = tester.getRect(control);
        expect(rect.left, greaterThanOrEqualTo(12));
        expect(rect.right, lessThanOrEqualTo(scenario.width - 12));
      }
      expect(next.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await paginationCheckpoint?.call('pagination-$name', tester);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('2 / 100'), findsOneWidget);
      expect(find.text('测试评论 2'), findsOneWidget);
      expect(previous.hitTestable(), findsOneWidget);
      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(find.text('1 / 100'), findsOneWidget);
      expect(pages, [1, 2, 1]);
      expect(tester.takeException(), isNull);
    });
  }
}
