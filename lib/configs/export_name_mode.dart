import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/dialogs.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

import 'string_property.dart';

const _propertyName = 'export_name_mode';

enum ExportNameMode {
  codeAndTitle('code_and_title'),
  codeOnly('code_only'),
  titleOnly('title_only');

  const ExportNameMode(this.wireValue);

  final String wireValue;

  static ExportNameMode parse(String raw) =>
      switch (parseStringPropertyValue(raw, trim: true).toLowerCase()) {
        'code_only' => ExportNameMode.codeOnly,
        'title_only' => ExportNameMode.titleOnly,
        _ => ExportNameMode.codeAndTitle,
      };

  String label(AppLocalizations l10n) => switch (this) {
    ExportNameMode.codeAndTitle => l10n.tr(
      '代码 + 标题（例如 123456_漫画标题）',
      en: 'Code + Title (e.g. 123456_Title)',
    ),
    ExportNameMode.codeOnly => l10n.tr(
      '仅代码（例如 123456）',
      en: 'Code only (e.g. 123456)',
    ),
    ExportNameMode.titleOnly => l10n.tr(
      '仅标题（例如 漫画标题）',
      en: 'Title only (e.g. Title)',
    ),
  };

  /// 导出时手动重命名弹窗的默认初值，与当前导出命名模式保持一致。
  String defaultRenameInput(int albumId, String albumName) {
    final trimmed = albumName.trim();
    return switch (this) {
      ExportNameMode.codeOnly => '$albumId',
      ExportNameMode.titleOnly => trimmed.isEmpty ? 'album_$albumId' : trimmed,
      ExportNameMode.codeAndTitle =>
        trimmed.isEmpty ? 'album_$albumId' : '${albumId}_$trimmed',
    };
  }
}

final ValueNotifier<ExportNameMode> exportNameModeNotifier =
    ValueNotifier<ExportNameMode>(ExportNameMode.codeAndTitle);

ExportNameMode get currentExportNameMode => exportNameModeNotifier.value;

Future<void> initExportNameMode() async {
  exportNameModeNotifier.value = ExportNameMode.parse(
    await methods.loadProperty(_propertyName),
  );
}

Future<void> saveExportNameMode(ExportNameMode mode) async {
  await methods.saveProperty(_propertyName, mode.wireValue);
  exportNameModeNotifier.value = mode;
}

Widget exportNameModeSetting() => const _ExportNameModeSetting();

class _ExportNameModeSetting extends StatefulWidget {
  const _ExportNameModeSetting();

  @override
  State<_ExportNameModeSetting> createState() => _ExportNameModeSettingState();
}

class _ExportNameModeSettingState extends State<_ExportNameModeSetting> {
  bool _saving = false;

  Future<void> _choose() async {
    if (_saving) return;
    final l10n = context.l10n;
    final selected = await chooseMapDialog<ExportNameMode>(
      context,
      title: l10n.tr('导出命名', en: 'Export naming'),
      values: {
        for (final mode in ExportNameMode.values) mode.label(l10n): mode,
      },
    );
    if (!mounted || selected == null || selected == currentExportNameMode) {
      return;
    }
    setState(() => _saving = true);
    try {
      await saveExportNameMode(selected);
    } catch (_) {
      if (mounted) {
        defaultToast(
          context,
          l10n.tr('保存失败，请重试', en: 'Could not save. Retry.'),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ExportNameMode>(
      valueListenable: exportNameModeNotifier,
      builder: (context, mode, _) => ListTile(
        key: const ValueKey('export-name-mode-setting'),
        enabled: !_saving,
        title: Text(context.l10n.tr('导出命名', en: 'Export naming')),
        subtitle: Text(mode.label(context.l10n)),
        onTap: _saving ? null : _choose,
      ),
    );
  }
}
