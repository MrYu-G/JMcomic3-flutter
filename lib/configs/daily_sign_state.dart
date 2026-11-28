enum DailySignStatus { unchecked, checking, signed, error }

/// A daily result belongs to one account and one local calendar day.
class DailySignState {
  DailySignState({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  DailySignStatus _status = DailySignStatus.unchecked;
  int? _uid;
  DateTime? _day;
  DateTime? _lastCheckAt;
  int _generation = 0;

  DailySignStatus get status => _status;

  bool synchronize(int? uid) {
    final now = _now();
    final day = DateTime(now.year, now.month, now.day);
    if (_uid == uid && _day == day) return false;
    _uid = uid;
    _day = day;
    _lastCheckAt = null;
    _status = DailySignStatus.unchecked;
    _generation++;
    return true;
  }

  void replaceStatus(int? uid, DailySignStatus status) {
    synchronize(uid);
    _status = status;
    _lastCheckAt = null;
    _generation++;
  }

  int? begin(int uid, {bool force = false}) {
    synchronize(uid);
    if (_status == DailySignStatus.checking) return null;
    if (!force &&
        (_status == DailySignStatus.signed ||
            (_lastCheckAt != null &&
                _now().difference(_lastCheckAt!) <
                    const Duration(minutes: 5)))) {
      return null;
    }
    _status = DailySignStatus.checking;
    return ++_generation;
  }

  bool complete(int attempt, int? currentUid, DailySignStatus result) {
    synchronize(currentUid);
    if (attempt != _generation || _status != DailySignStatus.checking) {
      return false;
    }
    _status = result;
    _lastCheckAt = _now();
    return true;
  }
}
