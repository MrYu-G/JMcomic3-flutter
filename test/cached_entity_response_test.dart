import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/methods.dart';

const _channel = MethodChannel('methods');

Map<String, dynamic> _categories() => {
  'categories': [
    {'id': 1, 'name': '分类', 'slug': 'test', 'total_albums': 10},
  ],
  'blocks': [
    {
      'title': '首页',
      'content': ['test'],
    },
  ],
};

Map<String, dynamic> _album() => {
  'id': 93001,
  'name': '漫画',
  'author': ['作者'],
  'images': ['cover.jpg'],
  'description': '',
  'total_views': 10,
  'likes': 0,
  'series': [],
  'series_id': 93001,
  'comment_total': 0,
  'tags': ['tag'],
  'works': [],
  'related_list': [],
  'liked': false,
  'is_favorite': false,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Future<Object?> Function(String, Object?) respond;
  late Map<String, int> calls;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    calls = {};
    respond = (method, params) async => throw StateError('Unexpected $method');
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      final method = request['method'] as String;
      if (method == 'clean_all_cache') {
        return jsonEncode({'error_message': '', 'response_data': ''});
      }
      calls.update(method, (value) => value + 1, ifAbsent: () => 1);
      return jsonEncode({
        'error_message': '',
        'response_data': jsonEncode(await respond(method, request['params'])),
      });
    });
    await methods.cleanAllCache();
  });

  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  test('categories rejects bad nested values before caching', () async {
    respond = (_, _) async => calls['categories'] == 1
        ? {
            ..._categories(),
            'blocks': [
              {
                'title': '首页',
                'content': ['ok', 42],
              },
            ],
          }
        : _categories();
    await expectLater(
      methods.categories(),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'field',
          contains('Block.content[1]'),
        ),
      ),
    );
    expect((await methods.categories()).blocks.single.content, ['test']);
    expect(calls['categories'], 2);
  });

  test(
    'browse rejects invalid rows instead of silently dropping them',
    () async {
      respond = (_, _) async => {
        'total': 1,
        'content': calls['comics'] == 1
            ? [false]
            : [
                {'id': 17, 'name': '漫画'},
              ],
      };
      await expectLater(
        methods.comics('', sortByDefault, 1),
        throwsFormatException,
      );
      expect(
        (await methods.comics('', sortByDefault, 1)).content.single.id,
        17,
      );
      expect(calls['comics'], 2);
    },
  );

  for (final (field, invalid) in <(String, Object)>[
    ('name', {'invalid': 'object'}),
    ('author', ['invalid nested list']),
    ('category', false),
  ]) {
    test('browse rejects structured $field and retries the response', () async {
      respond = (_, _) async => {
        'total': 1,
        'content': [
          {'id': 17, 'name': '漫画', if (calls['comics'] == 1) field: invalid},
        ],
      };
      await expectLater(
        methods.comics('', sortByDefault, 1),
        throwsFormatException,
      );
      expect(
        (await methods.comics('', sortByDefault, 1)).content.single.id,
        17,
      );
      expect(calls['comics'], 2);
    });
  }

  test(
    'album rejects invalid tags during the request and can recover',
    () async {
      respond = (_, _) async => calls['album'] == 1
          ? {
              ..._album(),
              'tags': [
                'ok',
                {'unexpected': 'sensitive value'},
              ],
            }
          : _album();
      await expectLater(
        methods.album(93001, ignoreViewLog: true),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'field',
            allOf(
              contains('AlbumResponse.tags[1]'),
              isNot(contains('sensitive value')),
            ),
          ),
        ),
      );
      expect((await methods.album(93001, ignoreViewLog: true)).tags, ['tag']);
      expect(calls['album'], 2);
    },
  );

  test(
    'cached and coalesced callers own independent mutable entities',
    () async {
      final ready = Completer<void>();
      respond = (_, _) async {
        await ready.future;
        return _album();
      };
      final first = methods.album(93001, ignoreViewLog: true);
      final second = methods.album(93001, ignoreViewLog: true);
      ready.complete();
      final results = await Future.wait([first, second]);
      results.first.isFavorite = true;
      results.first.tags.add('local edit');
      expect(results.last.isFavorite, isFalse);
      expect(results.last.tags, ['tag']);
      expect((await methods.album(93001, ignoreViewLog: true)).tags, ['tag']);
      expect(calls['album'], 1);
    },
  );

  for (final (method, change) in <(String, Future<String> Function(String))>[
    ('save_api_host', methods.saveApiHost),
    ('save_cdn_host', methods.saveCdnHost),
    ('set_proxy', methods.setProxy),
  ]) {
    for (final fails in [false, true]) {
      test(
        '$method invalidates before and after ${fails ? 'failure' : 'success'}',
        () async {
          final saving = Completer<void>();
          respond = (name, _) async {
            if (name == 'categories') return _categories();
            if (name == method) {
              await saving.future;
              if (fails) throw StateError('synthetic save failure');
              return '';
            }
            throw StateError('Unexpected $name');
          };
          await methods.categories();
          final changed = change('fixture.invalid');
          final completed = expectLater(
            changed,
            fails ? throwsA(isA<PlatformException>()) : completes,
          );
          await methods.categories();
          expect(calls['categories'], 2);
          saving.complete();
          await completed;
          await methods.categories();
          expect(calls['categories'], 3);
        },
      );
    }
  }
}
