import 'package:event/event.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/screens/components/feedback.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'daily_sign_state.dart';

export 'daily_sign_state.dart' show DailySignStatus;

final _dailySignState = DailySignState();
int? get _currentUid => hasJwtAccess ? selfInfo.uid : null;

DailySignStatus get dailySignStatus {
  _dailySignState.synchronize(_currentUid);
  return _dailySignState.status;
}

set dailySignStatus(DailySignStatus status) {
  _dailySignState.replaceStatus(_currentUid, status);
}

final dailySignEvent = Event();

void refreshDailySignScope() {
  if (_dailySignState.synchronize(_currentUid)) dailySignEvent.broadcast();
}

String dailySignStatusLabel(BuildContext context) {
  switch (dailySignStatus) {
    case DailySignStatus.checking:
      return context.l10n.tr("检测中...", en: "Checking...");
    case DailySignStatus.signed:
      return context.l10n.tr("已签到", en: "Signed in");
    case DailySignStatus.error:
      return context.l10n.tr("签到失败", en: "Sign-in failed");
    case DailySignStatus.unchecked:
      return context.l10n.tr("未检测签到", en: "Not checked");
  }
}

Future<void> checkDailySignStatus(
  BuildContext context, {
  bool toast = false,
}) async {
  refreshDailySignScope();
  final uid = _currentUid;
  if (uid == null || !context.mounted) return;
  final l10n = context.l10n;
  final attempt = _dailySignState.begin(uid, force: toast);
  if (attempt == null) return;
  dailySignEvent.broadcast();
  try {
    final msg = await methods.daily(uid);
    final accepted = _dailySignState.complete(
      attempt,
      _currentUid,
      DailySignStatus.signed,
    );
    dailySignEvent.broadcast();
    if (accepted && toast && context.mounted) {
      defaultToast(
        context,
        msg.isNotEmpty ? msg : l10n.tr("已签到", en: "Signed in"),
      );
    }
  } catch (e, st) {
    debugPrient("$e\n$st");
    final accepted = _dailySignState.complete(
      attempt,
      _currentUid,
      DailySignStatus.error,
    );
    dailySignEvent.broadcast();
    if (accepted && toast && context.mounted) {
      defaultToast(context, "$e");
    }
  }
}
