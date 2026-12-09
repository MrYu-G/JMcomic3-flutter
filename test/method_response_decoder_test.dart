import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/basic/method_response_decoder.dart';

String _encodePayload(Object? value, {int extraEncodings = 0}) {
  var payload = jsonEncode(value);
  for (var depth = 0; depth < extraEncodings; depth++) {
    payload = jsonEncode(payload);
  }
  return payload;
}

Matcher _invalidEntry(String method, int index) => throwsA(
  isA<FormatException>().having(
    (error) => error.message,
    'message',
    allOf(contains(method), contains('[$index]')),
  ),
);

void main() {
  test('chapter image type errors surface before reader rendering', () {
    final chapter = {
      'id': 2,
      'series': [],
      'tags': '',
      'name': 'chapter',
      'images': ['001.jpg', 42],
      'series_id': 1,
      'is_favorite': false,
      'liked': false,
    };
    expect(
      () => decodeEntityResponse(
        jsonEncode(chapter),
        'chapter',
        ChapterResponse.fromJson,
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'field',
          contains('ChapterResponse.images[1]'),
        ),
      ),
    );
  });

  test(
    'experience percentages accept both JSON integer and decimal numbers',
    () {
      for (final percent in <num>[0, 1, 0.5]) {
        final info = Expinfo.fromJson({
          'level_name': 'level',
          'level': 1,
          'nextLevelExp': 100,
          'exp': '20',
          'expPercent': percent,
          'uid': 1,
          'badges': [],
        });
        final self = SelfInfo.fromJson({
          'uid': 1,
          'username': 'fixture',
          'email': '',
          'emailverified': '',
          'photo': '',
          'fname': '',
          'gender': '',
          'message': '',
          'coin': 0,
          'album_favorites': 0,
          's': '',
          'level_name': 'level',
          'level': 1,
          'nextLevelExp': 100,
          'exp': '20',
          'expPercent': percent,
          'badges': [],
          'album_favorites_max': 100,
        });
        expect(info.expPercent, percent.toDouble());
        expect(self.expPercent, percent.toDouble());
      }
    },
  );

  group('string list response contracts', () {
    test('an explicit null wrapper takes precedence over other fields', () {
      expect(
        decodeStringListResponse(
          jsonEncode({
            'data': null,
            'hosts': ['ignored.example.com'],
          }),
          'load_api_host_list',
        ),
        isEmpty,
      );
    });

    test('unknown maps cannot become string list values', () {
      for (final payload in [
        <String, dynamic>{},
        {'diagnostic': 'hosts unavailable'},
        {
          'hosts': {'diagnostic': 'hosts unavailable'},
        },
      ]) {
        expect(
          () => decodeStringListResponse(
            jsonEncode(payload),
            'load_api_host_list',
          ),
          throwsFormatException,
        );
      }
      expect(
        () => decodeStringListResponse(
          '{"hosts":{"diagnostic":"unavailable"}}',
          'load_api_host_list',
        ),
        throwsFormatException,
      );
    });

    test('malformed JSON fails at required JSON, map and list boundaries', () {
      for (final malformed in ['[broken', '{broken', '"unterminated']) {
        expect(
          () => decodeStringListResponse(malformed, 'load_api_host_list'),
          throwsFormatException,
        );
        expect(
          () => decodeMapResponse(jsonEncode(malformed), 'object'),
          throwsFormatException,
        );
        expect(
          () => decodeListResponse(jsonEncode(malformed), 'list'),
          throwsFormatException,
        );
        expect(
          () => decodeListResponse(jsonEncode({'data': malformed}), 'list'),
          throwsFormatException,
        );
      }
    });

    test('nested entries report their method and original list index', () {
      for (final invalid in [
        {'host': 'example.com'},
        ['example.com'],
      ]) {
        final payload = ['valid.example.com', null, invalid];
        expect(
          () => decodeStringListResponse(
            jsonEncode(payload),
            'load_api_host_list',
          ),
          _invalidEntry('load_api_host_list', 2),
        );
      }
    });

    test('scalar hosts and list strings retain their text', () {
      for (final host in [
        'foo.example.com',
        'null.example.com',
        '60hz.test',
        '[::1]:9443',
      ]) {
        expect(
          decodeStringListResponse(
            jsonEncode({'hosts': ' $host '}),
            'load_api_host_list',
          ),
          [host],
        );
        for (final extraEncodings in [0, 1, 2]) {
          expect(
            decodeStringListResponse(
              _encodePayload(host, extraEncodings: extraEncodings),
              'load_api_host_list',
            ),
            [host],
          );
        }
      }
      final values = [' 00123 ', '3e2', '[::1]:9443', 120, null, '', '00123'];
      final expected = ['00123', '3e2', '[::1]:9443', '120'];
      expect(
        decodeStringListResponse(
          jsonEncode(values),
          'load_api_host_list',
          dedupe: true,
        ),
        expected,
      );
    });

    test('known wrapper aliases decode their encoded lists', () {
      for (final key in [
        'data',
        'items',
        'list',
        'results',
        'hosts',
        'servers',
        'server',
        'Server',
      ]) {
        expect(
          decodeStringListResponse(
            jsonEncode({key: '[" example.com "]'}),
            'load_api_host_list',
          ),
          ['example.com'],
        );
      }
    });

    test('wrapper nesting stops at the supported depth', () {
      Object payload = ['example.com'];
      for (var depth = 0; depth < 4; depth++) {
        payload = {'data': payload};
      }
      expect(
        decodeStringListResponse(jsonEncode(payload), 'load_api_host_list'),
        ['example.com'],
      );
      expect(
        () => decodeStringListResponse(
          jsonEncode({'data': payload}),
          'load_api_host_list',
        ),
        throwsFormatException,
      );
    });

    test('excess string encoding cannot escape the decoding depth limit', () {
      const values = ['example.com'];
      expect(
        decodeStringListResponse(
          _encodePayload(values, extraEncodings: 2),
          'load_api_host_list',
        ),
        values,
      );
      expect(
        () => decodeStringListResponse(
          _encodePayload(values, extraEncodings: 3),
          'load_api_host_list',
        ),
        throwsFormatException,
      );
    });
  });

  test('map and list decoding preserve BOM and repeated encoding support', () {
    const object = {'name': '\uFEFFvalue'};
    const list = [object];
    for (final extraEncodings in [0, 1, 2]) {
      expect(
        decodeMapResponse(
          '\uFEFF${_encodePayload(object, extraEncodings: extraEncodings)}',
          'object',
        ),
        object,
      );
      expect(
        decodeListResponse(
          '\uFEFF${_encodePayload(list, extraEncodings: extraEncodings)}',
          'list',
        ),
        list,
      );
    }
    expect(
      decodeStringListResponse(
        jsonEncode({'hosts': '\uFEFF["example.com"]'}),
        'load_api_host_list',
      ),
      ['example.com'],
    );
  });
}
