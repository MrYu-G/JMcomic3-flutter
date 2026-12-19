import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/basic/page_image_provider.dart';
import 'package:jmcomic3/configs/display_jmcode.dart';
import 'package:jmcomic3/configs/search_title_words.dart';
import 'package:jmcomic3/configs/Authentication.dart';
import 'package:jmcomic3/configs/disable_recommend_content.dart';
import 'package:jmcomic3/configs/export_rename.dart';
import 'package:jmcomic3/configs/ignore_upgrade_pop.dart';
import 'package:jmcomic3/configs/pager_column_number.dart';
import 'package:jmcomic3/configs/pager_cover_rate.dart';
import 'package:jmcomic3/configs/pager_view_mode.dart';
import 'package:jmcomic3/configs/show_favorite_badge.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/comic_list.dart';
import 'package:jmcomic3/screens/components/favorite_cover.dart';
import 'package:jmcomic3/screens/components/images.dart';
import 'package:jmcomic3/screens/settings_screen.dart';

import 'synthetic_png.dart';

Future<void> Function(String name, WidgetTester tester)?
favoriteBadgeCheckpoint;
const _channel = MethodChannel('methods');

Map<String, dynamic> _comic(int id) => {
  'id': id,
  'name': '漫画 $id · A long comic title for the cover',
  'author': '示例作者 / Example author',
  'description': '',
  'image': '',
  'category': {'title': '漫画 / Comic'},
  'category_sub': <String, dynamic>{},
};

String _response(Object data) => jsonEncode({
  'error_message': '',
  'response_data': data is String ? data : jsonEncode(data),
});

class _Fixture {
  final properties = <String, String>{};
  final calls = <String>[];
  final actions = <Map<String, String>>[];
  bool failSave = false;
  bool failFavorites = false;
  Completer<String>? saveGate;
  String coverPath = '';

  Future<void> init(
    WidgetTester tester, {
    PagerViewMode mode = PagerViewMode.cover,
    PagerCoverRate ratio = PagerCoverRate.rate3x4,
    bool enabled = true,
  }) async {
    favoriteStatus.setEnabled(false);
    favoriteStatus.resetAccount();
    clearAllImageMemoryCaches();
    properties.addAll({
      'pager_view_mode': mode.toString(),
      'pager_cover_rate': ratio.toString(),
      'pager_column_number': '3',
      'show_favorite_badge': '$enabled',
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      final method = request['method'] as String;
      calls.add(method);
      switch (method) {
        case 'load_property':
          return _response(properties[request['params']] ?? '');
        case 'save_property':
          if (saveGate != null) {
            return saveGate!.future;
          }
          if (failSave) {
            return jsonEncode({
              'error_message': 'fixture save failed',
              'response_data': '',
            });
          }
          final params = jsonDecode(request['params'] as String) as Map;
          properties[params['k'] as String] = params['v'] as String;
          return _response('');
        case 'favorites':
          if (failFavorites) {
            return jsonEncode({
              'error_message': 'fixture favorites failed',
              'response_data': '',
            });
          }
          return _response({
            'total': 2,
            'count': 200,
            'list': [_comic(1), _comic(3)],
            'folder_list': [],
          });
        case 'set_favorite':
          return _response(actions.removeAt(0));
        case 'jm_3x4_cover':
        case 'jm_square_cover':
          return _response(coverPath);
        default:
          return _response('');
      }
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      favoriteStatus.setEnabled(false);
      favoriteStatus.resetAccount();
      clearAllImageMemoryCaches();
      messenger.setMockMethodCallHandler(_channel, null);
    });
    await initPagerViewMode();
    await initPagerCoverRate();
    await initPagerColumnCount();
    await initDisplayJmcode();
    await initSearchTitleWords();
    await initShowFavoriteBadge();
    favoriteStatus.resetAccount(signedIn: true);
    await favoriteStatus.refresh();
  }
}

Widget _host(Widget child, {bool wide = false, double textScale = 1}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: wide ? app_theme.darkTheme : app_theme.lightTheme,
      locale: Locale(wide ? 'en' : 'zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => RepaintBoundary(
        key: const ValueKey('favorite-badge-preview'),
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
      home: child,
    );

Finder _badge(int id) => find.byKey(ValueKey('favorite-badge-$id'));

void main() {
  for (final wide in [false, true]) {
    for (final mode in PagerViewMode.values) {
      for (final ratio in PagerCoverRate.values) {
        testWidgets(
          'favorite badges $mode $ratio ${wide ? 'wide-dark-en' : 'compact-light-zh'}',
          (tester) async {
            tester.view.physicalSize = Size(wide ? 1100 : 390, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final fixture = _Fixture();
            final file = File('build/checks/favorite-badge/cover.png').absolute;
            await tester.runAsync(() async {
              await file.parent.create(recursive: true);
              await writeSyntheticPng(file, width: 180, height: 240);
            });
            fixture.coverPath = file.path;
            await fixture.init(tester, mode: mode, ratio: ratio);
            await tester.pumpWidget(
              _host(
                Scaffold(
                  body: ComicList(
                    data: List.generate(
                      4,
                      (index) => ComicSimple.fromJson(_comic(index + 1)),
                    ),
                  ),
                ),
                wide: wide,
              ),
            );
            await tester.pumpAndSettle();
            expect(_badge(1), findsOneWidget);
            expect(_badge(3), findsOneWidget);
            expect(_badge(2), findsNothing);
            expect(_badge(4), findsNothing);
            final coverType =
                mode == PagerViewMode.info || ratio == PagerCoverRate.rate3x4
                ? JM3x4Cover
                : JMSquareCover;
            final cover = tester.getRect(find.byType(coverType).first);
            final badge = tester.getRect(_badge(1));
            final inset = cover.width < 90 ? 3.0 : 4.0;
            expect(badge.right, closeTo(cover.right - inset, .1));
            if (mode == PagerViewMode.titleInCover) {
              expect(badge.top, closeTo(cover.top + inset, .1));
            } else {
              expect(badge.bottom, closeTo(cover.bottom - inset, .1));
            }
            expect(
              fixture.calls.where((call) => call == 'favorites'),
              hasLength(1),
            );
            expect(fixture.calls, isNot(contains('album')));
            expect(tester.takeException(), isNull);
            // Real native-engine checkpoints reuse these asserted states.
            await favoriteBadgeCheckpoint?.call(
              'favorite-${mode.name}-${ratio.name}-${wide ? 'wide-dark-en' : 'compact-light-zh'}',
              tester,
            );
            favoriteStatus.setEnabled(false);
            await tester.pump();
            expect(_badge(1), findsNothing);
            expect(_badge(3), findsNothing);
            favoriteStatus.setEnabled(true);
            await tester.pump();
            expect(_badge(1), findsOneWidget);
            expect(
              fixture.calls.where((call) => call == 'favorites'),
              hasLength(1),
            );
          },
        );
      }
    }
  }

  testWidgets(
    'default on preference persists, save failure keeps original, and reinit restores off',
    (tester) async {
      final fixture = _Fixture();
      await fixture.init(tester);
      fixture.properties.remove('show_favorite_badge');
      await initShowFavoriteBadge();
      await tester.pumpWidget(
        _host(const Scaffold(body: ShowFavoriteBadgeSetting())),
      );
      expect(favoriteStatus.enabled, isTrue);
      fixture.failSave = true;
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(favoriteStatus.enabled, isTrue);
      expect(find.text('保存失败，请重试'), findsOneWidget);
      fixture.failSave = false;
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(favoriteStatus.enabled, isFalse);
      expect(fixture.properties['show_favorite_badge'], 'false');
      await initShowFavoriteBadge();
      expect(favoriteStatus.enabled, isFalse);
      expect(find.text('不显示收藏书签'), findsOneWidget);
      await favoriteBadgeCheckpoint?.call('favorite-setting-off', tester);
    },
  );

  testWidgets(
    'setting reports favorite load failure and supports manual retry',
    (tester) async {
      final fixture = _Fixture();
      await fixture.init(tester, enabled: false);
      fixture.failFavorites = true;
      favoriteStatus.setEnabled(true);
      await favoriteStatus.refresh();
      await tester.pumpWidget(
        _host(const Scaffold(body: ShowFavoriteBadgeSetting())),
      );
      expect(find.text('收藏状态加载失败，点击刷新重试'), findsOneWidget);
      expect(favoriteStatus.status(2), isNull);
      await favoriteBadgeCheckpoint?.call('favorite-setting-error', tester);
      fixture.failFavorites = false;
      await tester.tap(find.byKey(const ValueKey('refresh-favorite-badges')));
      await tester.pumpAndSettle();
      expect(favoriteStatus.status(1), isTrue);
      expect(favoriteStatus.status(2), isFalse);
      expect(find.text('在已收藏漫画的封面上显示书签'), findsOneWidget);
    },
  );

  testWidgets(
    'switch stays disabled during save and completion after leaving is safe',
    (tester) async {
      final fixture = _Fixture();
      await fixture.init(tester);
      fixture.saveGate = Completer<String>();
      await tester.pumpWidget(
        _host(const Scaffold(body: ShowFavoriteBadgeSetting())),
      );
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      fixture.saveGate!.complete(_response(''));
      await tester.pump();
      expect(favoriteStatus.enabled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'favorite mutation updates visible covers, failed action does not, and logout clears',
    (tester) async {
      final fixture = _Fixture();
      await fixture.init(tester);
      await tester.pumpWidget(
        _host(
          const Scaffold(body: JM3x4Cover(comicId: 1, width: 90, height: 120)),
        ),
      );
      await tester.pump();
      expect(_badge(1), findsOneWidget);
      fixture.actions.addAll([
        {'status': 'ok', 'msg': '', 'type': 'remove'},
        {'status': 'failed', 'msg': 'fixture failure', 'type': 'add'},
        {'status': 'ok', 'msg': '', 'type': 'add'},
      ]);
      await methods.setFavorite(1);
      await tester.pump();
      expect(_badge(1), findsNothing);
      await methods.setFavorite(1);
      await tester.pump();
      expect(_badge(1), findsNothing);
      await methods.setFavorite(1);
      await tester.pump();
      expect(_badge(1), findsOneWidget);
      await methods.logout();
      await tester.pump();
      expect(_badge(1), findsNothing);
      expect(favoriteStatus.status(1), isNull);
    },
  );

  testWidgets(
    'large text and tiny covers do not overflow and badge does not block taps',
    (tester) async {
      final fixture = _Fixture();
      await fixture.init(tester);
      var taps = 0;
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: Column(
              children: [
                GestureDetector(
                  onTap: () => taps++,
                  child: const JM3x4Cover(comicId: 1, width: 16, height: 20),
                ),
                const ShowFavoriteBadgeSetting(),
              ],
            ),
          ),
          textScale: 2,
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(JM3x4Cover));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'settings exposes the switch in appearance without requiring login',
    (tester) async {
      final fixture = _Fixture();
      await fixture.init(tester);
      favoriteStatus.resetAccount();
      // Appearance's other preferences use the same empty-property fixture.
      await initAuthentication();
      await initDisableRecommendContent();
      await initExportRename();
      await initIgnoreUpgradePop();
      await tester.pumpWidget(_host(const SettingsScreen()));
      await tester.tap(find.text('外观与显示'));
      await tester.pumpAndSettle();
      expect(find.text('显示已收藏标记'), findsOneWidget);
      expect(find.text('登录后在封面上显示收藏书签'), findsOneWidget);
    },
  );

  testWidgets(
    'FavoriteCover updates on comicId change and ignores unrelated updates',
    (tester) async {
      final fixture = _Fixture();
      await fixture.init(tester);
      var childBuilds = 0;
      Widget buildCover(int id) => _host(
        Scaffold(
          body: FavoriteCover(
            comicId: id,
            child: Builder(
              builder: (_) {
                childBuilds++;
                return const SizedBox(width: 90, height: 120);
              },
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildCover(1));
      expect(_badge(1), findsOneWidget);
      final buildsAfterMount = childBuilds;

      // Mutating an unrelated comic must not rebuild comic 1's cover.
      favoriteStatus.commitMutation(99, true, favoriteStatus.token);
      await tester.pump();
      expect(childBuilds, buildsAfterMount);
      expect(_badge(1), findsOneWidget);

      // Updating comicId on a reused FavoriteCover immediately reflects the new comic.
      await tester.pumpWidget(buildCover(2));
      expect(_badge(1), findsNothing);
      expect(_badge(2), findsNothing);
      await tester.pumpWidget(buildCover(99));
      expect(_badge(99), findsOneWidget);
    },
  );
}
