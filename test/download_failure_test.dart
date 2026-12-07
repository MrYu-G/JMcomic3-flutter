import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/configs/theme.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/comic_download_screen.dart';
import 'package:jmcomic3/screens/components/comic_download_card.dart';

Future<void> Function(String name, WidgetTester tester)? failureCheckpoint;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'optional errors preserve old data, status and create/export payloads',
    () {
      final albumData = <String, dynamic>{
        'id': 42,
        'name': 'Fixture',
        'dl_status': 0,
      };
      final detailData = <String, dynamic>{
        'album': albumData,
        'chapters': <Object>[],
      };
      expect(DownloadAlbum.fromJson(albumData).lastError, isNull);
      expect(DownloadCreate.fromJson(detailData).lastError, isNull);
      for (final kind in ['chapter', 'image', 'storage', 'future_kind']) {
        final error = {'kind': kind, 'chapter_id': 420};
        final album = DownloadAlbum.fromJson({
          ...albumData,
          'last_error': error,
        });
        final detail = DownloadCreate.fromJson({
          ...detailData,
          'last_error': error,
        });
        expect(album.dlStatus, 0);
        expect(album.shouldAutoRefreshStatus, isTrue);
        expect(album.lastError?.kind.name, kind == 'future_kind' ? null : kind);
        expect(detail.lastError?.chapterId, kind == 'future_kind' ? null : 420);
        expect(album.toJson(), DownloadAlbum.fromJson(albumData).toJson());
        expect(detail.toJson(), DownloadCreate.fromJson(detailData).toJson());
      }
    },
  );

  for (final compact in [true, false]) {
    for (final chapter in [false, true]) {
      testWidgets(
        '${chapter ? 'chapter' : 'cards'} short reasons fit ${compact ? 'compact Chinese' : 'expanded English'}',
        (tester) async {
          final messenger =
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(const MethodChannel('methods'), (
            call,
          ) async {
            final request = jsonDecode(call.arguments as String) as Map;
            if (request['method'] == 'download_by_id') {
              return jsonEncode({
                'error_message': '',
                'response_data': jsonEncode({
                  'album': {'id': 42, 'name': '山海之间 · Reading fixture'},
                  'chapters': [
                    {
                      'id': 420,
                      'name': '第一章 · First chapter',
                      'sort': '1',
                      'dl_status': 2,
                    },
                  ],
                  'last_error': {'kind': 'image', 'chapter_id': 420},
                }),
              });
            }
            return jsonEncode({
              'error_message': 'Synthetic missing cover',
              'response_data': '',
            });
          });
          await tester.binding.setSurfaceSize(
            compact ? const Size(320, 720) : const Size(1100, 800),
          );
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox.shrink());
            messenger.setMockMethodCallHandler(
              const MethodChannel('methods'),
              null,
            );
            await tester.binding.setSurfaceSize(null);
          });
          final screen = chapter
              ? ComicDownloadScreen(
                  AlbumResponse.fromJson({
                    'id': 42,
                    'name': '山海之间 · Reading fixture',
                    'author': <String>[],
                    'images': <String>[],
                    'description': '',
                    'total_views': 0,
                    'likes': 0,
                    'series': [
                      {'id': 420, 'name': '第一章 · First chapter', 'sort': '1'},
                    ],
                    'series_id': 42,
                    'comment_total': 0,
                    'tags': <String>[],
                    'works': <String>[],
                    'related_list': <Object>[],
                    'liked': false,
                    'is_favorite': false,
                  }),
                )
              : Scaffold(
                  body: ListView(
                    children: [
                      for (final kind in ['chapter', 'image', 'storage'])
                        ComicDownloadCard(
                          DownloadAlbum.fromJson({
                            'id': 42,
                            'name': '山海之间 · Reading fixture',
                            'dl_status': kind == 'storage' ? 0 : 2,
                            'image_count': 10,
                            'dled_image_count': 3,
                            'last_error': {'kind': kind, 'chapter_id': 420},
                          }),
                        ),
                    ],
                  ),
                );
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: compact ? lightTheme : darkTheme,
              locale: Locale(compact ? 'zh' : 'en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(compact ? 1.6 : 1)),
                child: RepaintBoundary(
                  key: const ValueKey('download-failure-preview'),
                  child: child!,
                ),
              ),
              home: screen,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.text(compact ? '图片下载失败' : 'Image download failed'),
            findsOneWidget,
          );
          if (!chapter) {
            expect(
              find.text(compact ? '章节信息加载失败' : 'Could not load chapters'),
              findsOneWidget,
            );
            expect(
              find.text(
                compact
                    ? '下载中 · 进度保存失败'
                    : 'Downloading · Could not save progress',
              ),
              findsOneWidget,
            );
          }
          expect(tester.takeException(), isNull);
          await failureCheckpoint?.call(
            '${chapter ? 'chapter' : 'cards'}-${compact ? 'compact-zh' : 'expanded-en'}',
            tester,
          );
        },
      );
    }
  }
}
