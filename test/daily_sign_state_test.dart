import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/daily_sign_state.dart';

void main() {
  late DateTime now;
  late DailySignState state;

  setUp(() {
    now = DateTime(2026, 11, 29, 23, 59);
    state = DailySignState(now: () => now);
  });

  test('signed status belongs to the current account and local day', () {
    final attempt = state.begin(42)!;
    expect(state.complete(attempt, 42, DailySignStatus.signed), isTrue);
    expect(state.begin(42), isNull);
    now = DateTime(2026, 11, 30);
    expect(state.synchronize(42), isTrue);
    expect(state.status, DailySignStatus.unchecked);
    expect(state.begin(42), isNotNull);
  });

  test('an account switch resets a completed result', () {
    final attempt = state.begin(42)!;
    state.complete(attempt, 42, DailySignStatus.signed);
    expect(state.synchronize(43), isTrue);
    expect(state.status, DailySignStatus.unchecked);
  });

  test('old account completion cannot replace new account progress', () {
    final oldAttempt = state.begin(42)!;
    final newAttempt = state.begin(43)!;
    expect(state.complete(oldAttempt, 43, DailySignStatus.signed), isFalse);
    expect(state.status, DailySignStatus.checking);
    expect(state.complete(newAttempt, 43, DailySignStatus.error), isTrue);
    expect(state.status, DailySignStatus.error);
  });

  test(
    'logout invalidates the old attempt even if the same account returns',
    () {
      final oldAttempt = state.begin(42)!;
      state.synchronize(null);
      state.synchronize(42);
      expect(state.complete(oldAttempt, 42, DailySignStatus.signed), isFalse);
      expect(state.status, DailySignStatus.unchecked);
    },
  );

  test('yesterday completion cannot sign the new day', () {
    final attempt = state.begin(42)!;
    now = DateTime(2026, 11, 30);
    expect(state.complete(attempt, 42, DailySignStatus.signed), isFalse);
    expect(state.status, DailySignStatus.unchecked);
    expect(state.begin(42), isNotNull);
  });

  test('checks are single flight and failed checks retain manual retry', () {
    final attempt = state.begin(42)!;
    expect(state.begin(42, force: true), isNull);
    state.complete(attempt, 42, DailySignStatus.error);
    expect(state.begin(42), isNull);
    expect(state.begin(42, force: true), isNotNull);
  });

  test('automatic failure retry becomes available after cooldown', () {
    now = DateTime(2026, 11, 29, 10);
    final attempt = state.begin(42)!;
    state.complete(attempt, 42, DailySignStatus.error);
    now = now.add(const Duration(minutes: 4, seconds: 59));
    expect(state.begin(42), isNull);
    now = now.add(const Duration(seconds: 1));
    expect(state.begin(42), isNotNull);
  });

  test(
    'explicit status replacement preserves fixture API and cancels old work',
    () {
      final attempt = state.begin(42)!;
      state.replaceStatus(42, DailySignStatus.signed);
      expect(state.status, DailySignStatus.signed);
      expect(state.complete(attempt, 42, DailySignStatus.error), isFalse);
      state.replaceStatus(42, DailySignStatus.unchecked);
      expect(state.begin(42), isNotNull);
    },
  );
}
