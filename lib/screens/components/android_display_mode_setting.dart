import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/configs/android_display_mode.dart';
import 'package:jmcomic3/configs/android_version.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'dialogs.dart';
import 'feedback.dart';

Widget androidDisplayModeSetting() => Platform.isAndroid && androidVersion >= 23
    ? const AndroidDisplayModeSetting()
    : const SizedBox.shrink();

class AndroidDisplayModeSetting extends StatefulWidget {
  const AndroidDisplayModeSetting({super.key});

  @override
  State<AndroidDisplayModeSetting> createState() =>
      _AndroidDisplayModeSettingState();
}

class _AndroidDisplayModeSettingState extends State<AndroidDisplayModeSetting> {
  bool _choosing = false;

  Future<void> _choose() async {
    setState(() => _choosing = true);
    try {
      final options = androidDisplayMode.modes;
      // Zero is Android's system-default mode. A null dialog result is cancel.
      final id = await chooseMapDialog<int>(
        context,
        title: context.l10n.tr('安卓屏幕刷新率', en: 'Android refresh rate'),
        values: {
          context.l10n.tr('跟随系统', en: 'System default'): 0,
          for (final mode in options) mode.label: mode.id,
        },
      );
      if (id == null) return;
      await androidDisplayMode.select(
        id == 0 ? null : options.firstWhere((mode) => mode.id == id),
      );
    } catch (_) {
      if (mounted) {
        defaultToast(
          context,
          context.l10n.tr(
            '设置失败，请重试',
            en: 'Could not apply setting. Please retry.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: androidDisplayMode,
    builder: (context, _) => ListTile(
      title: Text(context.l10n.tr('屏幕刷新率(安卓)', en: 'Refresh rate (Android)')),
      subtitle: Text(
        androidDisplayMode.selected?.label ??
            context.l10n.tr('跟随系统', en: 'System default'),
      ),
      onTap: _choosing || androidDisplayMode.applying ? null : _choose,
    ),
  );
}
