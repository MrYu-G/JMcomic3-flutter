import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/configs/network_cdn_host.dart';
import 'package:jmcomic3/screens/components/network_cdn_host_setting.dart';
import 'package:jmcomic3/configs/theme.dart' as app_theme;
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/network_host_dialog.dart';

const _channel = MethodChannel('methods');
const _initialHost = 'cdn.example.invalid';
const _backendHosts = [
  'cdn-one.example.invalid',
  'cdn-two.example.invalid',
  'cdn-three.example.invalid',
  _initialHost,
];

Future<void> Function(String name, WidgetTester tester)? cdnHostCheckpoint;

Future<void> _openChooser(
  WidgetTester tester, {
  Size size = const Size(1000, 1200),
  bool dark = false,
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool settle = true,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('cdn-host-preview'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? app_theme.darkTheme : app_theme.lightTheme,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => chooseCdnHost(context),
              child: const Text('Open routing'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open routing'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _openManualEditor(
  WidgetTester tester, {
  bool capture = false,
}) async {
  await _openChooser(tester);
  if (capture) await cdnHostCheckpoint?.call('cdn-chooser-wide', tester);
  await tester.ensureVisible(find.text('Manual input'));
  await tester.tap(find.text('Manual input'));
  await tester.pumpAndSettle();
  expect(find.byType(AlertDialog), findsOneWidget);
  if (capture) await cdnHostCheckpoint?.call('cdn-manual-wide', tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> savedHosts;
  late String loadedHost;
  late bool failHostList;
  late bool failSave;
  Completer<void>? saveGate;
  late String apiHost;
  late String imageHost;
  late List<String> backendHosts;
  late int optionsCalls;
  Completer<void>? optionsGate;
  late Future<int> Function(String host) probe;

  setUp(() async {
    savedHosts = [];
    loadedHost = _initialHost;
    failHostList = false;
    failSave = false;
    saveGate = null;
    apiHost = 'api.example.invalid';
    imageHost = '';
    backendHosts = [..._backendHosts];
    optionsCalls = 0;
    optionsGate = null;
    probe = (_) async => 120;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final request = jsonDecode(call.arguments as String) as Map;
          final String response;
          switch (request['method']) {
            case 'load_cdn_host':
              response = loadedHost;
            case 'load_cdn_host_options':
              optionsCalls++;
              await optionsGate?.future;
              if (failHostList) throw StateError('Synthetic host list failure');
              response = jsonEncode({
                'hosts': backendHosts,
                'api_host': apiHost,
                'img_host': imageHost,
              });
            case 'ping_cdn':
              response = '${await probe(request['params'] as String)}';
            case 'save_cdn_host':
              savedHosts.add(request['params'] as String);
              await saveGate?.future;
              if (failSave) {
                return jsonEncode({
                  'error_message': 'Synthetic save failure',
                  'response_data': '',
                });
              }
              response = '';
            default:
              throw StateError('Unexpected method: ${request['method']}');
          }
          return jsonEncode({'error_message': '', 'response_data': response});
        });
    await initCdnHost();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  for (final fail in [false, true]) {
    testWidgets(
      'CDN publishes a pending selection only on save success: $fail',
      (tester) async {
        failSave = fail;
        saveGate = Completer<void>();
        await _openManualEditor(tester);
        const host = 'pending-cdn.example.invalid';
        await tester.enterText(find.byType(TextField), host);
        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(savedHosts, [host]);
        expect(currentCdnHostName, _initialHost);
        expect(cdnHostCandidates, isNot(contains(host)));
        saveGate!.complete();
        await tester.pumpAndSettle();
        expect(currentCdnHostName, fail ? _initialHost : host);
        expect(cdnHostCandidates.contains(host), !fail);
        expect(
          find.text('Could not save route. Retry.'),
          fail ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 2));
      },
    );
  }

  testWidgets(
    'CDN reloads current API provenance and shares automatic probes',
    (tester) async {
      imageHost = _backendHosts.first;
      final probed = <String>[];
      probe = (host) async {
        probed.add(host);
        return 120;
      };
      expect(optionsCalls, 0);
      await _openChooser(tester);
      expect(optionsCalls, 1);
      expect(find.text('Current API'), findsOneWidget);
      expect(find.text('All routes'), findsOneWidget);
      expect(find.text(apiHost), findsOneWidget);
      expect(probed, unorderedEquals(_backendHosts));
      final current = find.byKey(Key('CDN:current-api:$imageHost'));
      final allRoutes = find.byKey(Key('CDN:$imageHost'));
      expect(
        find.descendant(of: current, matching: find.text('120 ms')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: allRoutes, matching: find.text('120 ms')),
        findsOneWidget,
      );
      expect(savedHosts, isEmpty);
      await cdnHostCheckpoint?.call('cdn-current-api-wide', tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      apiHost = 'new-api.example.invalid';
      imageHost = 'new-image.example.invalid';
      probed.clear();
      await tester.tap(find.text('Open routing'));
      await tester.pumpAndSettle();
      expect(optionsCalls, 2);
      expect(find.text(apiHost), findsOneWidget);
      expect(find.byKey(Key('CDN:current-api:$imageHost')), findsOneWidget);
      expect(
        find.byKey(Key('CDN:current-api:${_backendHosts.first}')),
        findsNothing,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(Key('CDN:current-api:$imageHost')),
          matching: find.text(imageHost),
        ),
      );
      await tester.pumpAndSettle();
      expect(savedHosts, [imageHost]);
      expect(probed, unorderedEquals([..._backendHosts, imageHost]));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CDN loading and failure retain candidates without stale API provenance',
    (tester) async {
      imageHost = _backendHosts.first;
      await _openChooser(tester, size: const Size(390, 844), dark: true);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      apiHost = 'changed-api.example.invalid';
      imageHost = 'changed-image.example.invalid';
      optionsGate = Completer<void>();
      failHostList = true;
      await tester.tap(find.text('Open routing'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Loading…'), findsOneWidget);
      expect(find.text('api.example.invalid'), findsNothing);
      expect(find.byKey(Key('CDN:${_backendHosts.first}')), findsOneWidget);
      await cdnHostCheckpoint?.call('cdn-loading-compact-dark', tester);
      optionsGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      expect(
        find.byKey(Key('CDN:current-api:${_backendHosts.first}')),
        findsNothing,
      );
      expect(find.byKey(Key('CDN:${_backendHosts.first}')), findsOneWidget);
      expect(find.text('api.example.invalid'), findsNothing);
      await cdnHostCheckpoint?.call('cdn-failed-compact-dark', tester);
      failHostList = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('CDN:current-api:$imageHost')), findsOneWidget);
      expect(find.text(apiHost), findsOneWidget);
      expect(savedHosts, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('CDN missing API image route keeps all candidates usable', (
    tester,
  ) async {
    await _openChooser(tester);
    expect(find.text('No image route available'), findsOneWidget);
    expect(find.byType(NetworkHostOption), findsNWidgets(_backendHosts.length));
    await tester.tap(find.text(_initialHost));
    await tester.pumpAndSettle();
    expect(savedHosts, [_initialHost]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing CDN options request ignores its late response', (
    tester,
  ) async {
    optionsGate = Completer<void>();
    await _openChooser(tester, settle: false);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    optionsGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(NetworkHostDialog), findsNothing);
    expect(savedHosts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CDN long routes ellipsize with large Chinese text', (
    tester,
  ) async {
    imageHost =
        'image-with-a-long-region-name-and-mirror-label.example.invalid';
    backendHosts = [imageHost, _initialHost];
    apiHost = 'api-with-a-long-region-name.example.invalid';
    await _openChooser(
      tester,
      size: const Size(320, 700),
      locale: const Locale('zh'),
      textScale: 1.6,
    );
    expect(find.text('当前 API'), findsOneWidget);
    expect(find.text('全部分流'), findsOneWidget);
    for (final host in [imageHost, apiHost]) {
      final text = tester.widget<Text>(find.text(host).first);
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    }
    expect(find.text('手动输入').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cdnHostCheckpoint?.call('cdn-long-compact-zh-large-text', tester);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(savedHosts, isEmpty);
  });

  testWidgets('CDN initialization adds a selected host absent from the list', (
    tester,
  ) async {
    loadedHost = 'saved-cdn.example.invalid';
    await initCdnHost();
    expect(currentCdnHostName, loadedHost);
    expect(savedHosts, isEmpty);
    await _openChooser(tester);
    expect(find.byKey(Key('CDN:$loadedHost')), findsOneWidget);
    expect(
      find.byType(NetworkHostOption),
      findsNWidgets(_backendHosts.length + 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('CDN list failure retains the selected backend host', (
    tester,
  ) async {
    failHostList = true;
    await initCdnHost();
    await _openChooser(tester);
    expect(currentCdnHostName, _initialHost);
    expect(find.byType(NetworkHostOption), findsOneWidget);
    expect(find.byKey(const Key('CDN:$_initialHost')), findsOneWidget);
    expect(savedHosts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final dismissal in ['Cancel', 'Back', 'barrier']) {
    testWidgets('manual CDN $dismissal preserves the chooser and saved host', (
      tester,
    ) async {
      await _openManualEditor(tester);
      await tester.enterText(find.byType(TextField), 'unsaved.example.invalid');
      switch (dismissal) {
        case 'Cancel':
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Cancel'),
            ),
          );
        case 'Back':
          await tester.binding.handlePopRoute();
        case 'barrier':
          await tester.tapAt(const Offset(5, 5));
      }
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(NetworkHostDialog), findsOneWidget);
      expect(currentCdnHostName, _initialHost);
      expect(savedHosts, isEmpty);

      await tester.tap(find.text('Manual input'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        _initialHost,
      );
    });
  }

  testWidgets('manual CDN confirmation saves the entered host once', (
    tester,
  ) async {
    await _openManualEditor(tester, capture: true);
    await tester.enterText(find.byType(TextField), 'confirmed.example.invalid');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(NetworkHostDialog), findsNothing);
    expect(currentCdnHostName, 'confirmed.example.invalid');
    expect(savedHosts, ['confirmed.example.invalid']);
  });

  testWidgets('overlapping CDN editors keep independent input', (tester) async {
    await _openManualEditor(tester);
    await tester.enterText(find.byType(TextField), 'first.example.invalid');

    chooseCdnDialog<void>(tester.element(find.byType(Scaffold))).ignore();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Manual input').last);
    await tester.tap(find.text('Manual input').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'second.example.invalid',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NetworkHostDialog).last,
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'first.example.invalid',
    );
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(savedHosts, ['first.example.invalid']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CDN chooser retains probe results across manual input', (
    tester,
  ) async {
    final ready = Completer<void>();
    final hosts = <String>[];
    probe = (host) async {
      final index = hosts.length;
      hosts.add(host);
      await ready.future;
      if (index == 0) throw StateError('Synthetic probe failure');
      return index == 1 ? 300 : 120;
    };
    await _openChooser(
      tester,
      size: const Size(390, 844),
      dark: true,
      settle: false,
    );
    expect(hosts, isNotEmpty);
    await cdnHostCheckpoint?.call('cdn-probes-pending-compact-dark', tester);

    ready.complete();
    await tester.pumpAndSettle();
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('300 ms'), findsOneWidget);
    await cdnHostCheckpoint?.call('cdn-probes-ready-compact-dark', tester);
    final requests = hosts.length;

    await tester.ensureVisible(find.text('Manual input'));
    await tester.tap(find.text('Manual input'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'unsaved.example.invalid');
    await cdnHostCheckpoint?.call('cdn-manual-compact-dark', tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();
    expect(hosts.length, requests);
    expect(find.text('Failed'), findsOneWidget);
    expect(savedHosts, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
