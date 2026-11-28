import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/DesktopAuthenticationScreen.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';

Future<void> Function(String name, WidgetTester tester)? passwordCheckpoint;

Future<void> _pumpPasswordScreen(
  WidgetTester tester,
  Widget screen, {
  Locale locale = const Locale('en'),
  bool dark = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(1100, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('password-visibility-preview'),
      child: MaterialApp(
        theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'current password starts concealed and can be explicitly revealed',
    (tester) async {
      await _pumpPasswordScreen(tester, const VerifyPassword());
      await tester.enterText(find.byType(TextField), 'Synthetic-password-42');
      var field = tester.widget<TextField>(find.byType(TextField));
      expect(field.obscureText, isTrue);
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      await passwordCheckpoint?.call('desktop-verify-masked-en', tester);

      await tester.tap(find.byTooltip('Show password'));
      await tester.pumpAndSettle();
      field = tester.widget<TextField>(find.byType(TextField));
      expect(field.obscureText, isFalse);
      expect(find.byTooltip('Hide password'), findsOneWidget);
      await passwordCheckpoint?.call('desktop-verify-revealed-en', tester);

      await tester.tap(find.byTooltip('Hide password'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('new and repeated passwords have independent localized toggles', (
    tester,
  ) async {
    await _pumpPasswordScreen(
      tester,
      const SetPassword(),
      locale: const Locale('zh'),
      dark: true,
    );
    await tester.enterText(
      find.byType(TextField).at(0),
      'Synthetic-password-42',
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      'Synthetic-password-42',
    );
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.obscureText, isTrue);
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
    }
    expect(find.byTooltip('显示密码'), findsNWidgets(2));
    await passwordCheckpoint?.call('desktop-set-masked-zh-dark', tester);

    await tester.tap(find.byTooltip('显示密码').first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).obscureText,
      isFalse,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('显示密码'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('隐藏密码'), findsNWidgets(2));
    await passwordCheckpoint?.call('desktop-set-revealed-zh-dark', tester);

    for (var index = 0; index < 2; index++) {
      await tester.tap(find.byTooltip('隐藏密码').first);
      await tester.pumpAndSettle();
    }
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.obscureText, isTrue);
    }
    expect(tester.takeException(), isNull);
  });
}
