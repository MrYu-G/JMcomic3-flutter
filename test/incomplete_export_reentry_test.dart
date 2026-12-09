import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/export_path.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/incomplete_download_export_screen.dart';

const _channel = MethodChannel('methods');

class _Picker extends FilePickerPlatform {
  Completer<Uri?>? gate;
  int calls = 0;
  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    calls++;
    return await gate?.future;
  }
}

class _Fixture {
  final picker = _Picker();
  final exports = <Map>[];
  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    if (request['method'] == 'export_jm_jpegs') {
      exports.add(jsonDecode(request['params'] as String) as Map);
    } else if (request['method'] != 'load_property') {
      throw StateError('Unexpected method ${request['method']}');
    }
    return jsonEncode({
      'error_message': '',
      'response_data': 'D:/synthetic-exports',
    });
  }
}

Future<_Fixture> _prepare(WidgetTester tester, List<int> ids) async {
  final fixture = _Fixture();
  final original = FilePickerPlatform.instance;
  FilePickerPlatform.instance = fixture.picker;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, fixture.handle);
  tester.view.physicalSize = const Size(800, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    FilePickerPlatform.instance = original;
    messenger.setMockMethodCallHandler(_channel, null);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await initExportPath();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: IncompleteDownloadExportScreen(idList: ids),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

VoidCallback _export(WidgetTester tester) => tester
    .widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Export as folders'),
    )
    .onPressed!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'rapid callbacks open one picker and export the captured values once',
    (tester) async {
      final ids = [42];
      final fixture = await _prepare(tester, ids);
      fixture.picker.gate = Completer<Uri?>();
      final delete = tester
          .widget<SwitchListTile>(find.byType(SwitchListTile))
          .onChanged!;
      final start = _export(tester);
      start();
      start();
      ids.add(43);
      delete(true);
      await tester.pump();
      expect(fixture.picker.calls, 1);
      fixture.picker.gate!.complete(
        Uri.directory('D:/synthetic-exports', windows: true),
      );
      await tester.pumpAndSettle();
      expect(fixture.exports, hasLength(1));
      expect(fixture.exports.single['comic_id'], [42]);
      expect(fixture.exports.single['delete_exported'], false);
      expect(find.text('Export succeeded'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('picker cancellation releases the reservation for retry', (
    tester,
  ) async {
    final fixture = await _prepare(tester, [42]);
    _export(tester)();
    await tester.pumpAndSettle();
    expect(fixture.exports, isEmpty);
    fixture.picker.gate = Completer<Uri?>();
    _export(tester)();
    await tester.pump();
    fixture.picker.gate!.complete(
      Uri.directory('D:/synthetic-exports', windows: true),
    );
    await tester.pumpAndSettle();
    expect(fixture.picker.calls, 2);
    expect(fixture.exports, hasLength(1));
  });

  testWidgets('picker success after disposal does not start an export', (
    tester,
  ) async {
    final fixture = await _prepare(tester, [42]);
    fixture.picker.gate = Completer<Uri?>();
    _export(tester)();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    fixture.picker.gate!.complete(
      Uri.directory('D:/synthetic-exports', windows: true),
    );
    await tester.pumpAndSettle();
    expect(fixture.exports, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('picker failure after disposal is handled', (tester) async {
    final fixture = await _prepare(tester, [42]);
    fixture.picker.gate = Completer<Uri?>();
    _export(tester)();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    fixture.picker.gate!.completeError(StateError('Synthetic picker failure'));
    await tester.pumpAndSettle();
    expect(fixture.exports, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
