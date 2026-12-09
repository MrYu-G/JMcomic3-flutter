import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

/// Only content that affects a chip's width belongs in the layout description.
/// Selection colors and callbacks can change without measuring every title again.
typedef ChapterFlowLabel = ({
  String title,
  String? subtitle,
  double trailingWidth,
});

TextStyle chapterTitleStyle(BuildContext context) =>
    (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 13,
      height: 1.45,
      fontWeight: FontWeight.w400,
    );

const chapterSubtitleStyle = TextStyle(
  fontSize: 11,
  height: 1.4,
  fontWeight: FontWeight.w400,
);
const chapterHorizontalPadding = 14.0;

/// Greedy, ordered rows sized from their actual titles. Spare width is shared
/// within each completed row, including a short title before an overlong one.
/// The sliver form constructs only visible/nearby rows for download selection.
class ChapterFlow extends StatefulWidget {
  final List<ChapterFlowLabel> labels;
  final IndexedWidgetBuilder itemBuilder;
  final bool sliver;

  const ChapterFlow({
    required this.labels,
    required this.itemBuilder,
    this.sliver = false,
    super.key,
  });

  @override
  State<ChapterFlow> createState() => _ChapterFlowState();
}

class _ChapterFlowState extends State<ChapterFlow> {
  static const _spacing = 8.0;
  final _textWidths = <(String, TextStyle), double>{};
  List<ChapterFlowLabel>? _labels;
  List<List<({int index, double width})>> _rows = [];
  double? _width;
  (TextStyle, TextStyle, TextScaler, TextDirection, Locale?)? _typography;

  void _plan(BuildContext context, double width) {
    final inherited = DefaultTextStyle.of(context).style;
    final boldText = MediaQuery.boldTextOf(context);
    TextStyle effectiveStyle(TextStyle style) {
      final merged = inherited.merge(style);
      // Text applies the accessibility weight after merging its own style.
      // Measure the same weight so a bold-text change also invalidates rows.
      return boldText ? merged.copyWith(fontWeight: FontWeight.bold) : merged;
    }

    final titleStyle = effectiveStyle(chapterTitleStyle(context));
    final subtitleStyle = effectiveStyle(chapterSubtitleStyle);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final typography = (titleStyle, subtitleStyle, scaler, direction, locale);
    final typographyChanged = _typography != typography;
    if (!typographyChanged &&
        _width == width &&
        listEquals(_labels, widget.labels)) {
      return;
    }
    if (typographyChanged) _textWidths.clear();
    final used = <(String, TextStyle)>{};
    double measure(String text, TextStyle style) {
      final key = (text, style);
      used.add(key);
      return _textWidths.putIfAbsent(key, () {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: direction,
          textScaler: scaler,
          locale: locale,
        )..layout();
        final result = painter.width;
        painter.dispose();
        return result;
      });
    }

    final rows = <List<({int index, double width})>>[];
    var row = <({int index, double width})>[];
    var rowWidth = 0.0;
    for (var index = 0; index < widget.labels.length; index++) {
      final label = widget.labels[index];
      final contentWidth = math.max(
        measure(label.title, titleStyle),
        label.subtitle == null ? 0.0 : measure(label.subtitle!, subtitleStyle),
      );
      final natural = math.min(
        width,
        math.max(
          56.0,
          (contentWidth +
                  chapterHorizontalPadding * 2 +
                  label.trailingWidth +
                  2)
              .ceilToDouble(),
        ),
      );
      if (row.isNotEmpty && rowWidth + _spacing + natural > width) {
        rows.add(row);
        row = [];
        rowWidth = 0;
      }
      if (row.isNotEmpty) rowWidth += _spacing;
      row.add((index: index, width: natural));
      rowWidth += natural;
    }
    if (row.isNotEmpty) rows.add(row);
    _textWidths.removeWhere((key, _) => !used.contains(key));
    _typography = typography;
    _labels = List.of(widget.labels);
    _width = width;
    _rows = rows;
  }

  Widget _row(BuildContext context, int index) {
    final row = _rows[index];
    final natural = row.fold(0.0, (sum, cell) => sum + cell.width);
    final extra =
        math.max(0.0, _width! - natural - _spacing * (row.length - 1)) /
        row.length;
    return Padding(
      padding: EdgeInsets.only(
        bottom: index == _rows.length - 1 ? 0 : _spacing,
      ),
      child: _ChapterRow(
        widths: [for (final cell in row) cell.width + extra],
        textDirection: Directionality.of(context),
        spacing: _spacing,
        children: [
          for (final cell in row) widget.itemBuilder(context, cell.index),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sliver) {
      return SliverLayoutBuilder(
        builder: (context, constraints) {
          _plan(context, constraints.crossAxisExtent);
          return SliverList.builder(itemCount: _rows.length, itemBuilder: _row);
        },
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        _plan(context, constraints.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (var i = 0; i < _rows.length; i++) _row(context, i)],
        );
      },
    );
  }
}

/// Equal row heights without IntrinsicHeight's speculative layout of every
/// descendant. Only a shorter chip needs a second layout at the measured height.
class _ChapterRow extends MultiChildRenderObjectWidget {
  final List<double> widths;
  final TextDirection textDirection;
  final double spacing;

  const _ChapterRow({
    required this.widths,
    required this.textDirection,
    required this.spacing,
    required super.children,
  });

  @override
  _RenderChapterRow createRenderObject(BuildContext context) =>
      _RenderChapterRow(widths, textDirection, spacing);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderChapterRow renderObject,
  ) {
    renderObject.update(widths, textDirection, spacing);
  }
}

class _ChapterParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderChapterRow extends RenderBox
    with
        ContainerRenderObjectMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        >,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        > {
  List<double> _widths;
  TextDirection _direction;
  double _spacing;

  _RenderChapterRow(this._widths, this._direction, this._spacing);

  void update(List<double> widths, TextDirection direction, double spacing) {
    if (listEquals(_widths, widths) &&
        _direction == direction &&
        _spacing == spacing)
      return;
    _widths = widths;
    _direction = direction;
    _spacing = spacing;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! ContainerBoxParentData<RenderBox>) {
      child.parentData = _ChapterParentData();
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    var height = 0.0;
    var index = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      height = math.max(
        height,
        child
            .getDryLayout(BoxConstraints.tightFor(width: _widths[index++]))
            .height,
      );
    }
    return constraints.constrain(
      Size(
        _widths.fold(0.0, (sum, width) => sum + width) +
            _spacing * math.max(0, childCount - 1),
        height,
      ),
    );
  }

  @override
  void performLayout() {
    var height = 0.0;
    var index = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(
        BoxConstraints.tightFor(width: _widths[index++]),
        parentUsesSize: true,
      );
      height = math.max(height, child.size.height);
    }
    final width =
        _widths.fold(0.0, (sum, width) => sum + width) +
        _spacing * math.max(0, childCount - 1);
    size = constraints.constrain(Size(width, height));
    var x = 0.0;
    index = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final childWidth = _widths[index++];
      if (child.size.height != height) {
        child.layout(
          BoxConstraints.tight(Size(childWidth, height)),
          parentUsesSize: true,
        );
      }
      final data = child.parentData! as ContainerBoxParentData<RenderBox>;
      data.offset = Offset(
        _direction == TextDirection.ltr ? x : size.width - x - childWidth,
        0,
      );
      x += childWidth + _spacing;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
