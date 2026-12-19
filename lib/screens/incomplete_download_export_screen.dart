import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'package:jmcomic3/screens/components/file_actions.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

import '../configs/export_path.dart';
import '../configs/is_pro.dart';
import 'components/content_loading.dart';
import 'components/right_click_pop.dart';

class IncompleteDownloadExportScreen extends StatefulWidget {
  final List<int> idList;

  const IncompleteDownloadExportScreen({Key? key, required this.idList})
    : super(key: key);

  @override
  State<StatefulWidget> createState() => _IncompleteDownloadExportScreenState();
}

class _IncompleteDownloadExportScreenState
    extends State<IncompleteDownloadExportScreen> {
  bool exporting = false;
  bool exported = false;
  bool exportFail = false;
  dynamic e;
  String exportMessage = '';
  bool deleteExport = false;

  Widget _body() {
    final l10n = context.l10n;
    final proSuffix = !hasProAccess
        ? '\n${l10n.tr('（发电后使用）', en: '(Support required)')}'
        : '';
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
          '${l10n.tr('导出失败', en: 'Export failed')}\n$e\n($exportMessage)',
        ),
      );
    }
    if (exported) {
      return Center(child: Text(l10n.tr('导出成功', en: 'Export succeeded')));
    }
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    Widget exportOption(VoidCallback onPressed, String label) => OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: !hasProAccess ? TextStyle(color: muted) : null,
        textAlign: TextAlign.center,
      ),
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            displayExportPathInfo(),
            const SizedBox(height: 12),
            SwitchListTile(
              title: Text(
                l10n.tr('导出后删除原文件', en: 'Delete source files after export'),
              ),
              value: deleteExport,
              onChanged: (value) {
                setState(() {
                  deleteExport = value;
                });
              },
            ),
            const SizedBox(height: 12),
            exportOption(
              _exportJpegs,
              l10n.tr('导出为文件夹', en: 'Export as folders') + proSuffix,
            ),
            const SizedBox(height: 10),
            exportOption(
              _exportPdf2,
              l10n.tr('导出为 PDF', en: 'Export as PDF') + proSuffix,
            ),
            const SizedBox(height: 10),
            exportOption(
              _exportEpub,
              l10n.tr('导出为 EPUB', en: 'Export as EPUB') + proSuffix,
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _pickPath() async {
    try {
      return Platform.isIOS
          ? await methods.iosGetDocumentDir()
          : await chooseFolder(context);
    } catch (e) {
      if (mounted) defaultToast(context, '$e');
      return null;
    }
  }

  Future<void> _runBatchExport({
    required Future<void> Function(String path, List<int> ids, bool delete)
    exporter,
  }) async {
    if (exporting) return;
    final l10n = context.l10n;
    final ids = List<int>.of(widget.idList);
    final delete = deleteExport;
    setState(() => exporting = true);
    try {
      if (!await ensureProAccess()) {
        if (mounted) {
          defaultToast(
            context,
            l10n.tr('请先发电后再使用', en: 'Please support first to use this feature'),
          );
        }
        return;
      }
      if (!mounted) return;
      final path = await _pickPath();
      debugPrient('path $path');
      if (path == null || !mounted) return;
      await exporter(path, ids, delete);
      exported = true;
    } catch (err) {
      e = err;
      exportFail = true;
    } finally {
      if (mounted) {
        setState(() {
          exporting = false;
        });
      }
    }
  }

  Future<void> _exportJpegs() {
    return _runBatchExport(
      exporter: (path, ids, delete) =>
          methods.export_jm_jpegs(ids, path, delete),
    );
  }

  Future<void> _exportPdf2() {
    return _runBatchExport(
      exporter: (path, ids, delete) async {
        for (var id in ids) {
          await methods.export_jm_pdf2(id, path, delete);
        }
      },
    );
  }

  Future<void> _exportEpub() {
    return _runBatchExport(
      exporter: (path, ids, delete) =>
          methods.export_jm_epub(ids, path, delete),
    );
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(
      child: buildScreen(context),
      context: context,
      canPop: !exporting,
    );
  }

  Widget buildScreen(BuildContext context) {
    return PopScope(
      canPop: !exporting,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            context.l10n.tr(
              '批量导出（含未完成）',
              en: 'Batch export (including unfinished downloads)',
            ),
          ),
        ),
        body: _body(),
      ),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && exporting) {
          defaultToast(
            context,
            context.l10n.tr('导出中，请稍候…', en: 'Exporting, please wait…'),
          );
        }
      },
    );
  }
}
