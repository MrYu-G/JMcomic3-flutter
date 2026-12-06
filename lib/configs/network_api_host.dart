import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/configs/network_host.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/dialogs.dart';
import 'package:jmcomic3/screens/components/feedback.dart';
import 'package:jmcomic3/screens/components/network_host_dialog.dart';

String _apiHost = "";
List<String> _apiList = [];

Future<void> initApiHost() async {
  _apiList = [];
  final rawLoaded = await methods.loadApiHost();
  _apiHost = normalizeApiHostCandidate(rawLoaded);
  try {
    _mergeApiList(await methods.loadApiHostList());
  } catch (e) {
    debugPrient("initApiHost loadApiHostList failed: $e");
  }
  _mergeApiList([_apiHost]);
  if (rawLoaded.trim() != _apiHost) {
    await methods.saveApiHost(_apiHost);
  }
}

String get currentApiHostName => (_apiHost);

/// API 分流地址只接受 host[:port] 形态，设置页和旧缓存可能传入完整 URL。
String normalizeApiHostCandidate(Object? raw, {String fallback = ""}) {
  return normalizeNetworkHostCandidate(raw, fallback: fallback);
}

void _mergeApiList(Iterable<String> items) {
  _apiList = mergeNetworkHostLists(_apiList, items);
}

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
  late List<String> _hosts = _apiList;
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
      _mergeApiList(latest);
      _mergeApiList([_apiHost]);
      _hosts = _apiList;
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
        ApiOptionRow(host, probe: widget.probes[host], key: Key('API:$host')),
    ],
  );
}

Future<String?> _manualInputApiHost(BuildContext context) =>
    displayTextInputDialog(
      context,
      title: context.l10n.tr("API 地址", en: "API address"),
      src: _apiHost,
      hint: "www.example.com",
      presentation: TextInputDialogPresentation.compact,
    );

class ApiOptionRow extends StatelessWidget {
  const ApiOptionRow(this.value, {required this.probe, super.key});

  final String value;
  final NetworkHostProbe probe;

  @override
  Widget build(BuildContext context) => NetworkHostOption(
    host: value,
    selected: value.toLowerCase() == _apiHost.toLowerCase(),
    probe: probe,
    onTap: () => Navigator.of(context).pop(value),
  );
}

Future chooseApiHost(BuildContext context) async {
  final choose = await chooseApiDialog(context);
  if (choose != null) {
    _apiHost = normalizeApiHostCandidate(choose, fallback: _apiHost);
    await methods.saveApiHost(_apiHost);
    _mergeApiList([_apiHost]);
  }
}

Widget apiHostSetting() {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        onTap: () async {
          await chooseApiHost(context);
          setState(() {});
        },
        title: Text(context.l10n.tr("API分流", en: "API routing")),
        subtitle: Text(_apiHost),
      );
    },
  );
}
