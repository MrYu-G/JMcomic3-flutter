import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'package:jmcomic3/screens/components/dialogs.dart';

import '../basic/methods.dart';
import 'enum_property.dart';

enum AppOrientation { normal, landscape, portrait }

String appOrientationName(AppOrientation type, BuildContext context) {
  switch (type) {
    case AppOrientation.normal:
      return context.l10n.tr("跟随系统", en: "System default");
    case AppOrientation.landscape:
      return context.l10n.tr("横屏", en: "Landscape");
    case AppOrientation.portrait:
      return context.l10n.tr("竖屏", en: "Portrait");
  }
}

const _propertyName = "appOrientation";
late AppOrientation _appOrientation;

Future initAppOrientation() async {
  _appOrientation = _fromString(await methods.loadProperty(_propertyName));
  _set();
}

AppOrientation _fromString(String valueForm) {
  return parseEnumPropertyValue(
    valueForm,
    AppOrientation.values,
    AppOrientation.normal,
  );
}

AppOrientation get currentAppOrientation => _appOrientation;

Future chooseAppOrientation(BuildContext context) async {
  final Map<String, AppOrientation> map = {};
  for (var element in AppOrientation.values) {
    map[appOrientationName(element, context)] = element;
  }
  final newAppOrientation = await chooseMapDialog(
    context,
    title: context.l10n.tr("选择屏幕方向", en: "Choose screen orientation"),
    values: map,
  );
  if (newAppOrientation != null) {
    await methods.saveProperty(_propertyName, "$newAppOrientation");
    _appOrientation = newAppOrientation;
    _set();
  }
}

Widget appOrientationWidget() {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const SizedBox.shrink();
  }
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        title: Text(context.l10n.tr("屏幕方向", en: "Screen orientation")),
        subtitle: Text(appOrientationName(_appOrientation, context)),
        onTap: () async {
          await chooseAppOrientation(context);
          setState(() {});
        },
      );
    },
  );
}

void _set() {
  if (Platform.isAndroid || Platform.isIOS) {
    switch (_appOrientation) {
      case AppOrientation.normal:
        SystemChrome.setPreferredOrientations([]);
        break;
      case AppOrientation.landscape:
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        break;
      case AppOrientation.portrait:
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
        break;
    }
  }
}
