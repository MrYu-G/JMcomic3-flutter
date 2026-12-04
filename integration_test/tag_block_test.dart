import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/tag_block_test.dart' as tags;
import '../test/cover_navigation_test.dart' as covers;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const output = String.fromEnvironment('TAG_BLOCK_CAPTURE_DIR');
  if (output.isNotEmpty) {
    Future<void> capture(
      String name,
      WidgetTester tester,
      String boundaryKey,
    ) async {
      await tester.pump(const Duration(milliseconds: 250));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(ValueKey(boundaryKey)),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$output/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(
            bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          );
        } finally {
          image.dispose();
        }
      });
    }

    tags.tagBlockCheckpoint = (name, tester) =>
        capture(name, tester, 'tag-block-preview');
    covers.coverNavigationCheckpoint = (name, tester) =>
        capture(name, tester, 'cover-navigation-preview');
  }
  // Keep each suite's MethodChannel fixture hooks inside its own test group.
  group('tag blocking', tags.main);
  group('cover navigation', covers.main);
}
