import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/export_path.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('methods');
const _oldPath = 'D:/synthetic-exports';
const _newPath = '/storage/emulated/0/Download/exports';
const _failure = 'Could not change export folder. Retry.';

class _Picker extends FilePickerPlatform {
  Uri? result = Uri.parse('content://provider/tree/exports');
  bool fail = false;
  Completer<void>? gate;

  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    await gate?.future;
    if (fail) throw PlatformException(code: 'invalid_activity');
    return result;
  }
}

Future<void> _mount(WidgetTester tester) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: Scaffold(body: displayExportPathInfo()),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FilePickerPlatform original;
  late _Picker picker;
  late List<String> saved;
  late bool failResolver;
  late bool failSave;
  Completer<void>? saveGate;

  setUp(() async {
    original = FilePickerPlatform.instance;
    picker = _Picker();
    FilePickerPlatform.instance = picker;
    saved = [];
    failResolver = false;
    failSave = false;
    saveGate = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          if (call.method == 'androidDirectoryPath') {
            if (failResolver) throw PlatformException(code: 'unknown_path');
            return _newPath;
          }
          final request = jsonDecode(call.arguments as String) as Map;
          switch (request['method']) {
            case 'load_property':
              return jsonEncode({
                'error_message': '',
                'response_data': _oldPath,
              });
            case 'save_property':
              final params = jsonDecode(request['params'] as String) as Map;
              expectSync(params['k'], 'export_path');
              saved.add(params['v'] as String);
              await saveGate?.future;
              return jsonEncode({
                'error_message': failSave ? 'Synthetic save failure' : '',
                'response_data': '',
              });
            default:
              throw StateError('Unexpected method: ${request['method']}');
          }
        });
    await initExportPath();
  });

  tearDown(() {
    FilePickerPlatform.instance = original;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  for (final stage in ['picker', 'resolver', 'save']) {
    testWidgets('export settings retain path and show $stage failure', (
      tester,
    ) async {
      picker.fail = stage == 'picker';
      failResolver = stage == 'resolver';
      failSave = stage == 'save';
      await _mount(tester);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      expect(find.text(_oldPath), findsOneWidget);
      expect(find.text(_newPath), findsNothing);
      expect(find.text(_failure), findsOneWidget);
      expect(saved, stage == 'save' ? [_newPath] : isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('cancelled export selection keeps the path without feedback', (
    tester,
  ) async {
    picker.result = null;
    await _mount(tester);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.text(_oldPath), findsOneWidget);
    expect(find.text(_failure), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('export settings publish the path only after saving', (
    tester,
  ) async {
    saveGate = Completer<void>();
    await _mount(tester);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(saved, [_newPath]);
    expect(find.text(_oldPath), findsOneWidget);
    saveGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text(_newPath), findsOneWidget);
    expect(find.text(_failure), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving settings during selection does not save the late path', (
    tester,
  ) async {
    picker.gate = Completer<void>();
    await _mount(tester);
    await tester.tap(find.byType(ListTile));
    await tester.pumpWidget(const SizedBox.shrink());
    picker.gate!.complete();
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'leaving settings during a failed save does not use disposed UI',
    (tester) async {
      saveGate = Completer<void>();
      failSave = true;
      await _mount(tester);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      expect(saved, [_newPath]);
      await tester.pumpWidget(const SizedBox.shrink());
      saveGate!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
