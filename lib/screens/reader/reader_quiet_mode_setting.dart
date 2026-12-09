import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/configs/quiet_reading_mode.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import '../components/feedback.dart';
import 'reader_setting_tile.dart';

class ReaderQuietModeSetting extends StatefulWidget {
  const ReaderQuietModeSetting({super.key, this.readerPanel = false});

  final bool readerPanel;

  @override
  State<ReaderQuietModeSetting> createState() => _ReaderQuietModeSettingState();
}

class _ReaderQuietModeSettingState extends State<ReaderQuietModeSetting> {
  bool _saving = false;

  Future<void> _setEnabled(bool enabled) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await setQuietReadingMode(enabled);
    } catch (_) {
      if (mounted) {
        defaultToast(
          context,
          context.l10n.tr('保存失败，请重试', en: 'Unable to save. Retry.'),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.tr('沉浸阅读', en: 'Immersive reading');
    final description = context.l10n.tr(
      '隐藏底部电量、时间、网络与页码，保留阅读控制',
      en: 'Hide battery, time, network and page status. Reader controls stay available.',
    );
    return ValueListenableBuilder<bool>(
      valueListenable: quietReadingMode,
      builder: (context, enabled, _) {
        if (widget.readerPanel) {
          return ReaderSettingTile(
            key: const ValueKey('reader-quiet-mode-setting'),
            icon: Icons.visibility_off_outlined,
            label: label,
            value: enabled
                ? context.l10n.tr('开启', en: 'On')
                : context.l10n.tr('关闭', en: 'Off'),
            description: description,
            toggled: enabled,
            onPressed: _saving ? null : () => _setEnabled(!enabled),
          );
        }
        return SwitchListTile(
          key: const ValueKey('reader-quiet-mode-setting'),
          title: Text(label),
          subtitle: Text(description),
          value: enabled,
          onChanged: _saving ? null : _setEnabled,
        );
      },
    );
  }
}
