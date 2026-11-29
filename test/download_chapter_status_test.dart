import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';

void main() {
  test(
    'download detail status is optional and never enters create payloads',
    () {
      const original = <String, dynamic>{
        'id': 301,
        'name': '山间的约定',
        'sort': '1',
      };
      expect(DownloadCreateChapter.fromJson(original).dlStatus, isNull);
      expect(
        DownloadCreateChapter(id: 301, name: '山间的约定', sort: '1').dlStatus,
        isNull,
      );
      for (final status in [0, 1, 2, 3, 4]) {
        for (final value in [status, '$status']) {
          final chapter = DownloadCreateChapter.fromJson({
            ...original,
            'dl_status': value,
          });
          expect(chapter.dlStatus, status);
          expect(chapter.toJson(), original);
        }
      }
      for (final value in [null, -1, 5, 'invalid', true, 1.5]) {
        final chapter = DownloadCreateChapter.fromJson({
          ...original,
          'dl_status': value,
        });
        expect(chapter.dlStatus, isNull);
        expect(chapter.toJson(), original);
      }
    },
  );

  test('download image counts are optional nonnegative integers', () {
    const original = <String, dynamic>{'id': 301, 'name': '山间的约定', 'sort': '1'};
    final legacy = DownloadCreateChapter.fromJson(original);
    expect(legacy.dlDownloadedImages, isNull);
    expect(legacy.dlTotalImages, isNull);
    expect(legacy.dlProgress, isNull);
    for (final value in [2, 2.0, '2', ' 2 ']) {
      final chapter = DownloadCreateChapter.fromJson({
        ...original,
        'downloaded_images': value,
        'total_images': value,
      });
      expect(chapter.dlDownloadedImages, 2);
      expect(chapter.dlTotalImages, 2);
      expect(chapter.dlProgress, 1);
      expect(chapter.toJson(), original);
    }
    for (final value in [
      null,
      -1,
      -1.0,
      1.5,
      double.nan,
      double.infinity,
      double.negativeInfinity,
      'invalid',
      '1.5',
      true,
      <Object>[],
      <String, Object>{},
    ]) {
      final invalidDownloaded = DownloadCreateChapter.fromJson({
        ...original,
        'downloaded_images': value,
        'total_images': 4,
      });
      expect(invalidDownloaded.dlDownloadedImages, isNull);
      expect(invalidDownloaded.dlTotalImages, 4);
      expect(invalidDownloaded.dlProgress, isNull);
      expect(invalidDownloaded.toJson(), original);
      final invalidTotal = DownloadCreateChapter.fromJson({
        ...original,
        'downloaded_images': 2,
        'total_images': value,
      });
      expect(invalidTotal.dlDownloadedImages, 2);
      expect(invalidTotal.dlTotalImages, isNull);
      expect(invalidTotal.dlProgress, isNull);
      expect(invalidTotal.toJson(), original);
    }
  });

  test(
    'chapter progress uses recorded counts and keeps unknown totals null',
    () {
      DownloadCreateChapter chapter(
        int? downloaded,
        int? total, {
        int status = 0,
      }) => DownloadCreateChapter(
        id: 301,
        name: '山间的约定',
        sort: '1',
        dlStatus: status,
        dlDownloadedImages: downloaded,
        dlTotalImages: total,
      );
      expect(chapter(0, 4).dlProgress, 0);
      expect(chapter(1, 4).dlProgress, 0.25);
      expect(chapter(2, 4, status: 2).dlProgress, 0.5);
      expect(chapter(2, 4, status: 4).dlProgress, 0.5);
      expect(chapter(4, 4, status: 1).dlProgress, 1);
      expect(chapter(7, 4).dlProgress, 1);
      expect(chapter(null, null, status: 1).dlProgress, isNull);
      expect(chapter(null, 4).dlProgress, isNull);
      expect(chapter(2, null).dlProgress, isNull);
      expect(chapter(0, 0).dlProgress, isNull);
      expect(chapter(2, 0).dlProgress, isNull);
      expect(chapter(-1, 4).dlProgress, isNull);
      expect(chapter(2, -1).dlProgress, isNull);
      expect(chapter(2, 4).toJson(), {'id': 301, 'name': '山间的约定', 'sort': '1'});
    },
  );
}
