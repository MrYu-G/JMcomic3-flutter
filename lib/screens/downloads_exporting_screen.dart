import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'package:jmcomic3/screens/components/dialogs.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

import '../configs/export_path.dart';
import '../configs/export_rename.dart';
import '../configs/is_pro.dart';
import 'components/content_loading.dart';
import 'components/right_click_pop.dart';

class DownloadsExportingScreen extends StatefulWidget {
  final List<int> idList;

  const DownloadsExportingScreen({Key? key, required this.idList})
    : super(key: key);

  @override
  State<StatefulWidget> createState() => _DownloadsExportingScreenState();
}

class _DownloadsExportingScreenState extends State<DownloadsExportingScreen> {
  bool exporting = false;
  bool exported = false;
  bool exportFail = false;
  dynamic e;
  String exportMessage = '';
  var deleteExport = false;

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
                l10n.tr('导出后删除下载的漫画', en: 'Delete downloads after export'),
              ),
              value: deleteExport,
              onChanged: (value) {
                setState(() {
                  deleteExport = value;
                });
              },
            ),
            const SizedBox(height: 12),
            _buildButtonInner(
              _exportJmis,
              l10n.tr('分别导出 JMI', en: 'Export JMI separately') + proSuffix,
            ),
            const SizedBox(height: 10),
            _buildButtonInner(
              _exportZips,
              l10n.tr('分别导出 JM.ZIP', en: 'Export JM.ZIP separately') +
                  proSuffix,
            ),
            const SizedBox(height: 10),
            _buildButtonInner(
              _exportJpegZips,
              l10n.tr('分别导出 JPEGS.ZIP', en: 'Export JPEGS.ZIP separately') +
                  proSuffix,
            ),
            const SizedBox(height: 10),
            _buildButtonInner(
              _exportCbzsZips,
              l10n.tr('分别导出 CBZ', en: 'Export CBZ separately') + proSuffix,
            ),
            const SizedBox(height: 10),
            _buildButtonInner(
              _exportPdf,
              l10n.tr('分别导出 PDF', en: 'Export PDF separately') + proSuffix,
            ),
            const SizedBox(height: 10),
            _buildButtonInner(
              _exportEpubs,
              l10n.tr('分别导出 EPUB', en: 'Export EPUB separately') + proSuffix,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildButtonInner(VoidCallback? onPressed, String text) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: onPressed,
      child: Text(text, textAlign: TextAlign.center),
    );
  }

  Future<void> _runSingleExport({
    required String confirmContent,
    required bool allowRename,
    required Future<void> Function(
      int id,
      String path,
      String? rename,
      bool delete,
    )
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
      if (Platform.isMacOS) {
        await chooseEx(context);
        if (!mounted) return;
      }
      if (!await confirmDialog(
            context,
            l10n.tr('导出确认', en: 'Export confirmation'),
            confirmContent + showExportPath(context),
          ) ||
          !mounted) {
        return;
      }
      final path = await attachExportPath(context);
      if (!mounted) return;
      for (var value in ids) {
        final ab = await methods.downloadById(value);
        final albumName = ab?.album.name ?? '';
        if (!mounted) {
          return;
        }
        setState(() {
          exportMessage = '${l10n.tr('正在导出', en: 'Exporting')}: $albumName';
        });
        String? rename;
        if (allowRename && currentExportRename()) {
          rename = await displayTextInputDialog(
            context,
            title: l10n.tr('导出重命名', en: 'Export rename'),
            src: albumName,
          );
          if (!mounted) return;
        }
        await exporter(value, path, rename, delete);
      }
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

  Future<void> _exportJmis() {
    return _runSingleExport(
      confirmContent: context.l10n.tr(
        '将所选漫画分别导出为 JMI',
        en: 'Export selected comics as JMI',
      ),
      allowRename: true,
      exporter: (id, path, rename, delete) =>
          methods.export_jm_jmi_single(id, path, rename, delete),
    );
  }

  Future<void> _exportPdf() {
    return _runSingleExport(
      confirmContent: context.l10n.tr(
        '将所选漫画分别导出为 PDF',
        en: 'Export selected comics as PDF',
      ),
      allowRename: false,
      exporter: (id, path, _, delete) =>
          methods.export_jm_pdf(id, path, delete),
    );
  }

  Future<void> _exportCbzsZips() {
    return _runSingleExport(
      confirmContent: context.l10n.tr(
        '将所选漫画分别导出为 CBZ (ZIP)',
        en: 'Export selected comics as CBZ (ZIP)',
      ),
      allowRename: true,
      exporter: (id, path, rename, delete) =>
          methods.export_cbzs_zip_single(id, path, rename, delete),
    );
  }

  Future<void> _exportZips() {
    return _runSingleExport(
      confirmContent: context.l10n.tr(
        '将所选漫画分别导出为 JM.ZIP',
        en: 'Export selected comics as JM.ZIP',
      ),
      allowRename: true,
      exporter: (id, path, rename, delete) =>
          methods.export_jm_zip_single(id, path, rename, delete),
    );
  }

  Future<void> _exportJpegZips() {
    return _runSingleExport(
      confirmContent: context.l10n.tr(
        '将所选漫画分别导出为 JPEGS.ZIP',
        en: 'Export selected comics as JPEGS.ZIP',
      ),
      allowRename: true,
      exporter: (id, path, rename, delete) =>
          methods.export_jm_jpegs_zip_single(id, path, rename, delete),
    );
  }

  Future<void> _exportEpubs() {
    return _runSingleExport(
      confirmContent: context.l10n.tr(
        '将所选漫画分别导出为 EPUB',
        en: 'Export selected comics as EPUB',
      ),
      allowRename: true,
      exporter: (id, path, rename, delete) =>
          methods.export_jm_epub_single(id, path, rename, delete),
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
          title: Text(context.l10n.tr('批量导出', en: 'Batch export')),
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
