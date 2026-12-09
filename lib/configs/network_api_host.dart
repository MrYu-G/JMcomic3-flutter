import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';

import 'network_host.dart';

String _apiHost = "";
List<String> _apiList = const [];

Future<void> initApiHost() async {
  _apiList = const [];
  final rawLoaded = await methods.loadApiHost();
  _apiHost = normalizeApiHostCandidate(rawLoaded);
  try {
    mergeApiHostCandidates(await methods.loadApiHostList());
  } catch (e) {
    debugPrient("initApiHost loadApiHostList failed: $e");
  }
  mergeApiHostCandidates([_apiHost]);
  if (rawLoaded.trim() != _apiHost) {
    await methods.saveApiHost(_apiHost);
  }
}

String get currentApiHostName => _apiHost;

/// Immutable candidate snapshot; merges replace the list.
List<String> get apiHostCandidates => _apiList;

/// API 分流地址只接受 host[:port] 形态，设置页和旧缓存可能传入完整 URL。
String normalizeApiHostCandidate(Object? raw, {String fallback = ""}) {
  return normalizeNetworkHostCandidate(raw, fallback: fallback);
}

void mergeApiHostCandidates(Iterable<String> items) {
  _apiList = mergeNetworkHostLists(_apiList, items);
}

Future<void> saveApiHost(String value) async {
  final host = normalizeApiHostCandidate(value, fallback: _apiHost);
  await methods.saveApiHost(host);
  _apiHost = host;
  mergeApiHostCandidates([host]);
}
