import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/network_api_host.dart';
import 'package:jmcomic3/screens/components/network_api_host_setting.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/network_host_dialog.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

Future<void> Function(String name, WidgetTester tester)? notificationCheckpoint;

const _channel = MethodChannel('methods');
const _bubble = ValueKey('feedback-bubble');

class _ApiFixture {
  Completer<void>? refreshGate;
  bool fail = false;
  int refreshCalls = 0;

  Future<String> handle(MethodCall call) async {
    final request = jsonDecode(call.arguments as String) as Map;
    Object data;
    var error = '';
    switch (request['method']) {
      case 'load_api_host':
        data = 'api.example.invalid';
      case 'load_api_host_list':
        data = <String>[];
      case 'ping_server':
        data = 120;
      case 'refresh_api_host_list':
        refreshCalls++;
        await refreshGate?.future;
        data = ['fresh.example.invalid'];
        if (fail) error = 'Synthetic refresh failure';
      default:
        throw StateError(
          'Unexpected notification operation: ${request['method']}',
        );
    }
    return jsonEncode({
      'error_message': error,
      'response_data': data is String ? data : jsonEncode(data),
    });
  }
}

Future<void> _pumpApp(
  WidgetTester tester, {
  bool dark = false,
  Locale locale = const Locale('en'),
  Size size = const Size(420, 900),
  Widget? home,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('notification-preview'),
      child: MaterialApp(
        theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home:
            home ??
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => chooseApiDialog<void>(context),
                    child: const Text('Open API routing'),
                  ),
                ),
              ),
            ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openApi(WidgetTester tester) async {
  await tester.tap(find.text('Open API routing'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byTooltip('Refresh list'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _ApiFixture fixture;
  setUp(() async {
    fixture = _ApiFixture();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, fixture.handle);
    await initApiHost();
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets(
    'API refresh reports above the open modal and prevents repeated requests',
    (tester) async {
      fixture.refreshGate = Completer<void>();
      await _pumpApp(tester);
      await _openApi(tester);
      await tester.tap(find.byTooltip('Refresh list'));
      await tester.pump();
      expect(find.byTooltip('Refreshing…'), findsOneWidget);
      final pendingRefresh = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Refreshing…',
      );
      expect(tester.widget<IconButton>(pendingRefresh).onPressed, isNull);
      await tester.tap(find.byTooltip('Refreshing…'));
      expect(fixture.refreshCalls, 1);
      fixture.refreshGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Routing list updated'), findsOneWidget);
      expect(find.text('fresh.example.invalid'), findsOneWidget);
      expect(find.byType(NetworkHostDialog), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        find.ancestor(of: find.byKey(_bubble), matching: find.byType(Scaffold)),
        findsNothing,
      );
      final semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byKey(_bubble),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.properties.liveRegion, isTrue);
      await notificationCheckpoint?.call(
        'api-refresh-success-above-modal',
        tester,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(NetworkHostDialog), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(_bubble), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'API refresh failure remains visible in dark mode and permits retry',
    (tester) async {
      fixture.fail = true;
      await _pumpApp(tester, dark: true, size: const Size(1100, 800));
      await _openApi(tester);
      await tester.tap(find.byTooltip('Refresh list'));
      await tester.pumpAndSettle();
      expect(find.text('Refresh failed'), findsOneWidget);
      expect(find.byType(NetworkHostDialog), findsOneWidget);
      await notificationCheckpoint?.call('api-refresh-failure-dark', tester);
      fixture.fail = false;
      await tester.tap(find.byTooltip('Refresh list'));
      await tester.pumpAndSettle();
      expect(find.text('Refresh failed'), findsNothing);
      expect(find.text('Routing list updated'), findsOneWidget);
      expect(fixture.refreshCalls, 2);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('closing API dialog during a refresh ignores late feedback', (
    tester,
  ) async {
    fixture.refreshGate = Completer<void>();
    await _pumpApp(tester);
    await _openApi(tester);
    await tester.tap(find.byTooltip('Refresh list'));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    fixture.refreshGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(_bubble), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'feedback escapes a nested navigator and cleans up on app disposal',
    (tester) async {
      late BuildContext nestedContext;
      await _pumpApp(
        tester,
        home: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) {
              nestedContext = context;
              return const Scaffold(body: Text('Nested page'));
            },
          ),
        ),
      );
      unawaited(
        showDialog<void>(
          context: nestedContext,
          builder: (_) => const AlertDialog(title: Text('Root modal')),
        ),
      );
      await tester.pumpAndSettle();
      defaultToast(nestedContext, 'Request complete');
      await tester.pumpAndSettle();
      final overlay = tester.state<OverlayState>(
        find
            .ancestor(of: find.byKey(_bubble), matching: find.byType(Overlay))
            .first,
      );
      expect(overlay, same(Overlay.of(nestedContext, rootOverlay: true)));
      expect(find.text('Root modal'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
