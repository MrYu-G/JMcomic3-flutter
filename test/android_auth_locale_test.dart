import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/Authentication.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final language in ['en', 'zh']) {
    testWidgets('biometric labels follow $language app locale', (tester) async {
      Map<dynamic, dynamic>? labels;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(const MethodChannel('methods'), (
        call,
      ) async {
        expect(call.method, 'verifyAuthentication');
        labels = call.arguments as Map;
        return true;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('methods'),
          null,
        ),
      );
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('en'), Locale('zh')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (value) {
              context = value;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(await verifyNativeAuthentication(context), isTrue);
      expect(labels, {
        'title': language == 'en' ? 'Verify identity' : '验证身份',
        'description': language == 'en'
            ? 'Please verify your identity'
            : '需要验证您的身份',
        'cancelLabel': language == 'en' ? 'Cancel' : '取消',
      });
    });
  }
}
