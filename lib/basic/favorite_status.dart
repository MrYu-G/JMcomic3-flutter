import 'dart:async';

import 'package:flutter/foundation.dart';

import 'entities.dart';

typedef FavoriteStatusToken = ({int account, int revision});

/// Account-scoped display state, independent of cover/image requests.
class FavoriteStatus extends ChangeNotifier {
  FavoriteStatus({required this.loadPage});

  final Future<Favorite> Function(int page) loadPage;
  final Map<int, bool> _known = {};
  final Map<int, int> _changedAt = {};
  final Map<int, int> _mutatedAt = {};
  int _snapshotRevision = 0;
  int _account = 0;
  int _revision = 0;
  int _loadGeneration = 0;
  Future<void>? _pending;
  bool _complete = false;
  bool enabled = false;
  bool signedIn = false;
  bool loading = false;
  Object? error;

  FavoriteStatusToken get token => (account: _account, revision: _revision);

  bool? status(int id) =>
      signedIn ? _known[id] ?? (_complete ? false : null) : null;

  bool isBadgeVisible(int id) => enabled && status(id) == true;

  void setEnabled(bool value) {
    if (enabled == value) {
      if (value && signedIn && !_complete) {
        unawaited(refresh());
      }
      return;
    }
    enabled = value;
    if (!value) {
      _stopLoading();
    }
    notifyListeners();
    if (value && signedIn && !_complete) {
      unawaited(refresh());
    }
  }

  /// Invalidate old requests before signing in, not only after signing out.
  void resetAccount({bool signedIn = false}) {
    _account++;
    _stopLoading();
    this.signedIn = signedIn;
    _known.clear();
    _changedAt.clear();
    _mutatedAt.clear();
    _snapshotRevision = 0;
    _complete = false;
    error = null;
    notifyListeners();
    if (enabled && signedIn) {
      unawaited(refresh());
    }
  }

  void _stopLoading() {
    _loadGeneration++;
    _pending = null;
    loading = false;
  }

  bool _canObserve(FavoriteStatusToken request) =>
      signedIn &&
      request.account == _account &&
      request.revision >= _snapshotRevision;

  bool _recordObservation(int id, bool value, FavoriteStatusToken request) {
    if ((_changedAt[id] ?? 0) > request.revision) {
      return false;
    }
    final changed = _known[id] != value;
    _known[id] = value;
    _changedAt[id] = ++_revision;
    return changed;
  }

  /// A late page/detail response must not undo a newer favorite operation.
  void observe(int id, bool value, FavoriteStatusToken request) {
    if (!_canObserve(request)) {
      return;
    }
    if (_recordObservation(id, value, request)) {
      notifyListeners();
    }
  }

  /// Coordinates catalog list responses (`comics`, `comic_search`,
  /// `week_filter`) with local favorite state. Confirmed `true` entries update
  /// immediately; `false` entries only update when the response carries live
  /// positive favorite flags so endpoints/backends that default omitted fields
  /// to `false` never clear local favorites.
  void observeList(Iterable<ComicSimple> items, FavoriteStatusToken request) {
    if (!_canObserve(request)) {
      return;
    }
    final hasPositive = items.any((item) => item.isFavorite == true);
    var changed = false;
    for (final item in items) {
      final value = item.isFavorite;
      if (value == null || (!value && !hasPositive)) {
        continue;
      }
      if (_recordObservation(item.id, value, request)) {
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  void observeFavorites(
    Iterable<ComicBasic> items,
    FavoriteStatusToken request,
  ) {
    if (!_canObserve(request)) {
      return;
    }
    var changed = false;
    for (final item in items) {
      if (_recordObservation(item.id, true, request)) {
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// A successful account operation outranks observations completing while
  /// it was in flight, but never crosses into another account.
  void commitMutation(int id, bool value, FavoriteStatusToken request) {
    if (!signedIn ||
        request.account != _account ||
        (_mutatedAt[id] ?? 0) > request.revision) {
      return;
    }
    final changed = _known[id] != value;
    _known[id] = value;
    _mutatedAt[id] = _changedAt[id] = ++_revision;
    if (changed) {
      notifyListeners();
    }
  }

  Future<void> refresh() {
    if (!enabled || !signedIn) {
      return Future.value();
    }
    if (_pending != null) {
      return _pending!;
    }
    final generation = ++_loadGeneration;
    final request = token;
    loading = true;
    error = null;
    notifyListeners();
    return _pending = _load(generation, request);
  }

  Future<void> _load(int generation, FavoriteStatusToken request) async {
    final ids = <int>{};
    try {
      final first = await loadPage(1);
      if (generation != _loadGeneration) {
        return;
      }
      ids.addAll(first.list.map((comic) => comic.id));
      // The existing favorites contract has no fixed page_size; count varies
      // by response. Keep the first batch's capacity, including through sparse pages.
      final capacity = first.list.length;
      if (first.total > 0 && capacity <= 0) {
        throw const FormatException('Missing favorites page capacity');
      }
      final pages = first.total == 0 ? 1 : (first.total / capacity).ceil();
      _observeLoadedPage(first, request);
      for (var page = 2; page <= pages; page++) {
        final response = await loadPage(page);
        if (generation != _loadGeneration) {
          return;
        }
        ids.addAll(response.list.map((comic) => comic.id));
        _observeLoadedPage(response, request);
      }
      // Changes arriving during the scan (including removals) win over it.
      final newer = {
        for (final entry in _known.entries)
          if ((_mutatedAt[entry.key] ?? 0) > request.revision)
            entry.key: entry.value,
      };
      _known
        ..clear()
        ..addEntries(ids.map((id) => MapEntry(id, true)))
        ..addAll(newer);
      _complete = true;
      _snapshotRevision = ++_revision;
    } catch (failure) {
      if (generation != _loadGeneration) {
        return;
      }
      // Keep confirmed observations; the settings tile owns error/retry UX.
      error = failure;
    } finally {
      if (generation == _loadGeneration) {
        loading = false;
        _pending = null;
        notifyListeners();
      }
    }
  }

  void _observeLoadedPage(Favorite page, FavoriteStatusToken request) {
    var changed = false;
    for (final comic in page.list) {
      if ((_mutatedAt[comic.id] ?? 0) <= request.revision) {
        if (_known[comic.id] != true) {
          changed = true;
        }
        _known[comic.id] = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }
}
