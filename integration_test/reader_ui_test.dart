import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/reader_info_bar_test.dart' as info_regressions;
import '../test/reader_quiet_mode_setting_test.dart' as quiet_regressions;
import '../test/reader_regression_test.dart' as reader_regressions;

// Native rendering and reader interaction use synthetic backend/image fixtures.
// The long virtual-time polling checks stay in the widget test suite; this
// native runner covers real layouts and toggling without multi-minute sleeps.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  // A fixture lost during native test setup must fail, never invoke the real
  // backend or write a preference to the app's store.
  messenger.allMessagesHandler = (channel, handler, message) {
    if (channel == 'methods' && handler == null) {
      throw StateError('Reader fixture is missing its methods handler');
    }
    return handler != null
        ? handler(message)
        : messenger.delegate.send(channel, message);
  };
  info_regressions.runReaderInfoBarPollingTests = false;
  const output = String.fromEnvironment('READER_UI_CAPTURE_DIR');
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
          if (png == null) throw StateError('Empty reader capture: $name');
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

    reader_regressions.readerCheckpoint = (name, tester) =>
        capture(name, tester, 'reader-regression-surface');
    info_regressions.readerInfoBarCheckpoint = (name, tester) =>
        capture(name, tester, 'reader-info-bar-surface');
    quiet_regressions.quietModeCheckpoint = (name, tester) =>
        capture(name, tester, 'quiet-mode-setting-surface');
  }
  group('Reader', reader_regressions.main);
  group('Reader status bar', info_regressions.main);
  group('Quiet reading settings', quiet_regressions.main);
}
