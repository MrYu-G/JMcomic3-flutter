import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'package:jmcomic3/configs/android_version.dart';
import 'package:jmcomic3/basic/methods.dart';

import 'feedback.dart';

Future<bool> androidGalleryPermissionRequest() async {
  if (Platform.isAndroid && androidVersion < 33) {
    return await (Permission.storage.request()).isGranted;
  }
  return true;
}

Future<bool> androidMangeStorageRequest() async {
  if (Platform.isAndroid) {
    if (androidVersion < 30) {
      return await (Permission.storage.request()).isGranted;
    }
    return await (Permission.manageExternalStorage.request()).isGranted;
  }
  return true;
}

Future<void> saveImageFileToGallery(BuildContext context, String path) async {
  if (!context.mounted) return;
  final l10n = context.l10n;
  try {
    if (!await androidGalleryPermissionRequest()) {
      if (context.mounted) {
        defaultToast(context, l10n.tr('申请权限被拒绝', en: 'Permission denied'));
      }
      return;
    }
    if (!context.mounted) return;
    if (!Platform.isIOS && !Platform.isAndroid) {
      defaultToast(context, l10n.tr('暂不支持该平台', en: 'Platform not supported'));
      return;
    }
    await methods.saveImageFileToGallery(path);
    if (context.mounted) {
      defaultToast(context, l10n.tr('保存成功', en: 'Saved successfully'));
    }
  } catch (_) {
    if (context.mounted) {
      defaultToast(
        context,
        l10n.tr('保存失败，请重试', en: 'Unable to save image. Retry.'),
      );
    }
  }
}

Future<void> saveImageFileToFile(BuildContext context, String path) async {
  if (!context.mounted) return;
  final l10n = context.l10n;
  try {
    if (!await androidGalleryPermissionRequest()) {
      if (context.mounted) {
        defaultToast(context, l10n.tr('申请权限被拒绝', en: 'Permission denied'));
      }
      return;
    }
    if (!context.mounted) return;
    final String? folder;
    if (Platform.isAndroid) {
      folder = await methods.picturesDir();
    } else if (Platform.isIOS) {
      folder = '${await methods.iosGetDocumentDir()}/pictures';
    } else {
      folder = await chooseFolder(context);
    }
    if (folder == null || !context.mounted) return;
    await methods.copyPictureToFolder(folder, path);
    if (context.mounted) {
      defaultToast(context, l10n.tr('保存成功', en: 'Saved successfully'));
    }
  } catch (_) {
    if (context.mounted) {
      defaultToast(
        context,
        l10n.tr('保存失败，请重试', en: 'Unable to save image. Retry.'),
      );
    }
  }
}

/// 选择一个文件夹用于保存文件
Future<String?> chooseFolder(BuildContext context) async {
  final directory = await FilePicker.pickDirectory(
    windowsOptions: const WindowsOptions(addToRecent: true),
    dialogTitle: context.l10n.tr(
      "选择一个文件夹, 将文件保存到这里",
      en: "Choose a folder to save files",
    ),
  );
  if (directory == null) return null;
  // Native imports and exports consume filesystem paths. Keep Android's
  // provider-specific URI resolution at the platform boundary.
  if (directory.scheme == 'content') {
    return methods.androidDirectoryPath(directory);
  }
  return directory.toFilePath();
}
