import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/theme.dart';

Future<void> Function(String name, WidgetTester tester)? themeStateCheckpoint;

void main() {
  for (final dark in [false, true]) {
    for (final width in [360.0, 1100.0]) {
      testWidgets('control states ${dark ? 'dark' : 'light'} at $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var taps = 0;
        final appTheme = dark ? darkTheme : lightTheme;
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme,
            home: Scaffold(
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Control states',
                          style: appTheme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            FilledButton(
                              key: const Key('filled-enabled'),
                              onPressed: () => taps++,
                              child: const Text('Enabled'),
                            ),
                            const FilledButton(
                              key: Key('filled-disabled'),
                              onPressed: null,
                              child: Text('Disabled'),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ElevatedButton(
                              key: const Key('elevated-enabled'),
                              onPressed: () {},
                              child: const Text('Enabled'),
                            ),
                            const ElevatedButton(
                              key: Key('elevated-disabled'),
                              onPressed: null,
                              child: Text('Disabled'),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            OutlinedButton(
                              onPressed: () {},
                              child: const Text('Enabled'),
                            ),
                            const OutlinedButton(
                              onPressed: null,
                              child: Text('Disabled'),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton(
                              onPressed: () {},
                              child: const Text('Enabled'),
                            ),
                            const TextButton(
                              onPressed: null,
                              child: Text('Disabled'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text('On / Off / Disabled'),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Switch(value: true, onChanged: (_) {}),
                            Switch(value: false, onChanged: (_) {}),
                            const Switch(value: true, onChanged: null),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Checkbox(value: true, onChanged: (_) {}),
                            Checkbox(value: false, onChanged: (_) {}),
                            const Checkbox(value: true, onChanged: null),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            RadioGroup<int>(
                              groupValue: 1,
                              onChanged: (_) {},
                              child: const Radio<int>(value: 1),
                            ),
                            RadioGroup<int>(
                              groupValue: 1,
                              onChanged: (_) {},
                              child: const Radio<int>(value: 2),
                            ),
                            RadioGroup<int>(
                              groupValue: 1,
                              onChanged: (_) {},
                              child: const Radio<int>(value: 1, enabled: false),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final type in ['filled', 'elevated']) {
          Material surface(String state) => tester.widget<Material>(
            find
                .descendant(
                  of: find.byKey(Key('$type-$state')),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(surface('disabled').color, isNot(surface('enabled').color));
        }
        await tester.tap(find.byKey(const Key('filled-disabled')));
        expect(taps, 0);
        await tester.tap(find.byKey(const Key('filled-enabled')));
        expect(taps, 1);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await themeStateCheckpoint?.call(
          '${dark ? 'dark' : 'light'}-${width.toInt()}',
          tester,
        );
      });
    }
  }
}
