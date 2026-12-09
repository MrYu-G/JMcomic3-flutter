import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/android_update_installer.dart';
import 'package:jmcomic3/basic/background_update.dart';
import 'package:jmcomic3/basic/download_notifications.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/basic/trusted_updates.dart';
import 'package:jmcomic3/configs/theme.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/legacy_material_boundary.dart';
import 'package:jmcomic3/screens/components/update_dialog.dart';
import 'package:material_ui/material_ui.dart';

import 'trusted_updates_test.dart' show releaseFixture;

const _methodsChannel = MethodChannel('methods');
const _notificationsChannel = MethodChannel('jmcomic3/download_notifications');
const _updateChannel = MethodChannel('jmcomic3/background_update');
const _previewKey = ValueKey('background-update-preview');
final _saveScreenshots = Platform.environment['LAYOUT_SCREENSHOTS'] == '1';

TrustedRelease _androidRelease() {
  final json = releaseFixture();
  final asset = (json['assets'] as List).single as Map<String, dynamic>;
  final oldName = asset['name'] as String;
  final name = oldName
      .replaceFirst('windows-x64', 'arm64-v8a')
      .replaceFirst('.zip', '.apk');
  asset['name'] = name;
  asset['browser_download_url'] = (asset['browser_download_url'] as String)
      .replaceFirst(Uri.encodeComponent(oldName), Uri.encodeComponent(name));
  return TrustedRelease.parse(json);
}

Map<String, Object?> _payload(
  TrustedRelease release, {
  required String status,
  required int received,
  String locale = 'en',
  String? path,
}) {
  final asset = release.assets.single;
  return {
    'version': release.tag,
    'name': asset.name,
    'url': asset.url.toString(),
    'size': asset.size,
    'sha256': asset.sha256Hex,
    'locale': locale,
    'status': status,
    'received': received,
    if (path != null) 'path': path,
  };
}

class _MockInstaller extends AndroidUpdateInstaller {
  @override
  bool get supported => true;
  bool allowed = true;
  int installCalls = 0;
  File? installedFile;
  String? installedHash;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> install(File file, String sha256Hex) async {
    installCalls++;
    installedFile = file;
    installedHash = sha256Hex;
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (!_saveScreenshots) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_previewKey),
  );
  await tester.runAsync(() async {
    final bitmap = await boundary.toImage(pixelRatio: 1);
    try {
      final bytes = await bitmap.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/checks/background-downloads/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      bitmap.dispose();
    }
  });
}

Widget _host(
  Widget child, {
  bool dark = false,
  double scale = 1,
  String locale = 'en',
}) {
  final theme = dark ? darkTheme : lightTheme;
  final fontFamily = locale == 'zh' ? 'Microsoft YaHei' : 'Arial';
  return MaterialApp(
    theme: _saveScreenshots
        ? theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: fontFamily),
            primaryTextTheme: theme.primaryTextTheme.apply(
              fontFamily: fontFamily,
            ),
          )
        : theme,
    locale: Locale(locale),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: RepaintBoundary(
        key: _previewKey,
        child: legacyMaterialBoundary(context, child),
      ),
    ),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUpAll(() async {
    if (_saveScreenshots) {
      for (final font in {
        'Arial': 'C:/Windows/Fonts/arial.ttf',
        'Roboto': 'C:/Windows/Fonts/segoeui.ttf',
        'Microsoft YaHei': 'C:/Windows/Fonts/Deng.ttf',
      }.entries) {
        if (await File(font.value).exists()) {
          final bytes = ByteData.sublistView(
            await File(font.value).readAsBytes(),
          );
          await (FontLoader(font.key)..addFont(Future.value(bytes))).load();
        }
      }
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
  });

  tearDown(() {
    DownloadNotifications.debugIsAndroidOverride = null;
    debugBackgroundUpdateAndroidOverride = null;
    setBackgroundUpdateOpenListener(null);
    messenger.setMockMethodCallHandler(_methodsChannel, null);
    messenger.setMockMethodCallHandler(_notificationsChannel, null);
    messenger.setMockMethodCallHandler(_updateChannel, null);
  });

  test(
    'notification permission refusal or error does not block comic downloads',
    () async {
      DownloadNotifications.debugIsAndroidOverride = true;
      final permissionLocales = <String?>[];
      final invokedMethods = <String>[];
      var throwOnPermission = false;
      messenger.setMockMethodCallHandler(_notificationsChannel, (call) async {
        expect(call.method, 'requestPermission');
        permissionLocales.add((call.arguments as Map)['locale'] as String?);
        if (throwOnPermission) {
          throw PlatformException(code: 'notification_permission');
        }
        return false;
      });
      messenger.setMockMethodCallHandler(_methodsChannel, (call) async {
        final req = jsonDecode(call.arguments as String) as Map;
        invokedMethods.add(req['method'] as String);
        return jsonEncode({'error_message': '', 'response_data': ''});
      });

      await methods.createDownload(
        DownloadCreate(
          album: DownloadCreateAlbum(
            id: 101,
            name: 'Fixture',
            author: const ['Author'],
            tags: const [],
            works: const [],
            description: '',
          ),
          chapters: [DownloadCreateChapter(id: 101, name: 'Ch 1', sort: '1')],
        ),
        locale: 'zh',
      );
      await methods.resumeDownload(101, locale: 'en');
      throwOnPermission = true;
      await methods.renewAllDownloads(locale: 'zh');

      expect(permissionLocales, ['zh', 'en', 'zh']);
      expect(invokedMethods, [
        'create_download',
        'resume_download',
        'renew_all_downloads',
      ]);
    },
  );

  test('BackgroundUpdateSnapshot validates status, bounds and path', () {
    final release = _androidRelease();
    final ready = BackgroundUpdateSnapshot.parse(
      _payload(release, status: 'ready', received: 3, path: '/cache/a.apk'),
    );
    expect(ready.status, 'ready');
    expect(ready.path, '/cache/a.apk');

    expect(
      () => BackgroundUpdateSnapshot.parse(
        _payload(release, status: 'ready', received: 3),
      ),
      throwsFormatException,
    );
    expect(
      () => BackgroundUpdateSnapshot.parse(
        _payload(release, status: 'downloading', received: 99),
      ),
      throwsFormatException,
    );
    expect(
      () => BackgroundUpdateSnapshot.parse(
        _payload(release, status: 'unknown', received: 0),
      ),
      throwsFormatException,
    );
  });

  testWidgets(
    'Android background update supports permission refusal, detach, reopen, ready install and failure retry',
    (tester) async {
      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      DownloadNotifications.debugIsAndroidOverride = true;
      debugBackgroundUpdateAndroidOverride = true;
      final release = _androidRelease();
      final asset = release.assets.single;
      final file = await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('jmcomic3-bg-test-');
        return File('${dir.path}/${asset.name}')..writeAsBytesSync([1, 2, 3]);
      });
      addTearDown(() {
        if (file!.parent.existsSync()) {
          file.parent.deleteSync(recursive: true);
        }
      });

      var permissionCalls = 0;
      var startCalls = 0;
      var cancelCalls = 0;
      final retryFlags = <bool>[];
      var nativeStatus = 'downloading';
      var nativeReceived = 1;

      messenger.setMockMethodCallHandler(_notificationsChannel, (call) async {
        permissionCalls++;
        return false; // Permission refused must not block update download.
      });
      messenger.setMockMethodCallHandler(_updateChannel, (call) async {
        switch (call.method) {
          case 'start':
            startCalls++;
            final args = call.arguments as Map;
            final retry = args['retry'] == true;
            retryFlags.add(retry);
            if (retry && nativeStatus == 'failed') {
              nativeStatus = 'downloading';
              nativeReceived = 2;
            }
            return _payload(
              release,
              status: nativeStatus,
              received: nativeReceived,
              path: nativeStatus == 'ready' ? file!.path : null,
            );
          case 'status':
            return _payload(
              release,
              status: nativeStatus,
              received: nativeReceived,
              path: nativeStatus == 'ready' ? file!.path : null,
            );
          case 'cancel':
            cancelCalls++;
            nativeStatus = 'cancelled';
            return null;
        }
        return null;
      });

      final installer = _MockInstaller();

      // 1. Open dialog -> downloading with "Download in background" button -> detach.
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => UpdateDownloadDialog(
                    version: release.tag,
                    asset: asset,
                    installer: installer,
                    downloaderFactory: ({required retry}) =>
                        AndroidBackgroundUpdateDownloader(
                          version: release.tag,
                          locale: 'en',
                          retry: retry,
                        ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(permissionCalls, 1);
      expect(startCalls, 1);
      expect(cancelCalls, 0);
      expect(find.text('Download in background'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      await _capture(tester, 'bg-update-downloading-en');

      // Tap "Download in background": dialog closes WITHOUT cancelling native transfer.
      await tester.tap(find.text('Download in background'));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateDownloadDialog), findsNothing);
      expect(cancelCalls, 0);
      expect(file!.existsSync(), isTrue);

      // 2. Native advances to verifying, then ready; reopen dialog.
      nativeStatus = 'verifying';
      nativeReceived = asset.size;
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Verifying SHA-256…'), findsOneWidget);
      expect(find.text('Download in background'), findsOneWidget);
      await _capture(tester, 'bg-update-verifying-en');

      nativeStatus = 'ready';
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump();
      expect(find.text('Install update'), findsOneWidget);
      expect(find.text('Save package'), findsOneWidget);
      expect(find.text('Download in background'), findsNothing);
      await _capture(tester, 'bg-update-ready-en');

      await tester.tap(find.text('Install update'));
      await tester.pumpAndSettle();
      expect(installer.installCalls, 1);
      expect(installer.installedFile?.path, file.path);
      expect(installer.installedHash, asset.sha256Hex);

      // Closing a ready background dialog keeps the verified native file intact.
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(file.existsSync(), isTrue);

      // 3. Failed/corrupt download allows retry and explicit native cancel.
      nativeStatus = 'failed';
      nativeReceived = 1;
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.text('Download or integrity verification failed. Please retry.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      await _capture(tester, 'bg-update-failed-en');

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(retryFlags.last, isTrue);
      expect(find.text('Download in background'), findsOneWidget);

      // Explicit Cancel invokes native cancel and closes the dialog.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(cancelCalls, 1);
      expect(find.byType(UpdateDownloadDialog), findsNothing);
    },
  );

  testWidgets(
    'failed background cancel reports error and keeps download dialog open',
    (tester) async {
      tester.view.physicalSize = const Size(320, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      DownloadNotifications.debugIsAndroidOverride = true;
      debugBackgroundUpdateAndroidOverride = true;
      final release = _androidRelease();
      final asset = release.assets.single;

      messenger.setMockMethodCallHandler(_notificationsChannel, (_) async {
        return true;
      });
      messenger.setMockMethodCallHandler(_updateChannel, (call) async {
        if (call.method == 'start' || call.method == 'status') {
          return _payload(release, status: 'downloading', received: 1);
        }
        if (call.method == 'cancel') {
          throw PlatformException(code: 'background_update');
        }
        return null;
      });

      await tester.pumpWidget(
        _host(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => UpdateDownloadDialog(
                    version: release.tag,
                    asset: asset,
                    downloaderFactory: ({required retry}) =>
                        AndroidBackgroundUpdateDownloader(
                          version: release.tag,
                          locale: 'zh',
                          retry: retry,
                        ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
          dark: true,
          scale: 1.4,
          locale: 'zh',
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await _capture(tester, 'bg-update-downloading-dark-zh');

      await tester.tap(find.text('取消'));
      await tester.pump();
      expect(find.byType(UpdateDownloadDialog), findsOneWidget);
      expect(find.text('取消失败，请重试'), findsOneWidget);
      // Clean up timer before test disposal.
      await tester.tap(find.text('后台下载'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'foreground openRequested notification tap opens update dialog once without duplicates',
    (tester) async {
      debugBackgroundUpdateAndroidOverride = true;
      DownloadNotifications.debugIsAndroidOverride = true;
      final release = _androidRelease();
      var openRequestPending = true;
      var takeCalls = 0;

      messenger.setMockMethodCallHandler(_notificationsChannel, (_) async {
        return true;
      });
      messenger.setMockMethodCallHandler(_updateChannel, (call) async {
        switch (call.method) {
          case 'takeOpenRequest':
            takeCalls++;
            if (!openRequestPending) return null;
            openRequestPending = false;
            return _payload(release, status: 'downloading', received: 1);
          case 'start':
          case 'status':
            return _payload(release, status: 'downloading', received: 1);
        }
        return null;
      });

      late BuildContext hostContext;
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      setBackgroundUpdateOpenListener(
        () => unawaited(openBackgroundUpdateIfRequested(hostContext)),
      );

      // Simulate native calling channel.invokeMethod("openRequested", null) while foregrounded.
      final encoded = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('openRequested'),
      );
      await messenger.handlePlatformMessage(
        'jmcomic3/background_update',
        encoded,
        (_) {},
      );
      await tester.pump();
      await tester.pump();

      expect(takeCalls, 1);
      expect(find.byType(UpdateDownloadDialog), findsOneWidget);

      // Second tap while already open does not open a duplicate dialog.
      openRequestPending = true;
      await messenger.handlePlatformMessage(
        'jmcomic3/background_update',
        encoded,
        (_) {},
      );
      await tester.pump();
      expect(find.byType(UpdateDownloadDialog), findsOneWidget);

      // Close cleanly so dialog timers are disposed.
      await tester.tap(find.text('Download in background'));
      await tester.pumpAndSettle();
    },
  );
}
