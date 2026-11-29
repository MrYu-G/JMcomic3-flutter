import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/file_actions.dart';
import 'package:jmcomic3/screens/file_photo_view_screen.dart';

const _channel = MethodChannel('methods');
Future<void> Function(String name, WidgetTester tester)? imageSaveCheckpoint;

class _Picker extends FilePickerPlatform {
  String? folder = 'D:/synthetic-save-target';
  bool fail = false;
  Completer<void>? gate;
  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    await gate?.future;
    if (fail) throw const FileSystemException('Synthetic picker failure');
    return folder;
  }
}

class _Fixture {
  final picker = _Picker();
  final copies = <Map>[];
  bool failCopy = false;
  Completer<void>? copyGate;
  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    if (request['method'] != 'copyPictureToFolder') {
      throw StateError('Unexpected method: ${request['method']}');
    }
    copies.add(jsonDecode(request['params'] as String) as Map);
    await copyGate?.future;
    return jsonEncode({
      'error_message': failCopy ? 'Synthetic copy failure' : '',
      'response_data': '',
    });
  }
}

Future<BuildContext> _mount(
  WidgetTester tester, {
  String language = 'en',
  Widget? screen,
}) async {
  late BuildContext result;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => RepaintBoundary(
        key: const ValueKey('image-save-preview'),
        child: child!,
      ),
      home: Builder(
        builder: (context) {
          result = context;
          return screen ??
              const Scaffold(body: Center(child: Icon(Icons.image, size: 100)));
        },
      ),
    ),
  );
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Fixture fixture;
  late FilePickerPlatform originalPicker;
  setUp(() {
    fixture = _Fixture();
    originalPicker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = fixture.picker;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, fixture.handle);
  });
  tearDown(() {
    FilePickerPlatform.instance = originalPicker;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('save success reports completion and passes selected path', (
    tester,
  ) async {
    final context = await _mount(tester);
    await saveImageFileToFile(context, 'D:/synthetic-source.png');
    await tester.pump();
    expect(fixture.copies.single, {
      'folder': 'D:/synthetic-save-target',
      'path': 'D:/synthetic-source.png',
    });
    expect(find.text('Saved successfully'), findsOneWidget);
    await imageSaveCheckpoint?.call('image-save-success-en', tester);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('picker cancellation is quiet and never copies', (tester) async {
    fixture.picker.folder = null;
    final context = await _mount(tester);
    await saveImageFileToFile(context, 'D:/synthetic-source.png');
    await tester.pump();
    expect(fixture.copies, isEmpty);
    expect(find.text('Saved successfully'), findsNothing);
    expect(find.text('Unable to save image. Retry.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final pickerFails in [true, false]) {
    testWidgets(
      '${pickerFails ? 'picker' : 'copy'} failure reports and permits retry',
      (tester) async {
        fixture.picker.fail = pickerFails;
        fixture.failCopy = !pickerFails;
        final context = await _mount(tester, language: 'zh');
        await saveImageFileToFile(context, 'D:/synthetic-source.png');
        await tester.pump();
        expect(find.text('保存失败，请重试'), findsOneWidget);
        expect(fixture.copies, hasLength(pickerFails ? 0 : 1));
        if (pickerFails) {
          await imageSaveCheckpoint?.call('image-save-failure-zh', tester);
        }
        fixture.picker.fail = false;
        fixture.failCopy = false;
        await saveImageFileToFile(context, 'D:/synthetic-source.png');
        await tester.pump();
        expect(find.text('保存成功'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('closing owner during picker stops before file copy', (
    tester,
  ) async {
    fixture.picker.gate = Completer<void>();
    final context = await _mount(tester);
    final pending = saveImageFileToFile(context, 'D:/synthetic-source.png');
    await tester.pumpWidget(const SizedBox.shrink());
    fixture.picker.gate!.complete();
    await pending;
    expect(fixture.copies, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final failure in [false, true]) {
    testWidgets(
      'late copy ${failure ? 'failure' : 'success'} is safe after disposal',
      (tester) async {
        fixture.copyGate = Completer<void>();
        fixture.failCopy = failure;
        final context = await _mount(tester);
        final pending = saveImageFileToFile(context, 'D:/synthetic-source.png');
        await tester.pump();
        expect(fixture.copies, hasLength(1));
        await tester.pumpWidget(const SizedBox.shrink());
        fixture.copyGate!.complete();
        await pending;
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('desktop gallery helper reports unsupported platform', (
    tester,
  ) async {
    final context = await _mount(tester);
    await saveImageFileToGallery(context, 'D:/synthetic-source.png');
    await tester.pump();
    expect(find.text('Platform not supported'), findsOneWidget);
    expect(fixture.copies, isEmpty);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo preview save action handles picker failure', (
    tester,
  ) async {
    late Directory directory;
    late String path;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('jm3-save-feedback-');
      path = '${directory.path}/synthetic.png';
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 40, 40),
        Paint()..color = Colors.blueGrey,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(40, 40);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File(path).writeAsBytes(bytes.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    });
    addTearDown(() async => directory.delete(recursive: true));
    fixture.picker.fail = true;
    final context = await _mount(tester);
    await tester.runAsync(() async {
      await precacheImage(FileImage(File(path)), context);
    });
    await _mount(tester, screen: FilePhotoViewScreen(path));
    await tester.pumpAndSettle();
    final gesture = tester
        .widgetList<GestureDetector>(find.byType(GestureDetector))
        .firstWhere((widget) => widget.onLongPress != null);
    gesture.onLongPress!();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save image to file'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to save image. Retry.'), findsOneWidget);
    expect(fixture.copies, isEmpty);
    await imageSaveCheckpoint?.call('photo-preview-save-failure-en', tester);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
