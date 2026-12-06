import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/cdn_host_options.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/network_host.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/dialogs.dart';
import 'package:jmcomic3/screens/components/network_host_dialog.dart';

String _cdnHost = '';
List<String> _cdnList = [];

String get currentCdnHostName => _cdnHost;

Future<void> initCdnHost() async {
  _cdnList = [];
  final rawLoaded = await methods.loadCdnHost();
  _cdnHost = normalizeNetworkHostCandidate(rawLoaded);
  _mergeCdnList([_cdnHost]);
  if (rawLoaded.trim() != _cdnHost) {
    await methods.saveCdnHost(_cdnHost);
  }
}

Future chooseCdnHost(BuildContext context) async {
  final choose = await chooseCdnDialog(context);
  if (choose != null) {
    _cdnHost = normalizeNetworkHostCandidate(choose, fallback: _cdnHost);
    await methods.saveCdnHost(_cdnHost);
    _mergeCdnList([_cdnHost]);
  }
}

void _mergeCdnList(Iterable<String> items) {
  _cdnList = mergeNetworkHostLists(_cdnList, items);
}

Widget cdnHostSetting() {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        onTap: () async {
          await chooseCdnHost(context);
          setState(() {});
        },
        title: Text(context.l10n.tr('图片分流', en: 'Image routing')),
        subtitle: Text(_cdnHost),
      );
    },
  );
}

Future<T?> chooseCdnDialog<T>(BuildContext context) =>
    showDialog<T>(context: context, builder: (_) => const _CdnHostDialog());

class _CdnHostDialog extends StatefulWidget {
  const _CdnHostDialog();

  @override
  State<_CdnHostDialog> createState() => _CdnHostDialogState();
}

class _CdnHostDialogState extends State<_CdnHostDialog> {
  final _probes = <String, NetworkHostProbe>{};
  CdnHostOptions? _options;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loading = true;
      _failed = false;
      // 每次查询重新确认来源，旧候选仍可选择，但不沿用旧 API 的来源标记。
      _options = null;
    });
    try {
      final options = await methods.loadCdnHostOptions();
      if (!mounted) return;
      setState(() {
        _mergeCdnList(options.hosts);
        _mergeCdnList([options.imageHost, _cdnHost]);
        _options = options;
      });
    } catch (error) {
      debugPrient('loadCdnHostOptions failed: $error');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final probe in _probes.values) {
      probe.dispose();
    }
    super.dispose();
  }

  Widget _option(String host, {bool currentApi = false}) {
    final probe = _probes.putIfAbsent(
      host.toLowerCase(),
      () => NetworkHostProbe(() => methods.pingCdn(host)),
    );
    return CdnOptionRow(
      host,
      probe: probe,
      key: Key(currentApi ? 'CDN:current-api:$host' : 'CDN:$host'),
    );
  }

  Widget _section(String title, {String? detail}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          if (detail != null && detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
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
          src: _cdnHost,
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
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(context.l10n.tr('获取中…', en: 'Loading…'))),
              ],
            ),
          )
        else if (_failed)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.tr(
                    '获取失败，可使用下方分流',
                    en: 'Could not load. Saved routes are available below.',
                  ),
                ),
                TextButton.icon(
                  onPressed: _loadOptions,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(context.l10n.tr('重试', en: 'Retry')),
                ),
              ],
            ),
          )
        else if (imageHost.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
            child: Text(
              context.l10n.tr('暂未获取图片分流', en: 'No image route available'),
            ),
          )
        else
          _option(imageHost, currentApi: true),
        _section(context.l10n.tr('全部分流', en: 'All routes')),
        ..._cdnList.map(_option),
      ],
    );
  }
}

class CdnOptionRow extends StatelessWidget {
  const CdnOptionRow(this.value, {required this.probe, super.key});

  final String value;
  final NetworkHostProbe probe;

  @override
  Widget build(BuildContext context) => NetworkHostOption(
    host: value,
    selected: value.toLowerCase() == _cdnHost.toLowerCase(),
    probe: probe,
    onTap: () => Navigator.of(context).pop(value),
  );
}
