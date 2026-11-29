import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/android_update_installer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('jmcomic3/update_installer');
  const installer = AndroidUpdateInstaller();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'install permission denial and grant are returned to the caller',
    () async {
      var allowed = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'requestInstallPermission');
        return allowed;
      });
      expect(await installer.requestPermission(), isFalse);
      allowed = true;
      expect(await installer.requestPermission(), isTrue);
    },
  );

  test('verified package path and digest reach the native installer and failures propagate', () async {
    final file = File('synthetic-update.apk');
    final hash = List.filled(64, 'a').join();
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'installVerifiedApk');
      expect(call.arguments, {'path': file.path, 'sha256': hash});
      throw PlatformException(code: 'invalid_update_package');
    });
    await expectLater(
      installer.install(file, hash),
      throwsA(isA<PlatformException>()),
    );
  });
}
