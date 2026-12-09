import 'package:jmcomic3/basic/methods.dart';

import 'network_host.dart';

String _cdnHost = '';
List<String> _cdnList = const [];

String get currentCdnHostName => _cdnHost;

/// Immutable candidate snapshot; merges replace the list.
List<String> get cdnHostCandidates => _cdnList;

Future<void> initCdnHost() async {
  _cdnList = const [];
  final rawLoaded = await methods.loadCdnHost();
  _cdnHost = normalizeNetworkHostCandidate(rawLoaded);
  mergeCdnHostCandidates([_cdnHost]);
  if (rawLoaded.trim() != _cdnHost) {
    await methods.saveCdnHost(_cdnHost);
  }
}

Future<void> saveCdnHost(String value) async {
  final host = normalizeNetworkHostCandidate(value, fallback: _cdnHost);
  await methods.saveCdnHost(host);
  _cdnHost = host;
  mergeCdnHostCandidates([host]);
}

void mergeCdnHostCandidates(Iterable<String> items) {
  _cdnList = mergeNetworkHostLists(_cdnList, items);
}
