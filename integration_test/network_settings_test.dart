import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/network_api_host_cancel_test.dart' as api_regressions;
import '../test/network_cdn_host_test.dart' as cdn_regressions;
import '../test/proxy_credential_display_test.dart' as proxy_regressions;
import '../test/android_display_mode_setting_test.dart' as display_regressions;

// The same asserted host/proxy interactions run on a native Flutter engine.
// Every backend call uses deterministic fixtures, including failed probes.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.allMessagesHandler = (channel, handler, message) {
    if (channel == 'methods' && handler == null) {
      throw StateError(
        'Network settings fixture is missing its methods handler',
      );
    }
    return handler != null
        ? handler(message)
        : messenger.delegate.send(channel, message);
  };
  const output = String.fromEnvironment('NETWORK_CAPTURE_DIR');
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
          if (png == null) throw StateError('Empty network capture: $name');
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

    api_regressions.apiHostCheckpoint = (name, tester) =>
        capture(name, tester, 'api-host-preview');
    cdn_regressions.cdnHostCheckpoint = (name, tester) =>
        capture(name, tester, 'cdn-host-preview');
    proxy_regressions.proxyCheckpoint = (name, tester) =>
        capture(name, tester, 'proxy-credential-preview');
    display_regressions.displayModeCheckpoint = (name, tester) =>
        capture(name, tester, 'display-mode-preview');
  }
  group('API routing', api_regressions.main);
  group('Image routing', cdn_regressions.main);
  group('Proxy settings', proxy_regressions.main);
  group('Refresh rate setting', display_regressions.main);
}
