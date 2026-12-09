import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/screens/components/chapter_flow.dart';

ChapterFlowLabel _label(
  String title, {
  String? subtitle,
  double trailingWidth = 0,
}) => (title: title, subtitle: subtitle, trailingWidth: trailingWidth);

Finder _chip(int index) => find.byKey(ValueKey('flow-chip-$index'));

Widget _tile(
  BuildContext context,
  int index,
  ChapterFlowLabel label, {
  VoidCallback? onTap,
}) => GestureDetector(
  key: ValueKey('flow-chip-$index'),
  behavior: HitTestBehavior.opaque,
  onTap: onTap,
  child: Container(
    constraints: const BoxConstraints(minHeight: 48),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    color: Colors.grey.shade100,
    child: Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label.title, style: chapterTitleStyle(context)),
              if (label.subtitle != null)
                Text(label.subtitle!, style: chapterSubtitleStyle),
            ],
          ),
        ),
        if (label.trailingWidth > 0) SizedBox(width: label.trailingWidth),
      ],
    ),
  ),
);

Widget _host(
  List<ChapterFlowLabel> labels, {
  double width = 320,
  double height = 500,
  TextScaler scaler = TextScaler.noScaling,
  TextDirection direction = TextDirection.ltr,
  IndexedWidgetBuilder? itemBuilder,
  bool sliver = false,
  ScrollController? controller,
  double letterSpacing = 0,
  String? fontFamily,
  bool boldText = false,
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(textScaler: scaler, boldText: boldText),
    child: Theme(
      data: ThemeData(
        textTheme: TextTheme(
          bodyMedium: TextStyle(
            letterSpacing: letterSpacing,
            fontFamily: fontFamily,
          ),
        ),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(fontSize: 14),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            key: const ValueKey('flow-bounds'),
            width: width,
            height: height,
            child: sliver
                ? CustomScrollView(
                    controller: controller,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(0),
                    slivers: [
                      ChapterFlow(
                        labels: labels,
                        sliver: true,
                        itemBuilder:
                            itemBuilder ??
                            (context, index) =>
                                _tile(context, index, labels[index]),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    child: ChapterFlow(
                      labels: labels,
                      itemBuilder:
                          itemBuilder ??
                          (context, index) =>
                              _tile(context, index, labels[index]),
                    ),
                  ),
          ),
        ),
      ),
    ),
  ),
);

void _expectFilledRows(WidgetTester tester, int count) {
  final bounds = tester.getRect(find.byKey(const ValueKey('flow-bounds')));
  final rows = <double, List<Rect>>{};
  for (var index = 0; index < count; index++) {
    final rect = tester.getRect(_chip(index));
    rows.putIfAbsent(rect.top, () => []).add(rect);
    expect(rect.left, greaterThanOrEqualTo(bounds.left - .001));
    expect(rect.right, lessThanOrEqualTo(bounds.right + .001));
  }
  for (final row in rows.values) {
    row.sort((a, b) => a.left.compareTo(b.left));
    expect(row.first.left, closeTo(bounds.left, .001));
    expect(row.last.right, closeTo(bounds.right, .001));
    for (var index = 1; index < row.length; index++) {
      expect(row[index].left - row[index - 1].right, closeTo(8, .001));
      expect(row[index].height, closeTo(row.first.height, .001));
    }
  }
}

class _CountingTextScaler extends TextScaler {
  final List<double> calls;
  const _CountingTextScaler(this.calls);

  @override
  double scale(double fontSize) {
    calls.add(fontSize);
    return fontSize;
  }

  @override
  double get textScaleFactor => 1;
}

void main() {
  testWidgets('short chapters fill rows and a final singleton fills its row', (
    tester,
  ) async {
    final labels = List.generate(5, (index) => _label('${index + 1}'));
    await tester.pumpWidget(_host(labels, width: 264));
    final first = tester.getRect(_chip(0));
    for (var index = 1; index < 4; index++) {
      expect(tester.getRect(_chip(index)).top, closeTo(first.top, .001));
    }
    final last = tester.getRect(_chip(4));
    expect(last.top, greaterThan(first.bottom));
    expect(last.width, closeTo(264, .001));
    _expectFilledRows(tester, labels.length);
    expect(tester.takeException(), isNull);
  });

  testWidgets('titles and status footprints determine unequal chip widths', (
    tester,
  ) async {
    final labels = [
      _label('1'),
      _label('A longer chapter'),
      _label('1', subtitle: 'Last read', trailingWidth: 36),
    ];
    await tester.pumpWidget(_host(labels, width: 720));
    final first = tester.getRect(_chip(0));
    final second = tester.getRect(_chip(1));
    final status = tester.getRect(_chip(2));
    expect(second.top, closeTo(first.top, .001));
    expect(status.top, closeTo(first.top, .001));
    expect(second.width, greaterThan(first.width));
    expect(status.width, greaterThan(first.width));
    _expectFilledRows(tester, labels.length);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short then overlong titles occupy complete ordered rows', (
    tester,
  ) async {
    final labels = [_label('1'), _label('山海之间的旅途与雨后的山谷 ' * 8), _label('3')];
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        _host(labels, width: 264, scaler: TextScaler.linear(scale)),
      );
      final before = tester.getRect(_chip(0));
      final long = tester.getRect(_chip(1));
      final after = tester.getRect(_chip(2));
      expect(before.width, closeTo(264, .001));
      expect(long.width, closeTo(264, .001));
      expect(after.width, closeTo(264, .001));
      expect(long.top, greaterThan(before.bottom));
      expect(after.top, greaterThan(long.bottom));
      final text = find.text(labels[1].title);
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(tester.widget<Text>(text).maxLines, isNull);
      expect(paragraph.size.height, greaterThan(13 * 1.45 * scale));
      _expectFilledRows(tester, labels.length);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('rows resize and shrink after a status subtitle disappears', (
    tester,
  ) async {
    final labels = [
      _label('1', subtitle: 'Last read'),
      _label('2'),
      _label('3'),
      _label('4'),
      _label('5'),
    ];
    await tester.pumpWidget(_host(labels, width: 600));
    final tall = tester.getRect(_chip(0)).height;
    _expectFilledRows(tester, labels.length);
    expect(tester.getRect(_chip(4)).top, tester.getRect(_chip(0)).top);
    labels[0] = _label('1');
    await tester.pumpWidget(_host(labels, width: 264));
    expect(tester.getRect(_chip(0)).height, lessThan(tall));
    expect(
      tester.getRect(_chip(4)).top,
      greaterThan(tester.getRect(_chip(0)).bottom),
    );
    _expectFilledRows(tester, labels.length);
    await tester.pumpWidget(_host(labels, width: 600));
    expect(tester.getRect(_chip(4)).top, tester.getRect(_chip(0)).top);
    _expectFilledRows(tester, labels.length);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL reverses placement while preserving chapter tap identity', (
    tester,
  ) async {
    final labels = [_label('1'), _label('2'), _label('3')];
    final taps = <int>[];
    await tester.pumpWidget(
      _host(
        labels,
        direction: TextDirection.rtl,
        itemBuilder: (context, index) =>
            _tile(context, index, labels[index], onTap: () => taps.add(index)),
      ),
    );
    expect(
      tester.getRect(_chip(0)).left,
      greaterThan(tester.getRect(_chip(1)).right),
    );
    expect(
      tester.getRect(_chip(1)).left,
      greaterThan(tester.getRect(_chip(2)).right),
    );
    _expectFilledRows(tester, labels.length);
    await tester.tap(_chip(0));
    await tester.tap(_chip(2));
    expect(taps, [0, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unchanged titles reuse measurements across repaint and resize', (
    tester,
  ) async {
    final calls = <double>[];
    final scaler = _CountingTextScaler(calls);
    final labels = [_label('First chapter'), _label('Second chapter')];
    var selected = false;
    Widget host({double width = 600, double letterSpacing = 0}) => _host(
      labels,
      width: width,
      scaler: scaler,
      letterSpacing: letterSpacing,
      // No rendered text: scaler calls here come only from layout measurement.
      itemBuilder: (context, index) => ColoredBox(
        key: ValueKey('flow-chip-$index'),
        color: selected ? Colors.teal.shade50 : Colors.white,
        child: const SizedBox(height: 48),
      ),
    );
    await tester.pumpWidget(host());
    expect(calls, isNotEmpty);
    final measured = calls.length;
    selected = true;
    await tester.pumpWidget(host());
    expect(calls.length, measured);
    await tester.pumpWidget(host(width: 264));
    expect(calls.length, measured);
    labels[1] = _label('A changed chapter title');
    await tester.pumpWidget(host(width: 264));
    expect(calls.length, greaterThan(measured));
    final changed = calls.length;
    await tester.pumpWidget(host(width: 264, letterSpacing: 1));
    expect(calls.length, greaterThan(changed));
    expect(tester.takeException(), isNull);
  });

  testWidgets('text scaling invalidates cached geometry', (tester) async {
    final labels = List.generate(
      5,
      (index) => _label('Part number ${index + 1}'),
    );
    await tester.pumpWidget(_host(labels, width: 600));
    final initialHeight = tester.getRect(_chip(0)).height;
    final initialLastTop = tester.getRect(_chip(4)).top;
    await tester.pumpWidget(
      _host(labels, width: 600, scaler: const TextScaler.linear(2)),
    );
    expect(tester.getRect(_chip(0)).height, greaterThan(initialHeight));
    expect(tester.getRect(_chip(4)).top, greaterThan(initialLastTop));
    _expectFilledRows(tester, labels.length);
    expect(tester.takeException(), isNull);
  });

  testWidgets('accessibility bold text replans rows at the title threshold', (
    tester,
  ) async {
    const family = 'ChapterFlowBoldRegression';
    // Ahem has identical regular/bold metrics. Use the SDK's bundled fonts to
    // exercise the actual wider glyphs without adding a platform dependency.
    await tester.runAsync(() async {
      final config = jsonDecode(
        await File('.dart_tool/package_config.json').readAsString(),
      ) as Map;
      final sdk = Uri.parse(config['flutterRoot'] as String).toFilePath();
      final loader = FontLoader(family);
      for (final weight in ['regular', 'bold']) {
        final font = File(
          '$sdk/bin/cache/artifacts/material_fonts/roboto-$weight.ttf',
        );
        loader.addFont(font.readAsBytes().then(ByteData.sublistView));
      }
      await loader.load();
    });
    const title = 'Introduction to the story';
    final labels = [_label(title), _label(title)];
    Widget host({double width = 600, bool bold = false}) =>
        _host(labels, width: width, fontFamily: family, boldText: bold);
    double renderedTitleWidth() => tester
        .renderObject<RenderParagraph>(find.text(title).first)
        .getMaxIntrinsicWidth(double.infinity);

    await tester.pumpWidget(host());
    final regularWidth = renderedTitleWidth();
    await tester.pumpWidget(host(bold: true));
    final boldWidth = renderedTitleWidth();
    expect(boldWidth, greaterThan(regularWidth + 2));
    // Between the two natural row widths: regular titles fit together, while
    // bold titles must move into separate rows instead of wrapping in chips.
    final threshold =
        regularWidth + boldWidth + chapterHorizontalPadding * 4 + 8 + 4;
    await tester.pumpWidget(host(width: threshold));
    expect(tester.getRect(_chip(0)).top, tester.getRect(_chip(1)).top);
    await tester.pumpWidget(host(width: threshold, bold: true));
    expect(
      tester.getRect(_chip(1)).top,
      greaterThan(tester.getRect(_chip(0)).bottom),
    );
    _expectFilledRows(tester, labels.length);
    await tester.pumpWidget(host(width: threshold));
    expect(tester.getRect(_chip(0)).top, tester.getRect(_chip(1)).top);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sliver constructs visible rows and reaches the final chapter', (
    tester,
  ) async {
    final labels = List.generate(
      600,
      (index) => _label('Chapter $index ' * 20),
    );
    final built = <int>{};
    final taps = <int>[];
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        labels,
        sliver: true,
        controller: controller,
        height: 240,
        itemBuilder: (context, index) {
          built.add(index);
          return GestureDetector(
            key: ValueKey('flow-chip-$index'),
            behavior: HitTestBehavior.opaque,
            onTap: () => taps.add(index),
            child: const SizedBox(height: 48),
          );
        },
      ),
    );
    expect(built.length, lessThan(20));
    expect(_chip(599), findsNothing);
    controller.jumpTo(112);
    await tester.pumpAndSettle();
    expect(built.length, lessThan(20));
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_chip(599).hitTestable(), findsOneWidget);
    // A variable-height sliver can measure intervening rows during a large
    // jump. The viewport must discard them rather than retain the whole list.
    final mountedChips = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('flow-chip-'),
    );
    expect(mountedChips.evaluate().length, lessThan(20));
    await tester.tap(_chip(599));
    expect(taps, [599]);
    expect(tester.getRect(_chip(599)).width, closeTo(320, .001));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('empty box and sliver layouts remain finite and paint safely', (
    tester,
  ) async {
    for (final sliver in [false, true]) {
      await tester.pumpWidget(_host(const [], sliver: sliver));
      expect(_chip(0), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
