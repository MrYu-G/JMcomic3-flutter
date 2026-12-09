import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/image_files.dart';
import 'package:jmcomic3/basic/reader_image_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('methods');
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    clearImageFileCaches();
    resetReaderImageQueueForTest();
  });

  test(
    'session cleanup waits for reads and never ends a newer reader',
    () async {
      final ended = <String>[];
      var created = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final request = jsonDecode(call.arguments as String) as Map;
            var response = '';
            if (request['method'] == 'begin_reader_session') {
              response = 'session-${++created}';
            } else if (request['method'] == 'end_reader_session') {
              ended.add(request['params'] as String);
            }
            return jsonEncode({'error_message': '', 'response_data': response});
          });
      final old = ReaderImageSession();
      final newer = ReaderImageSession();
      final gate = Completer<void>();
      final read = old.run(() async {
        await old.token;
        await gate.future;
      });
      final closing = old.close();
      await newer.token;
      expect(ended, isEmpty);
      await expectLater(old.run(() async {}), throwsStateError);
      gate.complete();
      await read;
      await closing;
      await old.close();
      expect(ended, ['session-1']);
      expect(newer.closed, isFalse);
      await newer.close();
      expect(ended, ['session-1', 'session-2']);
    },
  );

  test(
    'closed session skips its fifth queued image while active reads finish',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'jm3-reader-queue-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final image = await File('${directory.path}/page.png').writeAsBytes([1]);
      final gates = List.generate(4, (_) => Completer<void>());
      final saturated = Completer<void>();
      final started = <String>[];
      final ended = <String>[];
      var created = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final request = jsonDecode(call.arguments as String) as Map;
            final String response;
            switch (request['method']) {
              case 'begin_reader_session':
                response = 'session-${++created}';
              case 'end_reader_session':
                ended.add(request['params'] as String);
                response = '';
              case 'jm_page_image':
                final params = jsonDecode(request['params'] as String) as Map;
                final name = params['image_name'] as String;
                started.add(name);
                if (started.length == 4) saturated.complete();
                if (name.startsWith('old-')) {
                  final index = int.parse(name.substring(4));
                  if (index < gates.length) await gates[index].future;
                }
                response = image.path;
              default:
                throw StateError('Unexpected method: ${request['method']}');
            }
            return jsonEncode({'error_message': '', 'response_data': response});
          });
      final old = ReaderImageSession();
      final newer = ReaderImageSession();
      Future<Object> load(ReaderImageSession session, String name) => session
          .run(() => resolvePageImagePath(7, name, readerSession: session))
          .then<Object>((path) => path, onError: (Object error) => error);
      final oldReads = [
        for (var index = 0; index < 5; index++) load(old, 'old-$index'),
      ];
      addTearDown(() async {
        for (final gate in gates) {
          if (!gate.isCompleted) gate.complete();
        }
        await Future.wait(oldReads);
        await old.close();
        await newer.close();
      });
      await saturated.future;
      expect(started, ['old-0', 'old-1', 'old-2', 'old-3']);
      final closing = old.close();
      final newerRead = load(newer, 'new');
      expect(ended, isEmpty);
      gates[0].complete();
      expect(await oldReads[4], isA<StateError>());
      expect(await newerRead, image.path);
      expect(started, ['old-0', 'old-1', 'old-2', 'old-3', 'new']);
      expect(
        ended,
        isEmpty,
        reason: 'Three active old reads still own their files',
      );
      for (final gate in gates.skip(1)) {
        gate.complete();
      }
      expect(await Future.wait(oldReads.take(4)), List.filled(4, image.path));
      await closing;
      expect(ended, ['session-1']);
      await newer.close();
      expect(ended, ['session-1', 'session-2']);
    },
  );
}
