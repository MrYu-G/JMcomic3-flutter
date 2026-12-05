import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/publication_date.dart';

void main() {
  test(
    'publication dates keep their UTC calendar day at both day boundaries',
    () {
      for (final date in [
        DateTime.utc(2023, 6, 22),
        DateTime.utc(2023, 6, 22, 23, 59, 59),
      ]) {
        expect(
          formatPublicationDate(date.millisecondsSinceEpoch ~/ 1000),
          '2023-06-22',
        );
      }
    },
  );

  test('publication dates retain leap days and omit time precision', () {
    expect(
      formatPublicationDate(
        DateTime.utc(2024, 2, 29).millisecondsSinceEpoch ~/ 1000,
      ),
      '2024-02-29',
    );
  });

  test('missing and invalid publication timestamps are hidden', () {
    for (final timestamp in [null, 0, -1, 8640000000001, 9223372036854775807]) {
      expect(formatPublicationDate(timestamp), isNull);
    }
  });
}
