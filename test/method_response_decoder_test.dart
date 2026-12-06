import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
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
  group('string list response contracts', () {
    test('an explicit null wrapper takes precedence over other fields', () {
      expect(
        decodeStringListValue({
          'modes': null,
          'mode_list': ['120Hz'],
          'diagnostic': 'display unavailable',
        }, 'androidGetModes'),
        isEmpty,
      );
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
        {'diagnostic': 'display unavailable'},
        {
          'modes': {'diagnostic': 'display unavailable'},
        },
      ]) {
        expect(
          () => decodeStringListValue(payload, 'androidGetModes'),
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
        expect(
          () => decodeStringListValue(payload, 'androidGetModes'),
          _invalidEntry('androidGetModes', 2),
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
      const mode =
          '{id=1, width=1080, height=2400, refreshRate=60.0, '
          'alternativeRefreshRates=[120.0]}';
      expect(decodeStringListValue(mode, 'androidGetModes'), [mode]);
      expect(decodeStringListValue({'modes': mode}, 'androidGetModes'), [mode]);
      expect(
        decodeStringListValue(
          _encodePayload(mode, extraEncodings: 2),
          'androidGetModes',
        ),
        [mode],
      );
      final values = [
        ' 00123 ',
        '3e2',
        '[::1]:9443',
        mode,
        120,
        null,
        '',
        '00123',
      ];
      final expected = ['00123', '3e2', '[::1]:9443', mode, '120'];
      expect(
        decodeStringListResponse(
          jsonEncode(values),
          'load_api_host_list',
          dedupe: true,
        ),
        expected,
      );
      expect(
        decodeStringListValue(values, 'androidGetModes', dedupe: true),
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
      for (final key in ['modes', 'mode_list', 'modeList', 'items', 'data']) {
        expect(decodeStringListValue({key: '[" 60Hz "]'}, 'androidGetModes'), [
          '60Hz',
        ]);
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
