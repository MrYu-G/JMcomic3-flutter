import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:jmcomic3/basic/desktop.dart';

const _eventTimeout = Duration(seconds: 10);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'native host resize saves logical size until desktop listener stops',
    (tester) async {
      // Keep app startup and Rust storage out of this test while exercising
      // the real Win32 runner over MethodChannel('methods').
      final writes = <Map<String, String>>[];
      final saved = Completer<void>();

      addTearDown(onDesktopStop);

      await tester.pumpWidget(const SizedBox.expand());
      final initial = await getDesktopWindowSize();
      expect(
        initial,
        isNotNull,
        reason: 'The native Windows host window must be available.',
      );
      final original = initial!;
      final originalPixels = tester.view.physicalSize;
      final scale = tester.view.devicePixelRatio;
      expect(original.width, greaterThan(640));
      expect(original.height, greaterThan(480));

      // Win32 SetWindowPos rounds logical requests to physical pixels.
      Size rounded(Size size) => Size(
        (size.width * scale).round() / scale,
        (size.height * scale).round() / scale,
      );
      final firstSize = rounded(
        Size(original.width - 64, original.height - 48),
      );
      final secondSize = rounded(
        Size(original.width - 32, original.height - 24),
      );

      try {
        onDesktopStart(
          saveProperty: (key, value) async {
            writes.add({'k': key, 'v': value});
            if (key == 'window_height' && !saved.isCompleted) {
              saved.complete();
            }
          },
        );
        await setDesktopWindowSize(firstSize);
        await saved.future.timeout(_eventTimeout);
        await tester.pump();

        expect(await getDesktopWindowSize(), firstSize);
        expect(tester.view.devicePixelRatio, scale);
        expect(
          tester.view.physicalSize - originalPixels,
          Offset(
            ((firstSize.width - original.width) * scale).roundToDouble(),
            ((firstSize.height - original.height) * scale).roundToDouble(),
          ),
        );
        expect(writes, [
          {'k': 'window_width', 'v': '${firstSize.width.toInt()}'},
          {'k': 'window_height', 'v': '${firstSize.height.toInt()}'},
        ]);

        onDesktopStop();
        writes.clear();
        await setDesktopWindowSize(secondSize);
        await tester.pump();

        expect(await getDesktopWindowSize(), secondSize);
        expect(
          tester.view.physicalSize - originalPixels,
          Offset(
            ((secondSize.width - original.width) * scale).roundToDouble(),
            ((secondSize.height - original.height) * scale).roundToDouble(),
          ),
        );
        expect(writes, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        onDesktopStop();
        final current = await getDesktopWindowSize();
        if (current != null && current != original) {
          await setDesktopWindowSize(original);
          await tester.pump();
          expect(await getDesktopWindowSize(), original);
        }
      }
    },
    skip: !Platform.isWindows,
  );
}
