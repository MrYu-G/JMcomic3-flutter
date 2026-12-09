import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/basic/navigator.dart';
import 'package:jmcomic3/configs/download_thread_count.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/download_album_screen.dart';
import 'package:jmcomic3/screens/downloads_screen.dart';

class _Fixture {
  final navigator = GlobalKey<NavigatorState>();
  int status = 0;
  int polls = 0;
  Completer<void>? pending;
  bool removed = false;
  late bool detail;

  Map<String, Object> get album => {
    'id': 42,
    'name': 'Polling fixture',
    'author': '[]',
    'tags': '[]',
    'works': '[]',
    'dl_status': status,
    'image_count': 10,
    'dled_image_count': 3,
  };

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    final method = request['method'];
    Object? data = '';
    switch (method) {
      case 'all_downloads':
      case 'download_album_by_id':
        if (method == (detail ? 'download_album_by_id' : 'all_downloads'))
          polls++;
        data = method == 'all_downloads'
            ? (removed ? <Object>[] : [album])
            : removed
            ? null
            : album;
        // Native work can finish before its response reaches the visible route.
        await pending?.future;
      case 'download_by_id':
        data = {
          'album': {'id': 42, 'name': 'Polling fixture'},
          'chapters': [
            {'id': 420, 'name': 'Chapter', 'sort': '1'},
          ],
        };
      case 'find_view_log':
        data = null;
      case 'load_download_thread':
        data = '2';
      case 'get_effective_download_dir':
        data = 'D:/synthetic-downloads';
      case 'jm_3x4_cover':
        return jsonEncode({
          'error_message': 'Synthetic missing cover',
          'response_data': '',
        });
    }
    return jsonEncode({
      'error_message': '',
      'response_data': data is String ? data : jsonEncode(data),
    });
  }
}

Future<_Fixture> _mount(WidgetTester tester, bool detail) async {
  final fixture = _Fixture()..detail = detail;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('methods'),
    fixture.handle,
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    messenger.setMockMethodCallHandler(const MethodChannel('methods'), null);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
  await initDownloadThreadCount();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: fixture.navigator,
      navigatorObservers: [routeObserver],
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: detail
          ? DownloadAlbumScreen(DownloadAlbum.fromJson(fixture.album))
          : const DownloadsScreen(),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final detail in [false, true]) {
    testWidgets(
      '${detail ? 'detail' : 'list'} polls only while visible and active',
      (tester) async {
        final fixture = await _mount(tester, detail);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        final visibleCalls = fixture.polls;
        expect(visibleCalls, greaterThan(0));

        fixture.navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Covering route')),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 8));
        expect(fixture.polls, visibleCalls);
        fixture.navigator.currentState!.pop();
        await tester.pumpAndSettle();
        expect(fixture.polls, visibleCalls + 1);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump(const Duration(seconds: 8));
        expect(fixture.polls, visibleCalls + 1);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(fixture.polls, visibleCalls + 2);

        fixture.status = 1;
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        final completedCalls = fixture.polls;
        await tester.pump(const Duration(seconds: 8));
        expect(fixture.polls, completedCalls);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 8));
        expect(fixture.polls, completedCalls);
        expect(tester.takeException(), isNull);
      },
    );

    for (final removed in [false, true]) {
      testWidgets(
        '${detail ? 'detail' : 'list'} rereads after returning during an old ${removed ? 'missing' : 'paused'} response',
        (tester) async {
          final fixture = await _mount(tester, detail);
          fixture.status = 4;
          fixture.removed = removed;
          fixture.pending = Completer<void>();
          await tester.pump(const Duration(seconds: 2));
          final pendingCalls = fixture.polls;
          fixture.navigator.currentState!.push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Covering route')),
            ),
          );
          await tester.pumpAndSettle();
          fixture.status = 0;
          fixture.removed = false;
          fixture.navigator.currentState!.pop();
          await tester.pumpAndSettle();
          expect(fixture.polls, pendingCalls);

          fixture.pending!.complete();
          await tester.pumpAndSettle();
          expect(fixture.polls, pendingCalls + 1);
          expect(find.text('Downloading'), findsOneWidget);
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(fixture.polls, pendingCalls + 2);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'hidden detail cannot pop the covering route after a pending read',
    (tester) async {
      final fixture = await _mount(tester, true);
      fixture.removed = true;
      fixture.pending = Completer<void>();
      await tester.pump(const Duration(seconds: 2));
      fixture.navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Covering route')),
        ),
      );
      await tester.pumpAndSettle();
      fixture.pending!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Covering route'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
