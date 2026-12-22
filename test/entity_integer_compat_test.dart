import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';

Map<String, dynamic> _albumFixture() => {
  'id': 20,
  'name': 'album',
  'author': <String>[],
  'images': <String>[],
  'description': '',
  'total_views': 0,
  'likes': 0,
  'series': <Map<String, dynamic>>[],
  'series_id': 20,
  'comment_total': 0,
  'tags': <String>[],
  'works': <String>[],
  'related_list': <Map<String, dynamic>>[],
  'liked': false,
  'is_favorite': false,
};

void main() {
  final cases = <(String, Object?, int?)>[
    ('integer', 42, 42),
    ('whole double', 42.0, 42),
    ('fractional number', 42.9, 42),
    ('negative fraction', -42.9, -42),
    ('integer text', ' 42 ', 42),
    ('fractional text', '42.9', null),
    ('empty text', ' ', null),
    ('invalid text', 'unknown', null),
    ('missing value', null, null),
    ('boolean', true, null),
    ('list', [42], null),
  ];

  for (final (name, input, expected) in cases) {
    test('entity integer compatibility preserves $name', () {
      final comic = ComicBasic.fromJson({
        'id': input,
        'update_at': input,
        'addtime': input,
      });
      final album = AlbumResponse.fromJson({
        ..._albumFixture(),
        'update_at': input,
        'addtime': input,
        'total_photos': input,
      });

      expect(comic.id, expected ?? 0);
      expect(comic.updateAt, expected);
      expect(comic.addtime, expected);
      expect(album.updateAt, expected);
      expect(album.addtime, expected);
      expect(
        album.totalPhotos,
        expected != null && expected > 0 ? expected : null,
      );
    });
  }

  test('AlbumResponse ignores zero or negative total_photos', () {
    for (final invalid in [0, -1, '0', '-5']) {
      final album = AlbumResponse.fromJson({
        ..._albumFixture(),
        'total_photos': invalid,
      });
      expect(album.totalPhotos, isNull);
    }
  });
}
