import 'package:flutter/foundation.dart';

import '../basic/methods.dart';
import 'bool_property.dart';

const _propertyName = 'quietReadingMode';
final _enabled = ValueNotifier<bool>(false);
Future<void>? _pendingSave;

ValueListenable<bool> get quietReadingMode => _enabled;

Future<void> initQuietReadingMode() async {
  _enabled.value = parseBoolPropertyValue(
    await methods.loadProperty(_propertyName),
    fallback: false,
  );
}

Future<void> setQuietReadingMode(bool enabled) {
  // A setting widget may be dismissed while saving. Keep writes ordered across
  // all widget instances so an older request cannot overwrite a newer choice.
  Future<void> persist() async {
    await methods.saveProperty(_propertyName, '$enabled');
    _enabled.value = enabled;
  }

  final previous = _pendingSave;
  final save = previous == null ? persist() : previous.then((_) => persist());
  // Preserve the caller's failure while allowing later queued saves to run.
  // Clear only our tail: a newer request may already have extended the queue.
  late final Future<void> settled;
  void clearIfDrained() {
    if (identical(_pendingSave, settled)) _pendingSave = null;
  }

  settled = save.then(
    (_) => clearIfDrained(),
    onError: (Object _) => clearIfDrained(),
  );
  _pendingSave = settled;
  return save;
}
