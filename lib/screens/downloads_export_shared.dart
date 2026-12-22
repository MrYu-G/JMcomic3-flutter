import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/configs/export_name_mode.dart';
import 'package:jmcomic3/configs/export_path.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/content_loading.dart';
import 'package:jmcomic3/screens/components/feedback.dart';
import 'package:jmcomic3/screens/components/right_click_pop.dart';

enum DownloadExportScope {
  completed,
  includingIncomplete;

  bool accepts(DownloadAlbum album) => switch (this) {
    completed => album.isDownloaded,
    includingIncomplete => !album.isDeleting,
  };
}

/// 批量导出页会在每个卡片构建时判断选中状态；Set 让包含判断和切换保持 O(1)。
void toggleSelectedDownloadId(Set<int> selected, int id) {
  if (!selected.add(id)) {
    selected.remove(id);
  }
}

/// 刷新下载列表后只保留仍可导出的项目，并沿用旧逻辑保留用户原本的选择顺序。
Set<int> restoreSelectedIdSet(
  Set<int> previousSelected,
  List<DownloadAlbum> latest,
) {
  final latestIds = latest.map((e) => e.id).toSet();
  return previousSelected.where(latestIds.contains).toSet();
}

/// 批量导出与含未完成导出页共享的页面外壳、状态展示与通用选项区。
class ExportActionScaffold extends StatelessWidget {
  const ExportActionScaffold({
    super.key,
    required this.title,
    required this.exporting,
    required this.exported,
    required this.exportFail,
    required this.error,
    required this.exportMessage,
    required this.deleteLabel,
    required this.deleteValue,
    required this.onDeleteChanged,
    required this.actions,
  });

  final String title;
  final bool exporting;
  final bool exported;
  final bool exportFail;
  final Object? error;
  final String exportMessage;
  final String deleteLabel;
  final bool deleteValue;
  final ValueChanged<bool> onDeleteChanged;
  final List<Widget> actions;

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;
    if (exporting) {
      return ContentLoading(
        label: exportMessage.isEmpty
            ? l10n.tr('正在导出', en: 'Exporting')
            : l10n.tr(exportMessage),
      );
    }
    if (exportFail) {
      return Center(
        child: Text(
          '${l10n.tr('导出失败', en: 'Export failed')}\n$error\n($exportMessage)',
        ),
      );
    }
    if (exported) {
      return Center(child: Text(l10n.tr('导出成功', en: 'Export succeeded')));
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            displayExportPathInfo(),
            const SizedBox(height: 12),
            exportNameModeSetting(),
            const SizedBox(height: 4),
            SwitchListTile(
              title: Text(deleteLabel),
              value: deleteValue,
              onChanged: onDeleteChanged,
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              actions[i],
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(
      context: context,
      canPop: !exporting,
      child: PopScope(
        canPop: !exporting,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && exporting) {
            defaultToast(
              context,
              context.l10n.tr('导出中，请稍候…', en: 'Exporting, please wait…'),
            );
          }
        },
        child: Scaffold(
          appBar: AppBar(title: Text(title)),
          body: _buildBody(context),
        ),
      ),
    );
  }
}
