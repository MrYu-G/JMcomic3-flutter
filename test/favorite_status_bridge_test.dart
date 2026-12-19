import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/methods.dart';

const _channel = MethodChannel('methods');

String _response(Object data) => jsonEncode({
  'error_message': '',
  'response_data': data is String ? data : jsonEncode(data),
});

Map<String, dynamic> _album(int id, bool favorite) => {
  'id': id,
  'name': 'Fixture',
  'author': [],
  'images': [],
  'description': '',
  'total_views': 0,
  'likes': 0,
  'series': [],
  'series_id': id,
  'comment_total': 0,
  'tags': [],
  'works': [],
  'related_list': [],
  'liked': false,
  'is_favorite': favorite,
};

Map<String, dynamic> _favorites(List<int> ids) => {
  'total': ids.length,
  'count': ids.length,
  'folder_list': [],
  'list': [
    for (final id in ids)
      {
        'id': id,
        'name': 'Fixture',
        'author': '',
        'image': '',
        'description': '',
        'category': {},
        'category_sub': {},
      },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    favoriteStatus.setEnabled(false);
    favoriteStatus.resetAccount(signedIn: true);
  });
  tearDown(() async {
    favoriteStatus.setEnabled(false);
    // Logout runs only against the synthetic channel, clearing Dart caches.
    messenger.setMockMethodCallHandler(_channel, (_) async => _response(''));
    await methods.logout();
    messenger.setMockMethodCallHandler(_channel, null);
  });

  test('cached/native album flags cannot override snapshot; force refresh updates it', () async {
    var albumCalls = 0;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      switch (request['method']) {
        case 'favorites':
          return _response(_favorites([]));
        case 'album':
          albumCalls++;
          return _response(_album(401, true));
        default:
          throw StateError('Unexpected fixture request');
      }
    });
    expect((await methods.album(401, ignoreViewLog: true)).isFavorite, isTrue);
    favoriteStatus.setEnabled(true);
    await favoriteStatus.refresh();
    expect(favoriteStatus.status(401), isFalse);
    expect((await methods.album(401, ignoreViewLog: true)).isFavorite, isFalse);
    expect(albumCalls, 1);
    expect((await methods.album(401)).isFavorite, isFalse);
    expect(albumCalls, 2);
    expect((await methods.album(401, forceRefresh: true)).isFavorite, isTrue);
    expect(favoriteStatus.status(401), isTrue);
  });

  test(
    'late force-refreshed album cannot resurrect favorite after newer snapshot',
    () async {
      final albumGate = Completer<String>();
      messenger.setMockMethodCallHandler(_channel, (call) async {
        final request = jsonDecode(call.arguments as String) as Map;
        if (request['method'] == 'album') return albumGate.future;
        if (request['method'] == 'favorites') return _response(_favorites([]));
        throw StateError('Unexpected fixture request');
      });
      final pending = methods.album(402, forceRefresh: true);
      favoriteStatus.setEnabled(true);
      await favoriteStatus.refresh();
      albumGate.complete(_response(_album(402, true)));
      expect((await pending).isFavorite, isFalse);
      expect(favoriteStatus.status(402), isFalse);
    },
  );

  test(
    'successful removal wins when a favorites response arrives during action',
    () async {
      final actionGate = Completer<String>();
      messenger.setMockMethodCallHandler(_channel, (call) async {
        final request = jsonDecode(call.arguments as String) as Map;
        if (request['method'] == 'set_favorite') return actionGate.future;
        if (request['method'] == 'favorites') {
          return _response(_favorites([403]));
        }
        throw StateError('Unexpected fixture request');
      });
      favoriteStatus.observe(403, true, favoriteStatus.token);
      final pending = methods.setFavorite(403);
      await methods.favorites(0, 1, 'mr');
      actionGate.complete(
        _response({'status': 'ok', 'msg': '', 'type': 'remove'}),
      );
      await pending;
      expect(favoriteStatus.status(403), isFalse);
    },
  );

  test('browse/search/week list responses coordinate with cache hits, view logs and local mutations', () async {
    var comicsCalls = 0;
    var browseFavorites = <int>{501};
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final request = jsonDecode(call.arguments as String) as Map;
      switch (request['method']) {
        case 'comics':
          comicsCalls++;
          return _response({
            'search_query': '',
            'total': 2,
            'redirect_aid': null,
            'content': [
              for (final id in [501, 502])
                {
                  'id': id,
                  'author': '',
                  'description': '',
                  'name': 'Comic $id',
                  'image': '',
                  'category': <String, dynamic>{},
                  'category_sub': <String, dynamic>{},
                  'is_favorite': browseFavorites.contains(id),
                },
            ],
          });
        case 'comic_search':
          return _response({
            'search_query': 'test',
            'total': 2,
            'redirect_aid': null,
            'content': [
              {
                'id': 503,
                'author': '',
                'description': '',
                'name': 'Comic 503',
                'image': '',
                'category': <String, dynamic>{},
                'category_sub': <String, dynamic>{},
                'is_favorite': true,
              },
              {
                'id': 501,
                'author': '',
                'description': '',
                'name': 'Comic 501',
                'image': '',
                'category': <String, dynamic>{},
                'category_sub': <String, dynamic>{},
                'is_favorite': false,
              },
            ],
          });
        case 'week_filter':
          return _response({
            'total': 1,
            'list': [
              {
                'id': 504,
                'author': '',
                'description': '',
                'name': 'Comic 504',
                'image': '',
                'category': <String, dynamic>{},
                'category_sub': <String, dynamic>{},
                'is_favorite': true,
              },
            ],
          });
        case 'page_view_log':
          return _response({
            'search_query': '',
            'total': 1,
            'redirect_aid': null,
            'content': [
              {
                'id': 503,
                'author': '',
                'description': '',
                'name': 'Comic 503',
                'image': '',
                'category': <String, dynamic>{},
                'category_sub': <String, dynamic>{},
                'is_favorite': false,
              },
            ],
          });
        case 'set_favorite':
          return _response({'status': 'ok', 'msg': '', 'type': 'remove'});
        case 'favorite':
          return _response(_favorites([505]));
        default:
          throw StateError('Unexpected fixture request: ${request['method']}');
      }
    });

    // Fresh browse response populates favorite state immediately.
    final firstBrowse = await methods.comics('', sortByDefault, 1);
    expect(comicsCalls, 1);
    expect(firstBrowse.content.first.isFavorite, isTrue);
    expect(favoriteStatus.status(501), isTrue);
    expect(favoriteStatus.status(502), isFalse);

    // Local unfavorite updates immediately; cached browse hit must not revert it.
    await methods.setFavorite(501);
    expect(favoriteStatus.status(501), isFalse);
    await methods.comics('', sortByDefault, 1);
    expect(comicsCalls, 1);
    expect(favoriteStatus.status(501), isFalse);

    // Search, week filter, and favorite() propagate positive flags.
    await methods.comicSearch('test', sortByDefault, 1);
    expect(favoriteStatus.status(503), isTrue);
    expect(favoriteStatus.status(501), isFalse);
    await methods.weekFilter('1', '0', 1);
    expect(favoriteStatus.status(504), isTrue);
    await methods.favorite();
    expect(favoriteStatus.status(505), isTrue);

    // Local history's hardcoded is_favorite=false must not clear favorites.
    await methods.pageViewLog(1);
    expect(favoriteStatus.status(503), isTrue);
  });
}
