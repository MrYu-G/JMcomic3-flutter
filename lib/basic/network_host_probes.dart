import 'dart:collection';

import 'package:flutter/foundation.dart';

typedef NetworkHostProbe = ValueNotifier<Future<int>?>;

class NetworkHostProbes {
  NetworkHostProbes(this._request);

  final Future<int> Function(String) _request;
  final _results = <String, NetworkHostProbe>{};
  final _pending = Queue<(String, NetworkHostProbe)>();
  int _active = 0;
  bool _closed = false;

  NetworkHostProbe operator [](String host) => _results[host.toLowerCase()]!;

  void add(Iterable<String> hosts) {
    for (final host in hosts) {
      _results.putIfAbsent(host.toLowerCase(), () {
        final probe = NetworkHostProbe(null);
        if (!_closed) _pending.add((host, probe));
        return probe;
      });
    }
    _startPending();
  }

  void _startPending() {
    // 两个分组共用同一线路的结果，每个弹窗最多同时测速三条。
    while (_active < 3 && _pending.isNotEmpty) {
      final (host, probe) = _pending.removeFirst();
      _active++;
      final result = Future<int>.sync(() => _request(host));
      probe.value = result;
      result.then<void>((_) => _finish(), onError: (Object _) => _finish());
    }
  }

  void _finish() {
    _active--;
    if (!_closed) _startPending();
  }

  void stop() {
    _closed = true;
    _pending.clear();
  }

  void dispose() {
    stop();
    for (final probe in _results.values) {
      probe.dispose();
    }
  }
}
