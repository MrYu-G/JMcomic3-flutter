import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/file_actions.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('methods');

class _Picker extends FilePickerPlatform {
  Uri? result;
  WindowsOptions? lastWindowsOptions;

  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastWindowsOptions = windowsOptions;
    return result;
  }
}

Future<BuildContext> _mount(WidgetTester tester) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (value) {
          context = value;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return context;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FilePickerPlatform original;
  late _Picker picker;
  final calls = <MethodCall>[];
  Object? nativePath;

  setUp(() {
    original = FilePickerPlatform.instance;
    picker = _Picker();
    FilePickerPlatform.instance = picker;
    calls.clear();
    nativePath = '/storage/emulated/0/漫画 备份';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          expect(call.method, 'androidDirectoryPath');
          if (nativePath case final PlatformException error) throw error;
          return nativePath;
        });
  });

  tearDown(() {
    FilePickerPlatform.instance = original;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('file URI preserves Unicode and spaces in a filesystem path', (
    tester,
  ) async {
    picker.result = Uri.parse(
      'file:///D:/%E6%BC%AB%E7%94%BB%20%E5%A4%87%E4%BB%BD/',
    );
    final context = await _mount(tester);
    expect(
      await chooseFolder(context),
      Platform.isWindows ? 'D:\\漫画 备份\\' : '/D:/漫画 备份/',
    );
    expect(calls, isEmpty);
    expect(picker.lastWindowsOptions?.addToRecent, isTrue);
  });

  testWidgets('Android tree URI is resolved by the native picker adapter', (
    tester,
  ) async {
    picker.result = Uri.parse(
      'content://com.android.externalstorage.documents/tree/primary%3A%E6%BC%AB%E7%94%BB%20%E5%A4%87%E4%BB%BD',
    );
    final context = await _mount(tester);
    expect(await chooseFolder(context), '/storage/emulated/0/漫画 备份');
    expect(calls.single.arguments, picker.result.toString());
  });

  testWidgets('cancelling directory selection never resolves a path', (
    tester,
  ) async {
    final context = await _mount(tester);
    expect(await chooseFolder(context), isNull);
    expect(calls, isEmpty);
  });

  for (final missing in <Object?>[null, '', 42]) {
    testWidgets('missing or malformed native path fails explicitly: $missing', (
      tester,
    ) async {
      nativePath = missing;
      picker.result = Uri.parse(
        'content://com.android.externalstorage.documents/tree/primary%3ATest',
      );
      final context = await _mount(tester);
      await expectLater(chooseFolder(context), throwsFormatException);
    });
  }

  testWidgets('unresolvable Android selection propagates the platform error', (
    tester,
  ) async {
    nativePath = PlatformException(code: 'unknown_path');
    picker.result = Uri.parse('content://provider/tree/unsupported');
    final context = await _mount(tester);
    await expectLater(
      chooseFolder(context),
      throwsA(
        isA<PlatformException>().having((e) => e.code, 'code', 'unknown_path'),
      ),
    );
    expect(calls, hasLength(1));
  });

  testWidgets('non-file URI is never sent to an import or export as a path', (
    tester,
  ) async {
    picker.result = Uri.parse('https://example.invalid/folder');
    final context = await _mount(tester);
    await expectLater(chooseFolder(context), throwsUnsupportedError);
    expect(calls, isEmpty);
  });
}
