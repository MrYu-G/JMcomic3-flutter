import 'dart:io';

import 'package:flutter/services.dart';

/// Android owns the settings round trip and the installer-readable APK copy.
class AndroidUpdateInstaller {
  const AndroidUpdateInstaller();

  static const _channel = MethodChannel('jmcomic3/update_installer');

  bool get supported => Platform.isAndroid;

  /// Returns after the user returns from settings, or immediately if allowed.
  Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestInstallPermission') ?? false;

  /// Opens Android's installer; completion is not a successful installation.
  Future<void> install(File file, String sha256Hex) =>
      _channel.invokeMethod<void>('installVerifiedApk', {
        'path': file.path,
        'sha256': sha256Hex,
      });
}
