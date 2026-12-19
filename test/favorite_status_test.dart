import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/basic/favorite_status.dart';

Favorite _page(List<int> ids, {required int total, int count = 0}) =>
    Favorite.fromJson({
      'total': total,
      'count': count,
      'folder_list': <Map<String, dynamic>>[],
      'list': [
        for (final id in ids)
          {
            'id': id,
            'author': 'Synthetic author',
            'description': '',
            'name': 'Comic $id',
            'image': '',
            'category': <String, dynamic>{},
            'category_sub': <String, dynamic>{},
          },
      ],
    });

class _PageCall {
  final started = Completer<void>();
  final response = Completer<Favorite>();
}

/// Each call is released explicitly, without timers or live service access.
class _ControlledPages {
  final pages = <int>[];
  final _calls = <int, _PageCall>{};

  _PageCall _call(int index) => _calls.putIfAbsent(index, () => _PageCall());

  Future<Favorite> load(int page) {
    final call = _call(pages.length);
    pages.add(page);
    call.started.complete();
    return call.response.future;
  }

  Future<void> waitForCall(int index) => _call(index).started.future;

  void reply(int index, Favorite page) => _call(index).response.complete(page);

  void fail(int index, Object error) =>
      _call(index).response.completeError(error);
}

FavoriteStatus _status(_ControlledPages loader) {
  final status = FavoriteStatus(loadPage: loader.load);
  addTearDown(status.dispose);
  return status;
}

Future<void> _start(FavoriteStatus status) {
  status.resetAccount(signedIn: true);
  status.setEnabled(true);
  return status.refresh();
}

void main() {
  group('FavoriteStatus full scan', () {
    for (final count in [0, 200]) {
      test('uses first list capacity rather than count=$count', () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([1, 2], total: 5, count: count));
        await loader.waitForCall(1);
        loader.reply(1, _page([3, 4], total: 5, count: count));
        await loader.waitForCall(2);
        loader.reply(2, _page([5], total: 5, count: count));
        await scan;

        expect(loader.pages, [1, 2, 3]);
        for (final id in [1, 2, 3, 4, 5]) {
          expect(status.status(id), isTrue, reason: 'favorite $id');
        }
        expect(status.status(99), isFalse);
        expect(status.loading, isFalse);
        expect(status.error, isNull);
      });
    }

    test('empty and duplicate middle pages do not stop the scan', () async {
      final loader = _ControlledPages();
      final status = _status(loader);
      final scan = _start(status);

      loader.reply(0, _page([1, 2], total: 7));
      await loader.waitForCall(1);
      expect(status.status(1), isTrue);
      expect(status.status(7), isNull);
      loader.reply(1, _page([], total: 7));
      await loader.waitForCall(2);
      expect(status.status(7), isNull);
      expect(status.status(99), isNull);
      loader.reply(2, _page([1, 2], total: 7));
      await loader.waitForCall(3);
      expect(status.status(7), isNull);
      expect(status.status(99), isNull);
      loader.reply(3, _page([7], total: 7));
      await scan;

      expect(loader.pages, [1, 2, 3, 4]);
      expect(status.status(7), isTrue);
      expect(status.status(99), isFalse);
      expect(status.error, isNull);
    });

    test('short middle page preserves the first batch capacity', () async {
      final loader = _ControlledPages();
      final status = _status(loader);
      final scan = _start(status);

      loader.reply(0, _page([1, 2], total: 7));
      await loader.waitForCall(1);
      loader.reply(1, _page([3], total: 7));
      await loader.waitForCall(2);
      loader.reply(2, _page([4, 5], total: 7));
      await loader.waitForCall(3);
      loader.reply(3, _page([6, 7], total: 7));
      await scan;

      expect(loader.pages, [1, 2, 3, 4]);
      expect(status.status(7), isTrue);
      expect(status.status(99), isFalse);
    });

    test('absent IDs remain unknown until the last page completes', () async {
      final loader = _ControlledPages();
      final status = _status(loader);
      final scan = _start(status);

      expect(status.status(1), isNull);
      expect(status.status(99), isNull);
      loader.reply(0, _page([1, 2], total: 5));
      await loader.waitForCall(1);
      expect(status.status(1), isTrue);
      expect(status.status(5), isNull);
      expect(status.status(99), isNull);
      loader.reply(1, _page([3, 4], total: 5));
      await loader.waitForCall(2);
      expect(status.status(3), isTrue);
      expect(status.status(5), isNull);
      expect(status.status(99), isNull);
      expect(status.loading, isTrue);
      loader.reply(2, _page([5], total: 5));
      await scan;

      expect(status.status(5), isTrue);
      expect(status.status(99), isFalse);
    });

    test(
      'empty first batch with positive total fails without false negatives',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([], total: 3, count: 200));
        await scan;

        expect(loader.pages, [1]);
        expect(status.error, isA<FormatException>());
        expect(status.loading, isFalse);
        expect(status.status(1), isNull);
        expect(status.status(99), isNull);
      },
    );

    test(
      'empty favorites with zero total complete after one request',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([], total: 0, count: 200));
        await scan;

        expect(loader.pages, [1]);
        expect(status.status(99), isFalse);
        expect(status.error, isNull);
      },
    );

    test(
      'failure retains confirmed values and manual retry recovers',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        status.resetAccount(signedIn: true);
        status.observe(9, false, status.token);
        status.setEnabled(true);
        final scan = status.refresh();
        final failure = StateError('Synthetic page failure');

        loader.reply(0, _page([1, 2], total: 5));
        await loader.waitForCall(1);
        loader.fail(1, failure);
        await scan;

        expect(loader.pages, [1, 2]);
        expect(status.error, same(failure));
        expect(status.loading, isFalse);
        expect(status.status(1), isTrue);
        expect(status.status(2), isTrue);
        expect(status.status(9), isFalse);
        expect(status.status(99), isNull);

        final retry = status.refresh();
        expect(status.loading, isTrue);
        expect(status.error, isNull);
        expect(status.status(1), isTrue);
        expect(status.status(9), isFalse);
        loader.reply(2, _page([2, 3], total: 3));
        await loader.waitForCall(3);
        loader.reply(3, _page([4], total: 3));
        await retry;

        expect(loader.pages, [1, 2, 1, 2]);
        expect(status.error, isNull);
        expect(status.loading, isFalse);
        expect(status.status(1), isFalse);
        expect(status.status(2), isTrue);
        expect(status.status(3), isTrue);
        expect(status.status(4), isTrue);
        expect(status.status(9), isFalse);
        expect(status.status(99), isFalse);
      },
    );
  });

  group('FavoriteStatus lifecycle', () {
    test('disabled or signed-out states do not request favorites', () async {
      final loader = _ControlledPages();
      final status = _status(loader);

      await status.refresh();
      status.setEnabled(true);
      await status.refresh();
      expect(loader.pages, isEmpty);
      expect(status.status(1), isNull);
      status.setEnabled(false);
      status.resetAccount(signedIn: true);
      await status.refresh();
      expect(loader.pages, isEmpty);
      expect(status.loading, isFalse);
    });

    test(
      'enabling and refreshing share one scan and complete toggles reuse it',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);
        status.setEnabled(true);
        final duplicate = status.refresh();

        expect(duplicate, same(scan));
        expect(loader.pages, [1]);
        loader.reply(0, _page([1], total: 1));
        await scan;
        status.setEnabled(true);
        status.setEnabled(false);
        status.setEnabled(false);
        status.setEnabled(true);

        expect(loader.pages, [1]);
        expect(status.status(1), isTrue);
        expect(status.status(99), isFalse);
        expect(status.loading, isFalse);
      },
    );

    test(
      'disabling before first response prevents later page requests',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        status.setEnabled(false);
        expect(status.loading, isFalse);
        loader.reply(0, _page([1], total: 3));
        await scan;
        await status.refresh();

        expect(loader.pages, [1]);
        expect(status.status(1), isNull);
        expect(status.status(99), isNull);
        expect(status.error, isNull);
      },
    );

    test(
      'disabling mid-scan keeps confirmations but ignores the pending page',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([1], total: 3));
        await loader.waitForCall(1);
        status.setEnabled(false);
        loader.reply(1, _page([2], total: 3));
        await scan;

        expect(loader.pages, [1, 2]);
        expect(status.loading, isFalse);
        expect(status.status(1), isTrue);
        expect(status.status(2), isNull);
        expect(status.status(99), isNull);

        status.setEnabled(true);
        final restarted = status.refresh();
        loader.reply(2, _page([3], total: 1));
        await restarted;
        expect(loader.pages, [1, 2, 1]);
        expect(status.status(1), isFalse);
        expect(status.status(2), isFalse);
        expect(status.status(3), isTrue);
      },
    );

    for (final fails in [false, true]) {
      test(
        'account switch ignores late ${fails ? 'failure' : 'response'}',
        () async {
          final loader = _ControlledPages();
          final status = _status(loader);
          final oldScan = _start(status);
          final oldToken = status.token;

          status.resetAccount(signedIn: true);
          final newScan = status.refresh();
          expect(status.token.account, isNot(oldToken.account));
          expect(loader.pages, [1, 1]);
          if (fails) {
            loader.fail(0, StateError('Old account failure'));
          } else {
            loader.reply(0, _page([100], total: 3));
          }
          await oldScan;
          status.observe(100, true, oldToken);
          status.commitMutation(100, true, oldToken);

          expect(loader.pages, [1, 1]);
          expect(status.status(100), isNull);
          expect(status.loading, isTrue);
          expect(status.error, isNull);
          loader.reply(1, _page([200], total: 1));
          await newScan;

          expect(status.status(100), isFalse);
          expect(status.status(200), isTrue);
          expect(status.loading, isFalse);
          expect(status.error, isNull);
        },
      );
    }

    test(
      'signing out clears confirmations and invalidates pending responses',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([1], total: 2));
        await loader.waitForCall(1);
        final oldToken = status.token;
        status.resetAccount();
        loader.reply(1, _page([2], total: 2));
        await scan;
        status.observe(1, true, oldToken);
        status.commitMutation(1, true, oldToken);
        await status.refresh();

        expect(loader.pages, [1, 2]);
        expect(status.status(1), isNull);
        expect(status.status(2), isNull);
        expect(status.loading, isFalse);
        expect(status.error, isNull);
      },
    );
  });

  group('FavoriteStatus observation ordering', () {
    test(
      'mutation started before an observation still wins when it completes',
      () {
        final loader = _ControlledPages();
        final status = _status(loader);
        status.resetAccount(signedIn: true);
        final mutationRequest = status.token;
        final albumRequest = status.token;

        status.observe(8, true, albumRequest);
        expect(status.status(8), isTrue);
        status.commitMutation(8, false, mutationRequest);

        expect(status.status(8), isFalse);
        expect(loader.pages, isEmpty);
      },
    );

    test('complete snapshot invalidates older observations for present and absent IDs', () async {
      final loader = _ControlledPages();
      final status = _status(loader);
      final scan = _start(status);
      final albumRequest = status.token;
      final pageRequest = status.token;

      loader.reply(0, _page([1], total: 1));
      await scan;
      expect(status.status(1), isTrue);
      expect(status.status(8), isFalse);
      status.observe(8, true, albumRequest);
      status.observe(1, false, pageRequest);

      expect(status.status(8), isFalse);
      expect(status.status(1), isTrue);
      // Fresh requests after the snapshot can still provide new observations.
      final freshRequest = status.token;
      status.observe(8, true, freshRequest);
      status.observe(10, true, freshRequest);
      expect(status.status(8), isTrue);
      expect(status.status(10), isTrue);
      expect(loader.pages, [1]);
    });

    for (final favorite in [false, true]) {
      test(
        'mutation completing after a snapshot wins with value=$favorite',
        () async {
          final loader = _ControlledPages();
          final status = _status(loader);
          status.resetAccount(signedIn: true);
          final mutationRequest = status.token;
          status.setEnabled(true);
          final scan = status.refresh();

          loader.reply(0, _page(favorite ? [] : [8], total: favorite ? 0 : 1));
          await scan;
          expect(status.status(8), !favorite);
          status.commitMutation(8, favorite, mutationRequest);

          expect(status.status(8), favorite);
          expect(loader.pages, [1]);
        },
      );
    }

    test(
      'scan snapshot replaces ordinary observations completed during loading',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([1, 2], total: 4));
        await loader.waitForCall(1);
        final pageRequest = status.token;
        status.observe(1, false, pageRequest);
        status.observe(3, false, pageRequest);
        status.observe(9, true, pageRequest);
        expect(status.status(1), isFalse);
        expect(status.status(3), isFalse);
        expect(status.status(9), isTrue);
        loader.reply(1, _page([2, 3], total: 4));
        await scan;

        expect(status.status(1), isTrue);
        expect(status.status(2), isTrue);
        expect(status.status(3), isTrue);
        expect(status.status(9), isFalse);
        expect(loader.pages, [1, 2]);
      },
    );

    test(
      'successful removal during scan wins over old page and snapshot',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([1, 2], total: 4));
        await loader.waitForCall(1);
        expect(status.status(1), isTrue);
        status.commitMutation(1, false, status.token);
        expect(status.status(1), isFalse);
        loader.reply(1, _page([1, 3], total: 4));
        await scan;

        expect(loader.pages, [1, 2]);
        expect(status.status(1), isFalse);
        expect(status.status(2), isTrue);
        expect(status.status(3), isTrue);
        expect(status.status(99), isFalse);
      },
    );

    test(
      'successful addition during scan survives an absent snapshot',
      () async {
        final loader = _ControlledPages();
        final status = _status(loader);
        final scan = _start(status);

        loader.reply(0, _page([1], total: 2));
        await loader.waitForCall(1);
        status.commitMutation(9, true, status.token);
        loader.reply(1, _page([2], total: 2));
        await scan;

        expect(status.status(9), isTrue);
        expect(status.status(1), isTrue);
        expect(status.status(2), isTrue);
        expect(status.status(99), isFalse);
      },
    );

    test('late album and page tokens cannot undo a newer mutation', () {
      final loader = _ControlledPages();
      final status = _status(loader);
      status.resetAccount(signedIn: true);
      final albumRequest = status.token;
      final pageRequest = status.token;
      final removalRequest = status.token;

      status.commitMutation(8, false, removalRequest);
      status.observe(8, true, albumRequest);
      status.observe(8, true, pageRequest);
      expect(status.status(8), isFalse);

      // A mutation of another ID must not invalidate this request's observation.
      status.observe(10, true, albumRequest);
      expect(status.status(10), isTrue);
      expect(status.status(8), isFalse);
      status.commitMutation(8, true, status.token);
      status.commitMutation(8, false, removalRequest);
      expect(status.status(8), isTrue);
      expect(loader.pages, isEmpty);
    });

    test('observeList coordinates response flags with local state safely', () {
      final loader = _ControlledPages();
      final status = _status(loader);
      status.resetAccount(signedIn: true);

      ComicSimple item(int id, {bool? isFavorite}) => ComicSimple(
        id: id,
        author: '',
        description: '',
        name: 'Comic $id',
        image: '',
        isFavorite: isFavorite,
        category: ComicSimpleCategory(),
        categorySub: ComicSimpleCategory(),
      );

      // Response with positive flag updates both true and false in one batch.
      var notifications = 0;
      status.addListener(() => notifications++);
      status.observeList([
        item(1, isFavorite: true),
        item(2, isFavorite: false),
        item(3),
      ], status.token);
      expect(status.status(1), isTrue);
      expect(status.status(2), isFalse);
      expect(status.status(3), isNull);
      expect(notifications, 1);

      // An all-false list (e.g. omitted upstream field defaulted to false)
      // must not wipe out confirmed favorites or invent false for unknowns.
      status.observeList([
        item(1, isFavorite: false),
        item(3, isFavorite: false),
      ], status.token);
      expect(status.status(1), isTrue);
      expect(status.status(3), isNull);

      // Newer local mutation outranks an in-flight list response.
      final listToken = status.token;
      status.commitMutation(1, false, status.token);
      status.observeList([
        item(1, isFavorite: true),
        item(4, isFavorite: true),
      ], listToken);
      expect(status.status(1), isFalse);
      expect(status.status(4), isTrue);
    });
  });
}
