import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/export_path.dart';
import 'package:jmcomic3/configs/export_rename.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/downloads_exporting_screen.dart';

const _channel = MethodChannel('methods');

class _Fixture {
  final exports = <Map>[];
  Completer<void>? pathGate;
  bool failPath = false;

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    Object? response = '';
    var error = '';
    switch (request['method']) {
      case 'load_property':
        response = request['params'] == 'exportRename'
            ? 'false'
            : 'D:/synthetic-exports';
      case 'mkdirs':
        await pathGate?.future;
        if (failPath) error = 'Synthetic folder failure';
      case 'download_by_id':
        response = null;
      case 'export_jm_jmi_single':
        exports.add(jsonDecode(request['params'] as String) as Map);
      default:
        throw StateError('Unexpected method ${request['method']}');
    }
    return jsonEncode({
      'error_message': error,
      'response_data': response is String ? response : jsonEncode(response),
    });
  }
}

Future<_Fixture> _prepare(WidgetTester tester, List<int> ids) async {
  final fixture = _Fixture();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, fixture.handle);
  tester.view.physicalSize = const Size(800, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    messenger.setMockMethodCallHandler(_channel, null);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await initExportPath();
  await initExportRename();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: DownloadsExportingScreen(idList: ids),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

VoidCallback _export(WidgetTester tester) => tester
    .widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Export JMI separately'),
    )
    .onPressed!;

Future<void> _confirm(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text('Confirm'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'rapid callbacks open one confirmation and export a captured selection once',
    (tester) async {
      final ids = [42];
      final fixture = await _prepare(tester, ids);
      fixture.pathGate = Completer<void>();
      final delete = tester
          .widget<SwitchListTile>(find.byType(SwitchListTile))
          .onChanged!;
      final start = _export(tester);
      start();
      start();
      ids.add(43);
      delete(true);
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      await _confirm(tester);
      expect(fixture.exports, isEmpty);
      fixture.pathGate!.complete();
      await tester.pumpAndSettle();
      expect(fixture.exports, hasLength(1));
      expect(fixture.exports.single['id'], 42);
      expect(fixture.exports.single['delete_exported'], false);
      expect(find.text('Export succeeded'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cancel releases the export reservation for a later attempt', (
    tester,
  ) async {
    final fixture = await _prepare(tester, [42]);
    _export(tester)();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fixture.exports, isEmpty);
    _export(tester)();
    await _confirm(tester);
    await tester.pumpAndSettle();
    expect(fixture.exports, hasLength(1));
  });

  testWidgets('disposal while preparing the directory prevents an export', (
    tester,
  ) async {
    final fixture = await _prepare(tester, [42]);
    fixture.pathGate = Completer<void>();
    _export(tester)();
    await _confirm(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    fixture.pathGate!.complete();
    await tester.pumpAndSettle();
    expect(fixture.exports, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'directory failure ends the pending state and surfaces the error',
    (tester) async {
      final fixture = await _prepare(tester, [42]);
      fixture.failPath = true;
      _export(tester)();
      await _confirm(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Export failed'), findsOneWidget);
      expect(fixture.exports, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
