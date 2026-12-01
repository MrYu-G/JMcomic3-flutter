import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/quiet_reading_mode.dart';

const _channel = MethodChannel('methods');

class _PropertyFixture {
  String stored = '';
  final writes = <String>[];
  final started = List.generate(2, (_) => Completer<void>());
  final release = List.generate(2, (_) => Completer<void>());
  final saves = <Future<void>>{};

  Future<String> handle(MethodCall call) async {
    expect(call.method, 'invoke');
    final request = jsonDecode(call.arguments as String) as Map;
    if (request['method'] == 'load_property') {
      expect(request['params'], 'quietReadingMode');
      return _response(stored);
    }
    expect(request['method'], 'save_property');
    final params = jsonDecode(request['params'] as String) as Map;
    expect(params['k'], 'quietReadingMode');
    final value = params['v'] as String;
    final index = writes.length;
    writes.add(value);
    started[index].complete();
    await release[index].future;
    stored = value;
    return _response('');
  }

  Future<void> save(bool enabled) {
    final pending = setQuietReadingMode(enabled);
    saves.add(pending);
    pending.then<void>(
      (_) {
        saves.remove(pending);
      },
      onError: (Object _, StackTrace __) {
        saves.remove(pending);
      },
    );
    return pending;
  }

  Future<void> finish() async {
    for (final gate in release) {
      if (!gate.isCompleted) gate.complete();
    }
    await Future.wait(saves.map((save) => save.catchError((Object _) {})));
  }

  String _response(String data) =>
      jsonEncode({'error_message': '', 'response_data': data});
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _PropertyFixture fixture;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    fixture = _PropertyFixture();
    messenger.setMockMethodCallHandler(_channel, fixture.handle);
    await initQuietReadingMode();
    expect(quietReadingMode.value, isFalse);
  });

  tearDown(() async {
    await fixture.finish();
    messenger.setMockMethodCallHandler(_channel, null);
  });

  test('overlapping choices persist and publish in request order', () async {
    final first = fixture.save(true);
    final second = fixture.save(false);
    await fixture.started[0].future;
    expect(fixture.writes, ['true']);
    expect(quietReadingMode.value, isFalse);

    fixture.release[0].complete();
    await first;
    await fixture.started[1].future;
    expect(fixture.writes, ['true', 'false']);
    expect(fixture.stored, 'true');
    expect(quietReadingMode.value, isTrue);

    fixture.release[1].complete();
    await second;
    expect(fixture.stored, 'false');
    expect(quietReadingMode.value, isFalse);
  });

  test(
    'a failed save leaves state intact and lets queued saves continue',
    () async {
      final first = fixture.save(true);
      final failed = expectLater(first, throwsA(isA<PlatformException>()));
      final second = fixture.save(true);
      await fixture.started[0].future;
      expect(fixture.writes, ['true']);

      fixture.release[0].completeError(PlatformException(code: 'save-failed'));
      await failed;
      await fixture.started[1].future;
      expect(fixture.writes, ['true', 'true']);
      expect(fixture.stored, isEmpty);
      expect(quietReadingMode.value, isFalse);

      fixture.release[1].complete();
      await second;
      expect(fixture.stored, 'true');
      expect(quietReadingMode.value, isTrue);
    },
  );

  // Each widget test has a separate frame zone. An idle queue must not retain
  // a completed future owned by a previous plain test or widget lifecycle.
  for (final lifecycle in ['first', 'next']) {
    testWidgets(
      'a drained queue accepts a save in the $lifecycle widget lifecycle',
      (tester) async {
        // setUp runs outside this test's fake frame zone. Build the request
        // gates here so completing them is drained by tester.pump below.
        fixture = _PropertyFixture();
        messenger.setMockMethodCallHandler(_channel, fixture.handle);
        final pending = fixture.save(true);
        var completed = false;
        Object? error;
        pending.then<void>(
          (_) => completed = true,
          onError: (Object failure, StackTrace _) {
            error = failure;
          },
        );
        await tester.pump();
        expect(fixture.writes, ['true']);
        expect(quietReadingMode.value, isFalse);
        expect(completed, isFalse);
        fixture.release[0].complete();
        await tester.pump();
        expect(error, isNull);
        expect(completed, isTrue);
        expect(fixture.saves, isEmpty);
        expect(fixture.stored, 'true');
        expect(quietReadingMode.value, isTrue);
      },
    );
  }
}
