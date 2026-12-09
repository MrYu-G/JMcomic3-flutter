import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:jmcomic3/basic/android_display_mode.dart';
import 'package:jmcomic3/basic/methods.dart';

import 'android_version.dart';
import 'string_property.dart';

const _propertyName = 'androidDisplayMode';
final androidDisplayMode = AndroidDisplayModeConfig();

Future<void> initAndroidDisplayMode() async {
  if (Platform.isAndroid && androidVersion >= 23) {
    await androidDisplayMode.load();
  }
}

AndroidDisplayMode? normalizeAndroidDisplayModeValue(
  String raw,
  Iterable<AndroidDisplayMode> modes,
) {
  final value = parseStringPropertyValue(raw, trim: true);
  // Earlier releases persisted Android Display.Mode.toString(). Read only its
  // verified physical fields, ignoring IDs and alternative rates that can change.
  final legacy = RegExp(
    r'\bwidth=(\d+), height=(\d+), refreshRate=(\d+(?:\.\d+)?)',
  ).firstMatch(value);
  final preference = legacy == null
      ? value
      : '${legacy[1]}x${legacy[2]}@${double.parse(legacy[3]!)}';
  for (final mode in modes) {
    if (mode.preference == preference) return mode;
  }
  return null;
}

class AndroidDisplayModeConfig extends ChangeNotifier {
  List<AndroidDisplayMode> _modes = const [];
  AndroidDisplayMode? _selected;
  bool _applying = false;

  List<AndroidDisplayMode> get modes => _modes;
  AndroidDisplayMode? get selected => _selected;
  bool get applying => _applying;

  Future<void> load() async {
    _modes = await methods.loadAndroidModes();
    _selected = normalizeAndroidDisplayModeValue(
      await methods.loadProperty(_propertyName),
      modes,
    );
    await methods.setAndroidMode(selected?.id ?? 0);
    notifyListeners();
  }

  Future<void> select(AndroidDisplayMode? mode) async {
    _applying = true;
    notifyListeners();
    try {
      await methods.setAndroidMode(mode?.id ?? 0);
      try {
        await methods.saveProperty(_propertyName, mode?.preference ?? '');
      } catch (_) {
        // Persistence failed after applying. Restore the previous window request
        // so the visible and saved preference still describe the active choice.
        await methods.setAndroidMode(selected?.id ?? 0);
        rethrow;
      }
      _selected = mode;
    } finally {
      _applying = false;
      notifyListeners();
    }
  }
}
