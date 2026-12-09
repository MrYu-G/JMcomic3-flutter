import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/image_files.dart';
import 'package:jmcomic3/basic/page_image_provider.dart';
import 'package:jmcomic3/basic/reader_image_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('methods');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    clearAllImageMemoryCaches();
  });

  test('true-size cache identity includes resolved local path', () async {
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'invoke') {
            fail('unexpected method ${call.method}');
          }
          final request = jsonDecode(call.arguments as String) as Map;
          calls++;
          final path = request['params'] as String;
          return jsonEncode({
            'error_message': '',
            'response_data': jsonEncode({
              'w': path.endsWith('a.png') ? 100 : 200,
              'h': path.endsWith('a.png') ? 150 : 300,
            }),
          });
        });

    final first = await cachedPageImageTrueSize(7, 'p.png', 'a.png');
    final same = await cachedPageImageTrueSize(7, 'p.png', 'a.png');
    final migrated = await cachedPageImageTrueSize(7, 'p.png', 'b.png');

    expect(first, const Size(100, 150));
    expect(same, first);
    expect(migrated, const Size(200, 300));
    expect(calls, 2);
  });

  test('invalid image dimensions are rejected and evicted for retry', () async {
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls++;
          return jsonEncode({
            'error_message': '',
            'response_data': jsonEncode(
              calls == 1 ? {'w': 0, 'h': 200} : {'w': 100, 'h': 200},
            ),
          });
        });

    await expectLater(
      cachedPageImageTrueSize(8, 'invalid.png', 'invalid.png'),
      throwsA(isA<FormatException>()),
    );
    expect(
      await cachedPageImageTrueSize(8, 'invalid.png', 'invalid.png'),
      const Size(100, 200),
    );
    expect(calls, 2);
  });

  test(
    'reader cleanup isolates path lookups for the same chapter and page',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'jm3-path-owner-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final image = await File('${directory.path}/page.png').writeAsBytes([1]);
      final requests = <String?>[];
      var created = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final request = jsonDecode(call.arguments as String) as Map;
            final String response;
            switch (request['method']) {
              case 'begin_reader_session':
                response = 'session-${++created}';
              case 'end_reader_session':
                response = '';
              case 'jm_page_image':
                final params = jsonDecode(request['params'] as String) as Map;
                requests.add(params['reader_session'] as String?);
                response = image.path;
              default:
                throw StateError('Unexpected method: ${request['method']}');
            }
            return jsonEncode({'error_message': '', 'response_data': response});
          });
      final old = ReaderImageSession();
      final newer = ReaderImageSession();
      addTearDown(() async {
        await old.close();
        await newer.close();
      });
      Future<String> path([ReaderImageSession? session]) =>
          resolvePageImagePath(7, 'page.png', readerSession: session);
      await path(old);
      await path(newer);
      await path();
      expect(requests, ['session-1', 'session-2', null]);

      evictReaderPageImageFileCaches(7, {
        (name: 'page.png', path: null),
      }, readerSession: old);
      await path(newer);
      await path();
      expect(requests, ['session-1', 'session-2', null]);
      await path(old);
      expect(requests, ['session-1', 'session-2', null, 'session-1']);
    },
  );

  test(
    'reader cleanup preserves other sessions and untouched dimension keys',
    () async {
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final request = jsonDecode(call.arguments as String) as Map;
            expect(request['method'], 'image_size');
            calls++;
            return jsonEncode({
              'error_message': '',
              'response_data': jsonEncode({'w': 100, 'h': 200}),
            });
          });
      final old = ReaderImageSession();
      final newer = ReaderImageSession();
      Future<Size> size(
        String name,
        String path, {
        ReaderImageSession? session,
      }) => cachedPageImageTrueSize(7, name, path, readerSession: session);
      await size('page.png', 'shared.png', session: old);
      await size('page.png', 'shared.png', session: newer);
      await size('page.png', 'shared.png');
      await size('untouched.png', 'other.png', session: old);
      expect(calls, 4);

      evictReaderPageImageFileCaches(7, {
        (name: 'page.png', path: null),
      }, readerSession: old);
      await size('page.png', 'shared.png', session: newer);
      await size('page.png', 'shared.png');
      await size('untouched.png', 'other.png', session: old);
      expect(calls, 4);
      await size('page.png', 'shared.png', session: old);
      expect(calls, 5);
    },
  );

  test(
    'offline cleanup retains another local path for the same page',
    () async {
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls++;
            return jsonEncode({
              'error_message': '',
              'response_data': jsonEncode({'w': 100, 'h': 200}),
            });
          });
      await cachedPageImageTrueSize(7, 'page.png', 'first.png');
      await cachedPageImageTrueSize(7, 'page.png', 'second.png');
      evictReaderPageImageFileCaches(7, {
        (name: 'page.png', path: 'first.png'),
      });
      await cachedPageImageTrueSize(7, 'page.png', 'second.png');
      expect(calls, 2);
      await cachedPageImageTrueSize(7, 'page.png', 'first.png');
      expect(calls, 3);
    },
  );
}
