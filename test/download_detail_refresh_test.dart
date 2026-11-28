import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/comic_reader_screen.dart';
import 'package:jmcomic3/screens/download_album_screen.dart';

const _channel = MethodChannel('methods');
final _album = DownloadAlbum.fromJson({
  'id': 72001,
  'name': 'Offline fixture',
  'author': '[]',
  'tags': '[]',
  'works': '[]',
  'dl_status': 1,
  'image_count': 2,
  'dled_image_count': 2,
});

class _Observer extends NavigatorObserver {
  Route<dynamic>? last;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) last = route;
  }
}

class _Fixture {
  final observer = _Observer();
  final navigator = GlobalKey<NavigatorState>();
  var chapters = [
    {'id': 72101, 'name': 'First', 'sort': '1'},
    {'id': 72102, 'name': 'Second', 'sort': '2'},
  ];
  int chapter = 72101;
  int page = 0;
  int histories = 0;
  int details = 0;

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    Object? data;
    switch (request['method']) {
      case 'download_by_id':
        details++;
        data = {
          'album': {
            'id': 72001,
            'name': 'Offline fixture',
            'author': [],
            'tags': [],
            'works': [],
          },
          'chapters': chapters,
        };
      case 'find_view_log':
        histories++;
        data = {
          'id': 72001,
          'name': 'Offline fixture',
          'last_view_chapter_id': chapter,
          'last_view_page': page,
          'last_view_time': 0,
        };
      case 'download_album_by_id':
        data = _album.toJson();
      case 'jm_3x4_cover':
        return jsonEncode({
          'error_message': 'Synthetic missing cover',
          'response_data': '',
        });
      default:
        throw StateError('Unexpected operation ${request['method']}');
    }
    return jsonEncode({'error_message': '', 'response_data': jsonEncode(data)});
  }
}

Future<_Fixture> _prepare(WidgetTester tester) async {
  final fixture = _Fixture();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, fixture.handle);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    messenger.setMockMethodCallHandler(_channel, null);
  });
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: fixture.navigator,
      navigatorObservers: [fixture.observer],
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: DownloadAlbumScreen(_album),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'returning from offline reader reloads history for the next reader entry',
    (tester) async {
      final fixture = await _prepare(tester);
      await tester.tap(find.text('Continue reading'));
      final first = (fixture.observer.last as MaterialPageRoute).builder(
        tester.element(find.byType(DownloadAlbumScreen)),
      ) as ComicReaderScreen;
      expect(first.chapterId, 72101);
      expect(first.initRank, 0);
      fixture.chapter = 72102;
      fixture.page = 5;
      fixture.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(fixture.histories, 2);
      expect(fixture.details, 2);
      await tester.tap(find.text('Continue reading'));
      final second = (fixture.observer.last as MaterialPageRoute).builder(
        tester.element(find.byType(DownloadAlbumScreen)),
      ) as ComicReaderScreen;
      expect(second.chapterId, 72102);
      expect(second.initRank, 5);
      fixture.navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('returning from online details reloads newly added chapters', (
    tester,
  ) async {
    final fixture = await _prepare(tester);
    await tester.tap(find.byIcon(Icons.settings_ethernet_outlined));
    fixture.chapters = [
      ...fixture.chapters,
      {'id': 72103, 'name': 'Third', 'sort': '3'},
    ];
    fixture.navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('3 - Third'), findsOneWidget);
    expect(fixture.details, 2);
    expect(fixture.histories, 2);
    expect(tester.takeException(), isNull);
  });
}
