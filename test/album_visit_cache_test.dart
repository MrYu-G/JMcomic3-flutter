import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/methods.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'repeat visits and reopen after history deletion reach the backend',
    () async {
      var visits = 0;
      var requests = 0;
      var visibleInHistory = false;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(const MethodChannel('methods'), (
        call,
      ) async {
        final request = jsonDecode(call.arguments as String) as Map;
        Object response = '';
        switch (request['method']) {
          case 'album':
            requests++;
            final params = jsonDecode(request['params'] as String) as Map;
            if (params['ignore_view_log'] == false) {
              visits++;
              visibleInHistory = true;
            }
            response = {
              'id': 78001,
              'name': 'Fixture',
              'author': [],
              'images': [],
              'description': '',
              'total_views': 0,
              'likes': 0,
              'series': [],
              'series_id': 78001,
              'comment_total': 0,
              'tags': [],
              'works': [],
              'related_list': [],
              'liked': false,
              'is_favorite': false,
            };
          case 'delete_view_log_by_comic_id':
          case 'clear_view_log':
            visibleInHistory = false;
          default:
            fail('Unexpected ${request['method']}');
        }
        return jsonEncode({
          'error_message': '',
          'response_data': response is String ? response : jsonEncode(response),
        });
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('methods'),
          null,
        ),
      );
      await methods.album(78001, ignoreViewLog: true);
      await methods.album(78001, ignoreViewLog: true);
      expect(requests, 1);
      expect(visits, 0);
      await methods.album(78001);
      await methods.album(78001);
      expect(visits, 2);
      await methods.deleteViewLogByComicId(78001);
      expect(visibleInHistory, isFalse);
      await methods.album(78001);
      expect(visibleInHistory, isTrue);
      await methods.clearViewLog();
      expect(visibleInHistory, isFalse);
      await methods.album(78001);
      expect(visits, 4);
      expect(visibleInHistory, isTrue);
    },
  );
}
