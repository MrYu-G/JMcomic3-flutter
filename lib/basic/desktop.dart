import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:jmcomic3/basic/methods.dart';

const _channel = MethodChannel('methods');

typedef DesktopPropertySaver = Future<void> Function(String key, String value);

@visibleForTesting
bool? debugDesktopWindowWindowsOverride;

bool get _isWindows => debugDesktopWindowWindowsOverride ?? Platform.isWindows;

bool _listening = false;
DesktopPropertySaver _propertySaver = methods.saveProperty;

void onDesktopStart({DesktopPropertySaver? saveProperty}) {
  if (!_isWindows) return;
  _propertySaver = saveProperty ?? methods.saveProperty;
  if (_listening) return;
  _listening = true;
  _channel.setMethodCallHandler(_handleNativeCall);
}

void onDesktopStop() {
  if (!_listening) return;
  _listening = false;
  _propertySaver = methods.saveProperty;
  _channel.setMethodCallHandler(null);
}

Future<Size?> getDesktopWindowSize() async {
  if (!_isWindows) return null;
  final raw = await _channel.invokeMethod<Object?>('get_window_size');
  if (raw == null) return null;
  final size = _parseWindowSize(raw);
  if (size == null) {
    throw FormatException('Invalid desktop window size: $raw');
  }
  return size;
}

Future<void> setDesktopWindowSize(Size size) async {
  if (!_isWindows) return;
  if (!size.width.isFinite ||
      !size.height.isFinite ||
      size.width <= 0 ||
      size.height <= 0) {
    throw ArgumentError.value(
      size,
      'size',
      'Window size must have finite positive dimensions.',
    );
  }
  await _channel.invokeMethod<void>('set_window_size', <String, double>{
    'width': size.width,
    'height': size.height,
  });
}

Future<void> _handleNativeCall(MethodCall call) async {
  if (call.method != 'window_resized') return;
  final size = _parseWindowSize(call.arguments);
  if (size == null) return;
  final save = _propertySaver;
  await save('window_width', '${size.width.toInt()}');
  await save('window_height', '${size.height.toInt()}');
}

Size? _parseWindowSize(Object? raw) {
  if (raw is! Map) return null;
  final width = raw['width'];
  final height = raw['height'];
  if (width is! num || height is! num) return null;
  final w = width.toDouble();
  final h = height.toDouble();
  if (!w.isFinite || !h.isFinite || w <= 0 || h <= 0) return null;
  return Size(w, h);
}
