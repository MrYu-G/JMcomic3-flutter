import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/basic/trusted_updates.dart';
import 'package:jmcomic3/configs/pager_column_number.dart';
import 'package:jmcomic3/configs/pager_controller_mode.dart';
import 'package:jmcomic3/configs/pager_cover_rate.dart';
import 'package:jmcomic3/configs/pager_view_mode.dart';
import 'package:jmcomic3/configs/theme.dart';
import 'package:jmcomic3/configs/versions.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/about_screen.dart';
import 'package:jmcomic3/screens/components/comic_pager.dart';
import 'package:jmcomic3/screens/components/jm_logo.dart';
import 'package:jmcomic3/screens/components/startup_splash.dart';
import 'package:jmcomic3/screens/init_screen.dart';
import 'package:jmcomic3/screens/network_setting_screen.dart';

import 'trusted_updates_test.dart' show releaseFixture;

const _channel = MethodChannel('methods');
const _preview = ValueKey('app-presentation-preview');
final _saveScreenshots =
    Platform.environment['PRESENTATION_SCREENSHOTS'] == '1';
Future<void> Function(String name, WidgetTester tester)? presentationCheckpoint;

Future<void> _captureIfEnabled(String name, WidgetTester tester) async {
  await presentationCheckpoint?.call(name, tester);
  if (!_saveScreenshots) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_preview),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/checks/ui-overhaul/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(
        bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  });
}

Future<void> _loadPreviewFonts(WidgetTester tester) async {
  if (!_saveScreenshots) return;
  await tester.runAsync(() async {
    for (final path in [
      'C:/Windows/Fonts/msyh.ttc',
      'C:/Windows/Fonts/segoeui.ttf',
    ]) {
      final file = File(path);
      if (!await file.exists()) continue;
      final bytes = ByteData.sublistView(await file.readAsBytes());
      for (final family in ['PresentationPreview', 'Roboto']) {
        await (FontLoader(family)..addFont(Future.value(bytes))).load();
      }
      break;
    }
  });
}

class _Fixture {
  final requests = <String>[];
  Completer<void>? initialization;
  bool failInitialization = false;
  final pendingCover = Completer<String>();
  final properties = <String, String>{
    'checkVersionPeriod': '-1',
    'pager_controller_mode': PagerControllerMode.stream.toString(),
    'pager_view_mode': PagerViewMode.titleAndCover.toString(),
    'pager_cover_rate': PagerCoverRate.rate3x4.toString(),
    'pager_column_number': '3',
  };

  Future<dynamic> handle(MethodCall call) async {
    if (call.method != 'invoke') return null;
    final request = jsonDecode(call.arguments as String) as Map;
    final method = request['method'] as String;
    final params = request['params'];
    requests.add(method);
    final Object response;
    switch (method) {
      case 'init_dart':
        await initialization?.future;
        if (failInitialization) {
          return jsonEncode({
            'error_message': 'Synthetic initialization failure',
            'response_data': '',
          });
        }
        response = '';
        break;
      case 'load_property':
        response = properties[params] ?? '';
        break;
      case 'save_property':
        final value = jsonDecode(params as String) as Map;
        properties[value['k'] as String] = value['v'] as String;
        response = '';
        break;
      case 'jm_3x4_cover':
      case 'jm_square_cover':
        response = await pendingCover.future;
        break;
      default:
        response = '';
    }
    return jsonEncode({
      'error_message': '',
      'response_data': response is String ? response : jsonEncode(response),
    });
  }
}

Widget _host(
  Widget child, {
  bool dark = false,
  bool reduceMotion = false,
  double scale = 1,
  String locale = 'en',
}) {
  final base = dark ? darkTheme : lightTheme;
  final effectiveTheme = _saveScreenshots
      ? base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'PresentationPreview'),
          primaryTextTheme: base.primaryTextTheme.apply(
            fontFamily: 'PresentationPreview',
          ),
        )
      : base;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: effectiveTheme,
    locale: Locale(locale),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: reduceMotion,
        textScaler: TextScaler.linear(scale),
      ),
      child: RepaintBoundary(key: _preview, child: child!),
    ),
    home: child,
  );
}

_Fixture _prepare(WidgetTester tester, Size size) {
  final fixture = _Fixture();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, fixture.handle);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    messenger.setMockMethodCallHandler(_channel, null);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  return fixture;
}

void main() {
  for (final compact in [true, false]) {
    testWidgets(
      'startup honors reduced motion and large text in ${compact ? "compact" : "expanded"} layout',
      (tester) async {
        _prepare(
          tester,
          compact ? const Size(320, 640) : const Size(1200, 800),
        );
        final status = ValueNotifier('Preparing your reading space');
        addTearDown(status.dispose);
        await tester.pumpWidget(
          _host(
            Scaffold(
              body: ValueListenableBuilder<String>(
                valueListenable: status,
                builder: (_, value, _) => StartupSplash(status: value),
              ),
            ),
            dark: !compact,
            reduceMotion: true,
            scale: compact ? 2 : 1,
            locale: compact ? 'zh' : 'en',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(JmLogo), findsOneWidget);
        expect(tester.binding.transientCallbackCount, 0);
        status.value = compact ? '正在载入你的偏好' : 'Loading your preferences';
        await tester.pump();
        expect(find.text(status.value), findsOneWidget);
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.takeException(), isNull);
        await presentationCheckpoint?.call(
          compact
              ? 'startup-compact-zh-large-text'
              : 'startup-expanded-en-dark',
          tester,
        );
      },
    );
  }

  testWidgets('startup animation stops cleanly when startup is removed', (
    tester,
  ) async {
    _prepare(tester, const Size(390, 780));
    await _loadPreviewFonts(tester);
    await tester.pumpWidget(
      _host(
        const Scaffold(body: StartupSplash(stage: 1, status: '正在载入你的偏好')),
        locale: 'zh',
      ),
    );
    await tester.pump(const Duration(milliseconds: 650));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await _captureIfEnabled('startup-animated-mobile-light', tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('startup animation adapts cleanly to expanded dark desktop', (
    tester,
  ) async {
    _prepare(tester, const Size(1280, 800));
    await _loadPreviewFonts(tester);
    await tester.pumpWidget(
      _host(
        const Scaffold(body: StartupSplash(stage: 2, status: '正在恢复阅读进度')),
        dark: true,
        locale: 'zh',
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(JmLogo), findsOneWidget);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await _captureIfEnabled('startup-animated-desktop-dark', tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'initialization result after disposal cannot navigate or load preferences',
    (tester) async {
      final fixture = _prepare(tester, const Size(390, 780));
      fixture.initialization = Completer<void>();
      await tester.pumpWidget(_host(const InitScreen()));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byType(StartupSplash), findsOneWidget);
      expect(fixture.requests, ['init_dart']);
      await tester.pumpWidget(const SizedBox.shrink());
      fixture.initialization!.complete();
      await tester.pumpAndSettle();
      expect(fixture.requests, ['init_dart']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('early initialization failure leaves network recovery usable', (
    tester,
  ) async {
    final fixture = _prepare(tester, const Size(390, 780));
    fixture.failInitialization = true;
    await tester.pumpWidget(_host(const InitScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(NetworkSettingScreen), findsOneWidget);
    expect(find.byType(StartupSplash), findsNothing);
    expect(find.text('Proxy server'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(fixture.requests, ['init_dart']);
    expect(tester.takeException(), isNull);
    await presentationCheckpoint?.call(
      'startup-network-recovery-compact',
      tester,
    );
    await tester.tap(find.text('Proxy server'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(NetworkSettingScreen), findsOneWidget);
    expect(fixture.requests, ['init_dart']);
    expect(tester.takeException(), isNull);
  });

  for (final compact in [true, false]) {
    testWidgets(
      'JM identity and release details fit ${compact ? "compact" : "expanded"} About',
      (tester) async {
        final fixture = _prepare(
          tester,
          compact ? const Size(390, 780) : const Size(1200, 800),
        );
        final release = releaseFixture(tag: 'v99.1.0+990')
          ..['body'] =
              '## 更新内容\n\n改善封面加载与阅读体验。\n\n## What’s new\n\nRefined covers and reading experience.';
        fixture.properties['verifiedGithubReleaseCacheV1'] = jsonEncode({
          'repository': updateRepository,
          'release': release,
        });
        await tester.runAsync(initVersion);
        await tester.pumpWidget(
          _host(
            const AboutScreen(),
            dark: !compact,
            scale: compact ? 1.4 : 1,
            locale: compact ? 'zh' : 'en',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(JmLogo), findsOneWidget);
        expect(find.text('JMComic3'), findsOneWidget);
        expect(find.byIcon(Icons.menu_book_outlined), findsNothing);
        expect(tester.takeException(), isNull);
        await presentationCheckpoint?.call(
          compact ? 'about-compact-zh' : 'about-expanded-en-dark',
          tester,
        );
      },
    );
  }

  for (final compact in [true, false]) {
    testWidgets(
      'lighter stream counters preserve page jump at ${compact ? "compact" : "expanded"} size',
      (tester) async {
        _prepare(
          tester,
          compact ? const Size(390, 780) : const Size(1200, 800),
        );
        await initPagerControllerMode();
        await initPagerViewMode();
        await initPagerColumnCount();
        await initPagerCoverRate();
        final requests = <int>[];
        await tester.pumpWidget(
          _host(
            Scaffold(
              appBar: AppBar(title: Text(compact ? '高跟鞋' : 'Browse comics')),
              body: ComicPager(
                onPage: (page) async {
                  requests.add(page);
                  return InnerComicPage(
                    total: 160,
                    pageSize: 20,
                    list: [
                      for (var index = 0; index < 20; index++)
                        ComicSimple.fromJson({
                          'id': page * 100 + index,
                          'name': 'A new chapter $index',
                        }),
                    ],
                  );
                },
              ),
            ),
            dark: !compact,
            scale: compact ? 1.4 : 1,
            locale: compact ? 'zh' : 'en',
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        final pages = find.text(compact ? '已加载 1 / 8 页' : 'Loaded 1 / 8 pages');
        expect(pages, findsOneWidget);
        expect(tester.widget<Text>(pages).style?.fontWeight, FontWeight.w300);
        expect(tester.takeException(), isNull);
        await tester.tap(pages);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.enterText(find.byType(TextField), '7');
        await tester.tap(find.text(compact ? '确认' : 'Confirm'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(requests, [1, 7]);
        expect(
          find.text(compact ? '已加载 7 / 8 页' : 'Loaded 7 / 8 pages'),
          findsOneWidget,
        );
        expect(
          find.text(compact ? '已加载 20 / 160 项' : 'Loaded 20 / 160 items'),
          findsOneWidget,
        );
        await presentationCheckpoint?.call(
          compact ? 'counters-compact-zh' : 'counters-expanded-en-dark',
          tester,
        );
        await tester.drag(find.byType(GridView), const Offset(0, -20000));
        await tester.pumpAndSettle();
        expect(requests, [1, 7, 8]);
        expect(
          find.text(compact ? '已加载 8 / 8 页' : 'Loaded 8 / 8 pages'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
