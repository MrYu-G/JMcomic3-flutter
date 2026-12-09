import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/browse_pagination_test.dart' as browse;
import '../test/comment_pagination_layout_test.dart' as comments;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const output = String.fromEnvironment('BROWSE_CAPTURE_DIR');
  if (output.isNotEmpty) {
    Future<void> capture(String name, WidgetTester tester) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(
          ValueKey(
            name.startsWith('pagination-')
                ? 'comment-pagination-preview'
                : 'browse-pagination-preview',
          ),
        ),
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

    browse.browseCheckpoint = capture;
    comments.paginationCheckpoint = capture;
  }
  browse.main();
  comments.main();
}
