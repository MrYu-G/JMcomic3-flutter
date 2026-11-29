import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/image_files.dart';

const _channel = MethodChannel('methods');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final square in [false, true]) {
    test(
      '${square ? "square" : "portrait"} retry refetches after the cached file disappears',
      () async {
        final root = await Directory.systemTemp.createTemp('jm-cover-retry-');
        final stale = await File('${root.path}/old.png').writeAsBytes([1]);
        final fresh = await File('${root.path}/new.png').writeAsBytes([2]);
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        var calls = 0;
        messenger.setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          expect(
            request['method'],
            square ? 'jm_square_cover' : 'jm_3x4_cover',
          );
          calls++;
          return jsonEncode({
            'error_message': '',
            'response_data': calls == 1 ? stale.path : fresh.path,
          });
        });
        addTearDown(() async {
          messenger.setMockMethodCallHandler(_channel, null);
          clearImageFileCaches();
          await root.delete(recursive: true);
        });
        final loader = square ? cachedJmSquareCoverPath : cachedJm3x4CoverPath;
        final id = square ? 71002 : 71001;
        expect(await loader(id), stale.path);
        expect(await loader(id), stale.path);
        expect(calls, 1);
        await stale.delete();
        expect(await loader(id, forceRefresh: true), fresh.path);
        expect(await loader(id), fresh.path);
        expect(calls, 2);
      },
    );
  }

  test(
    'failed forced retry does not revive the missing cached cover',
    () async {
      final root = await Directory.systemTemp.createTemp('jm-cover-failure-');
      final stale = await File('${root.path}/old.png').writeAsBytes([1]);
      final fresh = await File('${root.path}/new.png').writeAsBytes([2]);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var calls = 0;
      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls++;
        return jsonEncode({
          'error_message': calls == 2 ? 'Synthetic offline failure' : '',
          'response_data': calls == 1 ? stale.path : fresh.path,
        });
      });
      addTearDown(() async {
        messenger.setMockMethodCallHandler(_channel, null);
        clearImageFileCaches();
        await root.delete(recursive: true);
      });
      expect(await cachedJm3x4CoverPath(71003), stale.path);
      await stale.delete();
      await expectLater(
        cachedJm3x4CoverPath(71003, forceRefresh: true),
        throwsA(anything),
      );
      expect(await cachedJm3x4CoverPath(71003), fresh.path);
      expect(calls, 3);
    },
  );
}
