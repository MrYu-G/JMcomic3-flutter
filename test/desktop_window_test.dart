import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/desktop.dart';

const _channel = MethodChannel('methods');

Future<void> _dispatchNativeCall(String method, [Object? arguments]) async {
  final encoded = const StandardMethodCodec().encodeMethodCall(
    MethodCall(method, arguments),
  );
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(_channel.name, encoded, (_) {});
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final properties = <Map<String, dynamic>>[];
  final platformCalls = <MethodCall>[];
  Object? getSizeResult = const <String, Object?>{
    'width': 1280.0,
    'height': 720.0,
  };

  setUp(() {
    debugDesktopWindowWindowsOverride = true;
    properties.clear();
    platformCalls.clear();
    getSizeResult = const <String, Object?>{'width': 1280.0, 'height': 720.0};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          platformCalls.add(call);
          if (call.method == 'invoke') {
            final request = jsonDecode(call.arguments as String) as Map;
            expect(request['method'], 'save_property');
            properties.add(
              jsonDecode(request['params'] as String) as Map<String, dynamic>,
            );
            return jsonEncode({'error_message': '', 'response_data': ''});
          }
          if (call.method == 'get_window_size') {
            return getSizeResult;
          }
          if (call.method == 'set_window_size') {
            return true;
          }
          throw StateError('Unexpected method call: ${call.method}');
        });
  });

  tearDown(() {
    onDesktopStop();
    debugDesktopWindowWindowsOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test(
    'window_resized saves integer logical dimensions and ignores other calls',
    () async {
      onDesktopStart();
      await _dispatchNativeCall('window_focused', const {'width': 800});
      await _dispatchNativeCall('window_resized', const {
        'width': 0,
        'height': 720,
      });
      expect(properties, isEmpty);

      await _dispatchNativeCall('window_resized', const {
        'width': 1024.9,
        'height': 720.8,
      });
      expect(properties, [
        {'k': 'window_width', 'v': '1024'},
        {'k': 'window_height', 'v': '720'},
      ]);
    },
  );

  test('onDesktopStop detaches listener and is idempotent', () async {
    onDesktopStart();
    onDesktopStop();
    onDesktopStop();
    await _dispatchNativeCall('window_resized', const {
      'width': 960.0,
      'height': 640.0,
    });
    expect(properties, isEmpty);
  });

  test('getDesktopWindowSize reads logical size and handles null', () async {
    expect(await getDesktopWindowSize(), const Size(1280, 720));

    getSizeResult = null;
    expect(await getDesktopWindowSize(), isNull);

    getSizeResult = const {'width': 0, 'height': 720};
    await expectLater(getDesktopWindowSize(), throwsFormatException);
  });

  test(
    'setDesktopWindowSize sends logical dimensions and validates input',
    () async {
      await setDesktopWindowSize(const Size(1100.5, 680.25));
      expect(platformCalls, hasLength(1));
      expect(platformCalls.single.method, 'set_window_size');
      expect(platformCalls.single.arguments, {
        'width': 1100.5,
        'height': 680.25,
      });

      await expectLater(setDesktopWindowSize(Size.zero), throwsArgumentError);
      await expectLater(
        setDesktopWindowSize(const Size(double.nan, 500)),
        throwsArgumentError,
      );
      expect(platformCalls, hasLength(1));
    },
  );

  test('non-Windows platforms are no-ops without channel traffic', () async {
    debugDesktopWindowWindowsOverride = false;
    onDesktopStart();
    await _dispatchNativeCall('window_resized', const {
      'width': 1024.0,
      'height': 720.0,
    });
    expect(await getDesktopWindowSize(), isNull);
    await setDesktopWindowSize(const Size(1024, 720));
    onDesktopStop();
    expect(platformCalls, isEmpty);
    expect(properties, isEmpty);
  });
}
