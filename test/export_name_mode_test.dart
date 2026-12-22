import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/display_jmcode.dart';
import 'package:jmcomic3/configs/download_and_export_to.dart';
import 'package:jmcomic3/configs/export_name_mode.dart';
import 'package:jmcomic3/configs/export_path.dart';
import 'package:jmcomic3/configs/export_rename.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/downloads_exporting_screen.dart';
import 'package:jmcomic3/screens/incomplete_download_export_screen.dart';
import 'package:jmcomic3/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('methods');

/// Optional capture hook filled only by `integration_test/export_name_mode_test.dart`.
Future<void> Function(String name, WidgetTester tester)?
exportNameModeCheckpoint;

String _response(Object? data, {String error = ''}) => jsonEncode({
  'error_message': error,
  'response_data': data is String ? data : jsonEncode(data),
});

class _ExportFixture {
  final properties = <String, String>{};
  final exports = <Map<String, dynamic>>[];
  bool failSave = false;

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    final method = request['method'] as String;
    switch (method) {
      case 'load_property':
        final key = request['params'] as String;
        return _response(
          properties[key] ??
              (key == 'export_path' ? 'D:/synthetic-exports' : ''),
        );
      case 'save_property':
        if (failSave) {
          return _response('', error: 'fixture save failed');
        }
        final params = jsonDecode(request['params'] as String) as Map;
        properties[params['k'] as String] = params['v'] as String;
        return _response('');
      case 'get_download_and_export_to':
        return _response('');
      case 'mkdirs':
      case 'androidMkdirs':
        return _response('');
      case 'download_by_id':
        final id = int.parse(request['params'] as String);
        return _response({
          'album': {
            'id': id,
            'name': '测试漫画标题',
            'author': <String>[],
            'tags': <String>[],
            'works': <String>[],
            'description': '',
          },
          'chapters': <Map<String, Object?>>[],
        });
      case 'export_jm_jmi_single':
        exports.add(
          Map<String, dynamic>.from(
            jsonDecode(request['params'] as String) as Map,
          ),
        );
        return _response('');
      default:
        return _response('');
    }
  }
}

Widget _host(
  Widget child, {
  Locale locale = const Locale('zh'),
  ThemeData? theme,
  double textScale = 1.0,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: locale,
  theme: theme ?? app_theme.lightTheme,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  builder: (context, inner) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: RepaintBoundary(
      key: const ValueKey('export-name-mode-preview'),
      child: inner!,
    ),
  ),
  home: child,
);

Future<_ExportFixture> _installFixture(
  WidgetTester tester, {
  Size size = const Size(390, 844),
}) async {
  final fixture = _ExportFixture();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, fixture.handle);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    exportNameModeNotifier.value = ExportNameMode.codeAndTitle;
    messenger.setMockMethodCallHandler(_channel, null);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await initExportPath();
  await initExportRename();
  await initExportNameMode();
  await initDisplayJmcode();
  await initDownloadAndExportTo();
  return fixture;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ExportNameMode.parse normalizes canonical/wrapped values and defaults to codeAndTitle', () {
    expect(ExportNameMode.parse(''), ExportNameMode.codeAndTitle);
    expect(ExportNameMode.parse('code_and_title'), ExportNameMode.codeAndTitle);
    expect(ExportNameMode.parse('unexpected'), ExportNameMode.codeAndTitle);
    expect(ExportNameMode.parse('code_only'), ExportNameMode.codeOnly);
    expect(ExportNameMode.parse('"CODE_ONLY"'), ExportNameMode.codeOnly);
    expect(ExportNameMode.parse('title_only'), ExportNameMode.titleOnly);
    expect(ExportNameMode.parse('" Title_Only "'), ExportNameMode.titleOnly);
  });

  test('ExportNameMode.defaultRenameInput matches each mode', () {
    expect(
      ExportNameMode.codeAndTitle.defaultRenameInput(422866, ' 测试漫画 '),
      '422866_测试漫画',
    );
    expect(
      ExportNameMode.codeAndTitle.defaultRenameInput(422866, '   '),
      'album_422866',
    );
    expect(
      ExportNameMode.codeOnly.defaultRenameInput(422866, '测试漫画'),
      '422866',
    );
    expect(ExportNameMode.codeOnly.defaultRenameInput(422866, ''), '422866');
    expect(
      ExportNameMode.titleOnly.defaultRenameInput(422866, ' 测试漫画 '),
      '测试漫画',
    );
    expect(
      ExportNameMode.titleOnly.defaultRenameInput(422866, '  '),
      'album_422866',
    );
  });

  testWidgets(
    'exportNameModeSetting persists selection, preserves value on save failure, and reloads',
    (tester) async {
      final fixture = await _installFixture(tester);
      expect(currentExportNameMode, ExportNameMode.codeAndTitle);

      await tester.pumpWidget(_host(Scaffold(body: exportNameModeSetting())));
      expect(find.text('导出命名'), findsOneWidget);
      expect(find.text('代码 + 标题（例如 123456_漫画标题）'), findsOneWidget);

      // Save failure preserves the previous value and surfaces an error toast.
      fixture.failSave = true;
      await tester.tap(find.byKey(const ValueKey('export-name-mode-setting')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('仅代码（例如 123456）'));
      await tester.pumpAndSettle();
      expect(currentExportNameMode, ExportNameMode.codeAndTitle);
      expect(find.text('保存失败，请重试'), findsOneWidget);

      // Successful save persists `code_only` and updates the subtitle.
      fixture.failSave = false;
      await tester.tap(find.byKey(const ValueKey('export-name-mode-setting')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('仅代码（例如 123456）'));
      await tester.pumpAndSettle();
      expect(currentExportNameMode, ExportNameMode.codeOnly);
      expect(fixture.properties['export_name_mode'], 'code_only');
      expect(find.text('仅代码（例如 123456）'), findsOneWidget);

      // Re-init restores persisted mode.
      exportNameModeNotifier.value = ExportNameMode.codeAndTitle;
      await initExportNameMode();
      expect(currentExportNameMode, ExportNameMode.codeOnly);
    },
  );

  testWidgets(
    'DownloadsExportingScreen switches export naming and pre-fills rename dialog with comic code',
    (tester) async {
      final fixture = await _installFixture(tester);
      fixture.properties['exportRename'] = 'true';
      await initExportRename();

      await tester.pumpWidget(
        _host(const DownloadsExportingScreen(idList: [422866])),
      );
      await tester.pumpAndSettle();
      expect(find.text('导出命名'), findsOneWidget);
      expect(find.text('代码 + 标题（例如 123456_漫画标题）'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('export-name-mode-setting')));
      await tester.pumpAndSettle();
      await exportNameModeCheckpoint?.call(
        'downloads-export-dialog-mobile-light',
        tester,
      );
      await tester.tap(find.text('仅代码（例如 123456）'));
      await tester.pumpAndSettle();
      expect(fixture.properties['export_name_mode'], 'code_only');
      expect(find.text('仅代码（例如 123456）'), findsOneWidget);
      await exportNameModeCheckpoint?.call(
        'downloads-export-mobile-light',
        tester,
      );

      // With manual rename enabled and `codeOnly` selected, the dialog defaults to `422866`.
      await tester.tap(find.text('分别导出 JMI'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('确认'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final input = tester.widget<TextField>(find.byType(TextField));
      expect(input.controller!.text, '422866');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(fixture.exports, hasLength(1));
      expect(fixture.exports.single['id'], 422866);
      expect(fixture.exports.single['rename'], '422866');
      expect(find.text('导出成功'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'IncompleteDownloadExportScreen exposes localized Export naming and syncs selection',
    (tester) async {
      final fixture = await _installFixture(tester);
      exportNameModeNotifier.value = ExportNameMode.codeOnly;

      await tester.pumpWidget(
        _host(
          const IncompleteDownloadExportScreen(idList: [422866]),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Export naming'), findsOneWidget);
      expect(find.text('Code only (e.g. 123456)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('export-name-mode-setting')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Title only (e.g. Title)'));
      await tester.pumpAndSettle();
      expect(currentExportNameMode, ExportNameMode.titleOnly);
      expect(fixture.properties['export_name_mode'], 'title_only');
      expect(find.text('Title only (e.g. Title)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsScreen and DownloadsExportingScreen render cleanly in narrow large-text and desktop dark layouts',
    (tester) async {
      await _installFixture(tester);
      exportNameModeNotifier.value = ExportNameMode.codeOnly;

      // Narrow 320px + 2x textScale stress test on DownloadsExportingScreen.
      tester.view.physicalSize = const Size(320, 780);
      await tester.pumpWidget(
        _host(const DownloadsExportingScreen(idList: [422866]), textScale: 2.0),
      );
      await tester.pumpAndSettle();
      expect(find.text('导出命名'), findsOneWidget);
      expect(find.text('仅代码（例如 123456）'), findsOneWidget);
      await exportNameModeCheckpoint?.call(
        'downloads-export-narrow-large-text',
        tester,
      );
      expect(tester.takeException(), isNull);

      // Desktop dark mode preview for DownloadsExportingScreen.
      tester.view.physicalSize = const Size(1000, 760);
      await tester.pumpWidget(
        _host(
          const DownloadsExportingScreen(idList: [422866]),
          theme: app_theme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();
      await exportNameModeCheckpoint?.call(
        'downloads-export-desktop-dark',
        tester,
      );
      expect(tester.takeException(), isNull);

      // Desktop dark mode preview for SettingsScreen -> Downloads & Export section.
      await tester.pumpWidget(
        _host(const SettingsScreen(), theme: app_theme.darkTheme),
      );
      await tester.pumpAndSettle();
      final downloadsSection = find.text('下载与导出');
      await tester.ensureVisible(downloadsSection);
      await tester.pumpAndSettle();
      await tester.tap(downloadsSection);
      await tester.pumpAndSettle();
      expect(find.text('导出命名'), findsOneWidget);
      expect(find.text('仅代码（例如 123456）'), findsOneWidget);
      await exportNameModeCheckpoint?.call(
        'settings-downloads-desktop-dark',
        tester,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
