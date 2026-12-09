import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/bridge/response_cache.dart';
import 'package:jmcomic3/basic/method_response_decoder.dart';

void main() {
  test('a malformed response fails all readers and is never cached', () async {
    final cache = ResponseCache(ttl: const Duration(minutes: 1));
    final pending = Completer<String>();
    var validations = 0;
    void validate(String value) {
      validations++;
      decodeMapResponse(value, 'fixture');
    }

    final first = cache.load('key', () => pending.future, validate: validate);
    final joined = cache.load('key', () => throw StateError('duplicate load'));
    final errors = Future.wait([
      expectLater(first, throwsFormatException),
      expectLater(joined, throwsFormatException),
    ]);
    pending.complete('[invalid');
    await errors;
    expect(validations, 1);
    expect(
      await cache.load('key', () async => '{"ok":true}', validate: validate),
      '{"ok":true}',
    );
    expect(validations, 2);
  });

  test('bad payloads and envelopes cannot renew stale data', () async {
    var now = DateTime.utc(2026);
    final cache = ResponseCache(
      ttl: const Duration(seconds: 1),
      now: () => now,
    );
    void validate(String value) => decodeMapResponse(value, 'fixture');
    await cache.load('key', () async => '{"old":true}', validate: validate);
    now = now.add(const Duration(seconds: 2));

    await expectLater(
      cache.load(
        'key',
        () async => '[]',
        validate: validate,
        allowStaleOnError: true,
      ),
      throwsFormatException,
    );
    await expectLater(
      cache.load(
        'key',
        () async => decodeInvokeResponse('{"response_data":42}'),
        validate: validate,
        allowStaleOnError: true,
      ),
      throwsFormatException,
    );
    // The original valid value remains available for a real transport failure.
    expect(
      await cache.load(
        'key',
        () => throw StateError('offline'),
        validate: validate,
        allowStaleOnError: true,
      ),
      '{"old":true}',
    );
  });

  test('late validation failure cannot erase a replacement request', () async {
    final cache = ResponseCache(ttl: const Duration(minutes: 1));
    final old = Completer<String>();
    final replacement = Completer<String>();
    final oldRead = cache.load('key', () => old.future, validate: jsonDecode);
    final error = expectLater(oldRead, throwsFormatException);
    cache.clear();
    final newRead = cache.load(
      'key',
      () => replacement.future,
      validate: jsonDecode,
    );
    old.complete('broken');
    await error;
    expect(
      identical(
        cache.load('key', () => throw StateError('lost request')),
        newRead,
      ),
      isTrue,
    );
    replacement.complete('"new"');
    expect(await newRead, '"new"');
    expect(
      await cache.load('key', () => throw StateError('lost cache')),
      '"new"',
    );
  });
}
