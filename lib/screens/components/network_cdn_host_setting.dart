import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/cdn_host_options.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/basic/network_host_probes.dart';
import 'package:jmcomic3/configs/network_cdn_host.dart';
import 'package:jmcomic3/configs/network_host.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'dialogs.dart';
import 'feedback.dart';
import 'network_host_dialog.dart';

Future<void> chooseCdnHost(BuildContext context) async {
  final choose = await chooseCdnDialog<String>(context);
  if (choose == null || !context.mounted) return;
  try {
    await saveCdnHost(choose);
  } catch (error) {
    if (!context.mounted) return;
    defaultToast(
      context,
      context.l10n.tr('保存线路失败，请重试', en: 'Could not save route. Retry.'),
    );
  }
}

Widget cdnHostSetting() {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        onTap: () async {
          await chooseCdnHost(context);
          if (context.mounted) setState(() {});
        },
        title: Text(context.l10n.tr('图片分流', en: 'Image routing')),
        subtitle: Text(currentCdnHostName),
      );
    },
  );
}

Future<T?> chooseCdnDialog<T>(BuildContext context) {
  final probes = NetworkHostProbes(methods.pingCdn);
  return showDialog<T>(
    context: context,
    builder: (_) => _CdnHostDialog(probes: probes),
  ).whenComplete(probes.stop);
}

class _CdnHostDialog extends StatefulWidget {
  const _CdnHostDialog({required this.probes});

  final NetworkHostProbes probes;

  @override
  State<_CdnHostDialog> createState() => _CdnHostDialogState();
}

class _CdnHostDialogState extends State<_CdnHostDialog> {
  late List<String> _hosts = cdnHostCandidates;
  CdnHostOptions? _options;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.probes.add(_hosts);
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loading = true;
      _failed = false;
      // 刷新时保留原有候选，但不沿用旧 API 的来源标记。
      _options = null;
    });
    try {
      final options = await methods.loadCdnHostOptions();
      if (!mounted) return;
      mergeCdnHostCandidates(options.hosts);
      mergeCdnHostCandidates([options.imageHost, currentCdnHostName]);
      _hosts = cdnHostCandidates;
      widget.probes.add(_hosts);
      _options = options;
    } catch (error) {
      debugPrient('loadCdnHostOptions failed: $error');
      _failed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    widget.probes.dispose();
    super.dispose();
  }

  Widget _option(String host, {bool currentApi = false}) => NetworkHostOption(
    key: Key(currentApi ? 'CDN:current-api:$host' : 'CDN:$host'),
    host: host,
    selected: host.toLowerCase() == currentCdnHostName.toLowerCase(),
    probe: widget.probes[host],
    onTap: () => Navigator.of(context).pop(host),
  );

  Widget _section(String title, {String? detail}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelLarge),
          if (detail != null && detail.isNotEmpty) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Tooltip(
                message: detail,
                excludeFromSemantics: true,
                child: Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final imageHost = normalizeNetworkHostCandidate(_options?.imageHost);
    return NetworkHostDialog(
      title: context.l10n.tr('图片分流', en: 'Image routing'),
      onManualInput: () async {
        final host = await displayTextInputDialog(
          context,
          title: context.l10n.tr('图片地址', en: 'Image address'),
          src: currentCdnHostName,
          hint: 'www.example.com',
          presentation: TextInputDialogPresentation.compact,
        );
        if (host != null && context.mounted) Navigator.of(context).pop(host);
      },
      children: [
        _section(
          context.l10n.tr('当前 API', en: 'Current API'),
          detail: _options?.apiHost,
        ),
        if (_loading)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 3, 8, 6),
            child: Row(
              children: [
                const SizedBox.square(
                  dimension: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(context.l10n.tr('获取中…', en: 'Loading…')),
              ],
            ),
          )
        else if (_failed)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.tr(
                      '获取失败，可使用下方分流',
                      en: 'Could not load. Saved routes are available below.',
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _loadOptions,
                  child: Text(context.l10n.tr('重试', en: 'Retry')),
                ),
              ],
            ),
          )
        else if (imageHost.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 3, 8, 6),
            child: Text(
              context.l10n.tr('暂未获取图片分流', en: 'No image route available'),
            ),
          )
        else
          _option(imageHost, currentApi: true),
        const Divider(height: 9, indent: 8, endIndent: 8),
        _section(context.l10n.tr('全部分流', en: 'All routes')),
        ..._hosts.map(_option),
      ],
    );
  }
}
