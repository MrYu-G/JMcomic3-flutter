import 'dart:async';
import 'dart:io';

import 'package:filesystem_picker/filesystem_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/legacy_material_boundary.dart';
import 'package:jmcomic3/screens/components/update_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Native regression captures the same states asserted by these behavior tests.
Future<void> Function(String name, WidgetTester tester)?
legacyMaterialCheckpoint;

const legacyMaterialPreview = ValueKey('legacy-material-preview');
const _openPicker = ValueKey('open-filesystem-picker');

Widget _app(ThemeData theme, Widget home) => MaterialApp(
  theme: theme,
  locale: const Locale('en'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => RepaintBoundary(
    key: legacyMaterialPreview,
    child: legacyMaterialBoundary(context, child),
  ),
  home: home,
);

Iterable<TextSpan> _textSpans(InlineSpan span) sync* {
  if (span is TextSpan) {
    yield span;
    for (final child in span.children ?? const <InlineSpan>[]) {
      yield* _textSpans(child);
    }
  }
}

void main() {
  late String originalTheme;
  setUp(() {
    originalTheme = app_theme.theme;
    app_theme.theme = '0';
  });
  tearDown(() => app_theme.theme = originalTheme);

  for (final dark in [false, true]) {
    final appearance = dark ? 'dark' : 'light';
    testWidgets(
      'filesystem picker keeps app styling and selection in $appearance',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('jm3-legacy-picker-');
        addTearDown(() => root.deleteSync(recursive: true));
        final file = File('${root.path}${Platform.pathSeparator}fixture.jmi')
          ..writeAsStringSync('synthetic import fixture');
        File('${root.path}${Platform.pathSeparator}hidden.txt')
            .writeAsStringSync('filtered fixture');
        Directory('${root.path}${Platform.pathSeparator}Archives').createSync();
        final theme = (dark ? app_theme.darkTheme : app_theme.lightTheme)
            .copyWith(platform: TargetPlatform.android);
        final selections = <String?>[];
        late Completer<void> listingStarted;
        late Future<void> selectionRecorded;
        await tester.pumpWidget(
          _app(
            theme,
            Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    key: _openPicker,
                    onPressed: () {
                      listingStarted = Completer<void>();
                      selectionRecorded = FilesystemPicker.open(
                        title: 'Select file',
                        rootName: 'Storage',
                        context: context,
                        rootDirectory: root,
                        fsType: FilesystemType.file,
                        folderIconColor: theme.colorScheme.primary,
                        allowedExtensions: const ['.zip', '.jmi'],
                        fileTileSelectMode: FileTileSelectMode.wholeTile,
                        itemFilter: (_, _, _) {
                          if (!listingStarted.isCompleted) {
                            listingStarted.complete();
                          }
                          return true;
                        },
                      ).then(selections.add);
                    },
                    child: const Text('Open import'),
                  ),
                ),
              ),
            ),
          ),
        );

        Future<void> openPicker() async {
          // Start filesystem I/O in the real async zone and await the package's
          // actual listing future before settling its route/ink animations.
          await tester.runAsync(() async {
            await tester.tap(find.byKey(_openPicker));
            await tester.pump();
            await listingStarted.future.timeout(const Duration(seconds: 5));
            await tester.pump();
            final listing = tester
                .widget<FutureBuilder<List<FileSystemEntity>>>(
                  find.byWidgetPredicate(
                    (widget) => widget is FutureBuilder<List<FileSystemEntity>>,
                  ),
                );
            await listing.future!.timeout(const Duration(seconds: 5));
          });
          await tester.pumpAndSettle();
        }

        await openPicker();
        expect(find.text('fixture.jmi'), findsOneWidget);
        expect(find.text('Archives'), findsOneWidget);
        expect(find.text('hidden.txt'), findsNothing);
        final pickerContext = tester.element(find.byType(FilesystemPicker));
        final topBar = const FilesystemPickerTheme().getTopBar(pickerContext);
        expect(topBar.getElevation(pickerContext), 0);
        expect(topBar.getScrolledUnderElevation(pickerContext), 0);
        expect(
          topBar.getSystemOverlayStyle(pickerContext),
          theme.appBarTheme.systemOverlayStyle,
        );
        expect(
          topBar.getBackgroundColor(pickerContext),
          theme.colorScheme.surface,
        );
        expect(
          topBar.getForegroundColor(pickerContext),
          theme.colorScheme.onSurface,
        );
        final appBar = find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == 'AppBar',
        );
        expect(
          tester.getSize(appBar).height,
          100 + MediaQuery.paddingOf(pickerContext).top,
        );
        final title = tester.widget<Text>(find.text('Select file'));
        expect(title.style?.fontSize, 16);
        expect(title.style?.color, theme.colorScheme.onSurface);
        final closeIcon = find.byIcon(Icons.close);
        expect(tester.getSize(closeIcon), const Size(22, 22));
        final breadcrumb = find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == 'TextButton',
        );
        final breadcrumbClip = tester.widget<PhysicalShape>(
          find.descendant(
            of: breadcrumb,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is PhysicalShape &&
                  widget.clipper is ShapeBorderClipper,
            ),
          ),
        );
        final shape = (breadcrumbClip.clipper as ShapeBorderClipper).shape;
        expect(shape, isA<RoundedRectangleBorder>());
        expect(
          (shape as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(10),
        );
        await legacyMaterialCheckpoint?.call(
          'legacy-picker-$appearance',
          tester,
        );

        await tester.tap(closeIcon);
        await tester.pumpAndSettle();
        await tester.runAsync(() => selectionRecorded);
        expect(selections, [null]);
        expect(find.byType(FilesystemPicker), findsNothing);
        await openPicker();
        final press = await tester.startGesture(
          tester.getCenter(find.text('fixture.jmi')),
        );
        // Sample the ripple after tap-down recognition while the pointer stays
        // pressed; selection must happen only when it is released.
        await tester.pump(const Duration(milliseconds: 150));
        expect(selections, [null]);
        await legacyMaterialCheckpoint?.call(
          'legacy-picker-pressed-$appearance',
          tester,
        );
        await press.up();
        await tester.pumpAndSettle();
        await tester.runAsync(() => selectionRecorded);
        expect(selections, [null, file.absolute.path]);
        expect(find.byType(FilesystemPicker), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'release notes keep inline and fenced code colors in $appearance',
      (tester) async {
        final theme = dark ? app_theme.darkTheme : app_theme.lightTheme;
        await tester.pumpWidget(
          _app(
            theme,
            const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(24),
                child: ReleaseNotes(
                  body: 'Inline `inline_code`.\n\n```\nblock_code\n```',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final spans = tester.allRenderObjects
            .whereType<RenderEditable>()
            .toSet()
            .expand((render) => _textSpans(render.text!));
        for (final code in ['inline_code', 'block_code']) {
          final span = spans.where((span) => span.text == code).single;
          expect(span.style?.backgroundColor, theme.cardTheme.color);
          expect(span.style?.fontFamily, 'monospace');
        }
        final block = tester.widget<Container>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.clipBehavior == Clip.hardEdge &&
                widget.decoration is BoxDecoration,
          ),
        );
        final decoration = block.decoration! as BoxDecoration;
        expect(decoration.color, theme.cardTheme.color);
        expect(decoration.borderRadius, BorderRadius.circular(2));
        await legacyMaterialCheckpoint?.call(
          'legacy-markdown-$appearance',
          tester,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
