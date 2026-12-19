import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/basic/network_host_probes.dart';
import 'package:jmcomic3/configs/network_api_host.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'dialogs.dart';
import 'feedback.dart';
import 'network_host_dialog.dart';

Future<T?> chooseApiDialog<T>(BuildContext context) {
  final probes = NetworkHostProbes(methods.ping);
  return showDialog<T>(
    context: context,
    builder: (_) => _ApiHostDialog(probes: probes),
  ).whenComplete(probes.stop);
}

class _ApiHostDialog extends StatefulWidget {
  const _ApiHostDialog({required this.probes});

  final NetworkHostProbes probes;

  @override
  State<_ApiHostDialog> createState() => _ApiHostDialogState();
}

class _ApiHostDialogState extends State<_ApiHostDialog> {
  late List<String> _hosts = apiHostCandidates;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    widget.probes.add(_hosts);
  }

  @override
  void dispose() {
    widget.probes.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      final latest = await methods.refreshApiHostList();
      if (!mounted) return;
      mergeApiHostCandidates(latest);
      mergeApiHostCandidates([currentApiHostName]);
      _hosts = apiHostCandidates;
      widget.probes.add(_hosts);
      defaultToast(
        context,
        context.l10n.tr('分流列表已更新', en: 'Routing list updated'),
      );
    } catch (error) {
      debugPrient('refreshApiHostList failed: $error');
      if (mounted) {
        defaultToast(context, context.l10n.tr('拉取失败', en: 'Refresh failed'));
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) => NetworkHostDialog(
    title: context.l10n.tr('API 分流', en: 'API routing'),
    onManualInput: () async {
      final host = await _manualInputApiHost(context);
      if (host != null && context.mounted) Navigator.of(context).pop(host);
    },
    refreshAction: IconButton(
      tooltip: _refreshing
          ? context.l10n.tr('拉取中…', en: 'Refreshing…')
          : context.l10n.tr('刷新列表', en: 'Refresh list'),
      onPressed: _refreshing ? null : _refresh,
      icon: _refreshing
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh_rounded, size: 21),
    ),
    children: [
      for (final host in _hosts)
        NetworkHostOption(
          key: Key('API:$host'),
          host: host,
          selected: host.toLowerCase() == currentApiHostName.toLowerCase(),
          probe: widget.probes[host],
          onTap: () => Navigator.of(context).pop(host),
        ),
    ],
  );
}

Future<String?> _manualInputApiHost(BuildContext context) =>
    displayTextInputDialog(
      context,
      title: context.l10n.tr("API 地址", en: "API address"),
      src: currentApiHostName,
      hint: "www.example.com",
      presentation: TextInputDialogPresentation.compact,
    );

Future<void> chooseApiHost(BuildContext context) async {
  final choose = await chooseApiDialog<String>(context);
  if (choose == null || !context.mounted) return;
  try {
    await saveApiHost(choose);
  } catch (error) {
    if (!context.mounted) return;
    defaultToast(
      context,
      context.l10n.tr('保存线路失败，请重试', en: 'Could not save route. Retry.'),
    );
  }
}

Widget apiHostSetting() {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        onTap: () async {
          await chooseApiHost(context);
          if (context.mounted) setState(() {});
        },
        title: Text(context.l10n.tr("API 分流", en: "API routing")),
        subtitle: Text(currentApiHostName),
      );
    },
  );
}
