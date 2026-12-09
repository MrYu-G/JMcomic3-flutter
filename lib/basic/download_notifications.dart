import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:jmcomic3/configs/app_locale.dart';

/// Permission belongs to the download action; declining does not block work.
class DownloadNotifications {
  static const _channel = MethodChannel('jmcomic3/download_notifications');

  @visibleForTesting
  static bool? debugIsAndroidOverride;

  static Future<bool> request({String? locale}) async {
    final isAndroid = debugIsAndroidOverride ?? Platform.isAndroid;
    if (!isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('requestPermission', {
            'locale':
                locale ??
                currentAppLocale?.languageCode ??
                PlatformDispatcher.instance.locale.languageCode,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
