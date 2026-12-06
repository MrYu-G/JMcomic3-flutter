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
///
/// 前端先做一次归一化，可避免手动输入 `https://host/path` 后当前会话显示/测速
/// 仍使用完整 URL；后端保存路径会再次清洗，形成双层防护。
String normalizeApiHostCandidate(Object? raw, {String fallback = ""}) {
  return normalizeNetworkHostCandidate(raw, fallback: fallback);
}

void _mergeApiList(Iterable<String> items) {
  _apiList = mergeNetworkHostLists(_apiList, items);
}

Future<T?> chooseApiDialog<T>(BuildContext buildContext) async {
  var refreshing = false;
  return await showDialog<T>(
    context: buildContext,
    builder: (BuildContext context) {
      return StatefulBuilder(
        builder:
            (BuildContext context, void Function(void Function()) setState) {
              return NetworkHostDialog(
                title: context.l10n.tr('API 分流', en: 'API routing'),
                onManualInput: () async {
                  final host = await _manualInputApiHost(context);
                  if (host != null && context.mounted) {
                    Navigator.of(context).pop(host);
                  }
                },
                refreshAction: TextButton.icon(
                  onPressed: refreshing
                      ? null
                      : () async {
                          setState(() => refreshing = true);
                          try {
                            final latest = await methods.refreshApiHostList();
                            _mergeApiList(latest);
                            _mergeApiList([_apiHost]);
                            if (!context.mounted) {
                              return;
                            }
                            defaultToast(
                              context,
                              context.l10n.tr(
                                "分流列表已更新",
                                en: "Routing list updated",
                              ),
                            );
                          } catch (e) {
                            debugPrient("refreshApiHostList failed: $e");
                            if (!context.mounted) {
                              return;
                            }
                            defaultToast(
                              context,
                              context.l10n.tr("拉取失败", en: "Refresh failed"),
                            );
                          } finally {
                            if (context.mounted) {
                              setState(() => refreshing = false);
                            }
                          }
                        },
                  icon: refreshing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 18),
                  label: Text(
                    refreshing
                        ? context.l10n.tr("拉取中…", en: "Refreshing…")
                        : context.l10n.tr("刷新列表", en: "Refresh list"),
                  ),
                ),
                children: [
                  ..._apiList.map((e) => ApiOptionRow(e, key: Key("API:$e"))),
                ],
              );
            },
      );
    },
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

class ApiOptionRow extends StatefulWidget {
  final String value;

  const ApiOptionRow(this.value, {super.key});

  @override
  State<StatefulWidget> createState() => _ApiOptionRowState();
}

class _ApiOptionRowState extends State<ApiOptionRow> {
  late final NetworkHostProbe _probe;

  @override
  void initState() {
    super.initState();
    _probe = NetworkHostProbe(() => methods.ping(widget.value));
  }

  @override
  void dispose() {
    _probe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NetworkHostOption(
      host: widget.value,
      selected: widget.value.toLowerCase() == _apiHost.toLowerCase(),
      probe: _probe,
      onTap: () => Navigator.of(context).pop(widget.value),
    );
  }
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
