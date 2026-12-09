import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/download_selection_layout_test.dart' as download_regressions;
import '../test/download_detail_refresh_test.dart' as offline_regressions;
import '../test/notification_feedback_test.dart' as notification_regressions;
import '../test/update_ui_test.dart' as update_regressions;
import '../test/legacy_material_boundary_test.dart' as legacy_regressions;

// Reuse the behavior assertions on a native Flutter engine. These suites mock
// every backend operation with synthetic fixtures before rendering their UI.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const output = String.fromEnvironment('DOWNLOAD_CAPTURE_DIR');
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
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) throw StateError('Empty download capture: $name');
          final file = File('$output/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(
            png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          );
        } finally {
          image.dispose();
        }
      });
    }

    download_regressions.downloadCheckpoint = (name, tester) =>
        capture(name, tester, 'download-selection-preview');
    offline_regressions.downloadDetailCheckpoint = (name, tester) =>
        capture(name, tester, 'download-detail-preview');
    notification_regressions.notificationCheckpoint = (name, tester) =>
        capture(name, tester, 'notification-preview');
    update_regressions.updateCheckpoint = (name, tester) =>
        capture(name, tester, 'update-preview');
    legacy_regressions.legacyMaterialCheckpoint = (name, tester) =>
        capture(name, tester, legacy_regressions.legacyMaterialPreview.value);
  }
  group('Download selection', download_regressions.main);
  group('Offline chapter details', offline_regressions.main);
  group('Notification feedback', notification_regressions.main);
  group('Update notifications', update_regressions.main);
  group('Legacy component styling', legacy_regressions.main);
}
