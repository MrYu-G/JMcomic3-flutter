import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'package:jmcomic3/screens/components/dialogs.dart';

import '../basic/methods.dart';
import 'DesktopAuthenticationScreen.dart';
import 'android_version.dart';
import 'bool_property.dart';

const _propertyName = "authentication";
late bool _authentication;

Future<void> initAuthentication() async {
  if (Platform.isIOS || androidVersion >= 29) {
    _authentication = parseBoolPropertyValue(
      await methods.loadProperty(_propertyName),
      fallback: false,
    );
  } else if (Platform.isAndroid) {
    _authentication = false;
  } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    _authentication = await needDesktopAuthentication();
  } else {
    _authentication = false;
  }
}

bool currentAuthentication() {
  return _authentication;
}

Future<bool> verifyAuthentication(BuildContext context) async {
  if (Platform.isIOS || androidVersion >= 29) {
    return await verifyNativeAuthentication(context);
  }
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    return await Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const VerifyPassword()),
        ) ==
        true;
  }
  return false;
}

Widget authenticationSetting() {
  if (Platform.isIOS || androidVersion >= 29) {
    return StatefulBuilder(
      builder: (BuildContext context, void Function(void Function()) setState) {
        final l10n = context.l10n;
        return ListTile(
          title: Text(l10n.tr("启动时验证身份", en: "Verify identity on launch")),
          subtitle: Text(
            '${l10n.boolLabel(_authentication)} · '
            '${l10n.tr("使用系统密码或生物识别解锁", en: "Unlock with system password or biometrics")}',
          ),
          onTap: () async {
            await _chooseAuthentication(context);
            if (!context.mounted) return;
            setState(() {});
          },
        );
      },
    );
  }
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    return StatefulBuilder(
      builder: (BuildContext context, void Function(void Function()) setState) {
        final l10n = context.l10n;
        return ListTile(
          title: Text(l10n.tr("设置应用程序密码", en: "Set application password")),
          onTap: () async {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const SetPassword()),
            );
          },
        );
      },
    );
  }
  return Container();
}

Future<bool> verifyNativeAuthentication(BuildContext context) {
  final l10n = context.l10n;
  return methods.verifyAuthentication(
    title: l10n.tr('验证身份', en: 'Verify identity'),
    description: l10n.tr('需要验证您的身份', en: 'Please verify your identity'),
    cancelLabel: l10n.tr('取消', en: 'Cancel'),
  );
}

Future<void> _chooseAuthentication(BuildContext context) async {
  if (await verifyNativeAuthentication(context)) {
    if (!context.mounted) return;
    final l10n = context.l10n;
    String? result = await chooseListDialog<String>(
      context,
      title: l10n.tr("启动时验证身份？", en: "Verify identity on launch?"),
      values: [l10n.yes, l10n.no],
    );
    if (!context.mounted) return;
    if (result != null) {
      var target = result == l10n.yes;
      await methods.saveProperty(_propertyName, "$target");
      _authentication = target;
    }
  }
}
