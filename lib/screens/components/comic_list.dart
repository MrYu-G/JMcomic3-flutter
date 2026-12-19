import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/configs/pager_column_number.dart';
import 'package:jmcomic3/configs/pager_cover_rate.dart';
import 'package:jmcomic3/configs/pager_view_mode.dart';
import 'package:jmcomic3/screens/comic_info_screen.dart';
import 'package:jmcomic3/screens/components/types.dart';

import 'comic_info_card.dart';
import 'images.dart';

class ComicList extends StatefulWidget {
  final bool inScroll;
  final List<ComicBasic> data;
  final List<Widget>? appendList;
  final ScrollController? controller;
  final Function? onScroll;
  final List<ComicLongPressMenuItem>? longPressMenuItems;

  const ComicList({
    Key? key,
    required this.data,
    this.appendList,
    this.controller,
    this.inScroll = false,
    this.onScroll,
    this.longPressMenuItems,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _ComicListState();
}

class _ComicListState extends State<ComicList> {
  @override
  void initState() {
    currentPagerViewModeEvent.subscribe(_setState);
    pageColumnEvent.subscribe(_setState);
    pagerCoverRateEvent.subscribe(_setState);
    super.initState();
  }

  @override
  void dispose() {
    currentPagerViewModeEvent.unsubscribe(_setState);
    pageColumnEvent.unsubscribe(_setState);
    pagerCoverRateEvent.unsubscribe(_setState);
    super.dispose();
  }

  _setState(_) {
    setState(() {});
  }

  static const double _desktopSpacing = 12;
  static const double _compactSpacing = 6;

  bool get _compact => MediaQuery.sizeOf(context).width < 840;

  @override
  Widget build(BuildContext context) {
    if (currentPagerViewMode == PagerViewMode.info) {
      return _buildInfoMode();
    }
    return _buildGridMode();
  }

  int get _itemCount => widget.data.length + (widget.appendList?.length ?? 0);

  double get _coverAspectRatio =>
      currentPagerCoverRate == PagerCoverRate.rate3x4 ? 3 / 4 : 1;

  Widget _buildGridMode() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 0) return const SizedBox.shrink();
        final compact = _compact;
        final caption = currentPagerViewMode == PagerViewMode.titleAndCover;
        final basePadding = compact ? 6.0 : 12.0;
        final horizontalPadding = math.min(
          basePadding,
          constraints.maxWidth / 4,
        );
        final contentWidth = constraints.maxWidth - horizontalPadding * 2;
        final columnCount = !compact && constraints.maxWidth < 600
            ? math.min(pagerColumnNumber, 2)
            : pagerColumnNumber;
        final targetSpacing = compact ? _compactSpacing : _desktopSpacing;
        // Shrink gutters on ultra-narrow or high-column layouts so covers keep width.
        final spacing = math.min(
          targetSpacing,
          contentWidth / (columnCount * 3),
        );
        final rowSpacing = compact ? 6.0 : _desktopSpacing;
        final padding = EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: basePadding,
        );
        final columnWidth =
            (contentWidth - spacing * (columnCount - 1)) / columnCount;
        final coverHeight = columnWidth / _coverAspectRatio;
        final titleStyle = Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontSize: compact ? 12.5 : 13.5,
          height: 1.3,
          fontWeight: FontWeight.w400,
        );
        // Reserve two complete lines at the active text scale, including fonts
        // whose ascent/descent is larger than their nominal font size.
        final titlePainter = TextPainter(
          text: TextSpan(text: 'Ag国\nAg国', style: titleStyle),
          textDirection: Directionality.of(context),
          locale: Localizations.maybeLocaleOf(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 2,
        )..layout();
        final titleHeight = titlePainter.height.ceilToDouble();
        titlePainter.dispose();
        final captionGap = compact ? 4.0 : 8.0;
        final itemHeight =
            coverHeight + (caption ? titleHeight + captionGap : 0);

        Widget itemBuilder(BuildContext context, int index) {
          if (index >= widget.data.length) {
            return widget.appendList![index - widget.data.length];
          }
          return _buildGridItem(
            index,
            coverHeight,
            titleHeight,
            captionGap,
            titleStyle,
            compact: compact,
          );
        }

        if (widget.inScroll) {
          return Padding(
            padding: padding,
            child: Wrap(
              spacing: spacing,
              runSpacing: rowSpacing,
              children: List.generate(
                _itemCount,
                (index) => SizedBox(
                  width: columnWidth,
                  height: itemHeight,
                  child: itemBuilder(context, index),
                ),
              ),
            ),
          );
        }
        return _wrapWithScrollListener(
          GridView.builder(
            controller: widget.controller,
            padding: padding,
            physics: const AlwaysScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columnCount,
              mainAxisSpacing: rowSpacing,
              crossAxisSpacing: spacing,
              mainAxisExtent: itemHeight,
            ),
            itemCount: _itemCount,
            itemBuilder: itemBuilder,
          ),
        );
      },
    );
  }

  Widget _buildGridItem(
    int index,
    double coverHeight,
    double titleHeight,
    double captionGap,
    TextStyle titleStyle, {
    required bool compact,
  }) {
    final comic = widget.data[index];
    final scheme = Theme.of(context).colorScheme;
    final cover = SizedBox(
      height: coverHeight,
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 6 : 12),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: .45),
            width: .6,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final image = _buildCover(index, constraints);
            if (currentPagerViewMode != PagerViewMode.titleInCover) {
              return image;
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                image,
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      compact ? 6 : 8,
                      compact ? 16 : 22,
                      compact ? 6 : 8,
                      compact ? 6 : 8,
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xD9000000)],
                      ),
                    ),
                    child: Text(
                      comic.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _pushToComicInfo(comic),
      onLongPress: _longPressCallback(index),
      child: currentPagerViewMode == PagerViewMode.titleAndCover
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                cover,
                SizedBox(height: captionGap),
                SizedBox(
                  height: titleHeight,
                  child: Text(
                    comic.name,
                    textAlign: TextAlign.start,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                ),
              ],
            )
          : cover,
    );
  }

  Widget _buildCover(int index, BoxConstraints constraints) {
    switch (currentPagerCoverRate) {
      case PagerCoverRate.rate3x4:
        return JM3x4Cover(
          comicId: widget.data[index].id,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          longPressMenuItems: _longPressImageCallback(index),
          favoriteBadgeAlignment:
              currentPagerViewMode == PagerViewMode.titleInCover
              ? Alignment.topRight
              : Alignment.bottomRight,
        );
      case PagerCoverRate.rateSquare:
        return JMSquareCover(
          comicId: widget.data[index].id,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          longPressMenuItems: _longPressImageCallback(index),
          favoriteBadgeAlignment:
              currentPagerViewMode == PagerViewMode.titleInCover
              ? Alignment.topRight
              : Alignment.bottomRight,
        );
    }
  }

  Widget _buildInfoMode() {
    final padding = _compact
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
        : const EdgeInsets.all(14);
    final spacing = _compact ? 10.0 : _desktopSpacing;
    Widget itemBuilder(BuildContext context, int index) {
      if (index >= widget.data.length) {
        return widget.appendList![index - widget.data.length];
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pushToComicInfo(widget.data[index]),
        onLongPress: _longPressCallback(index),
        child: ComicInfoCard(widget.data[index]),
      );
    }

    if (widget.inScroll) {
      return Padding(
        padding: padding,
        child: Column(
          children: [
            for (var index = 0; index < _itemCount; index++) ...[
              if (index > 0) SizedBox(height: spacing),
              itemBuilder(context, index),
            ],
          ],
        ),
      );
    }
    return _wrapWithScrollListener(
      ListView.separated(
        controller: widget.controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        itemCount: _itemCount,
        separatorBuilder: (context, index) => SizedBox(height: spacing),
        itemBuilder: itemBuilder,
      ),
    );
  }

  void _pushToComicInfo(ComicBasic data) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (BuildContext context) {
          return ComicInfoScreen(data.id, data);
        },
      ),
    );
  }

  Widget _wrapWithScrollListener(Widget child) {
    if (widget.onScroll == null) {
      return child;
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (scrollNotification) {
        widget.onScroll?.call();
        return false;
      },
      child: child,
    );
  }

  GestureLongPressCallback? _longPressCallback(int index) {
    if (widget.longPressMenuItems != null &&
        widget.longPressMenuItems!.isNotEmpty) {
      return () {
        showMenu(
          context: context,
          position: const RelativeRect.fromLTRB(0, 0, 0, 0),
          items: widget.longPressMenuItems!
              .map((e) => PopupMenuItem(child: Text(e.title), value: e))
              .toList(),
        ).then((value) {
          if (value != null) {
            value.onChoose.call(widget.data[index]);
          }
        });
      };
    }
    return null;
  }

  List<LongPressMenuItem>? _longPressImageCallback(int index) {
    if (widget.longPressMenuItems != null &&
        widget.longPressMenuItems!.isNotEmpty) {
      return widget.longPressMenuItems!
          .map(
            (e) => LongPressMenuItem(e.title, () {
              e.onChoose(widget.data[index]);
            }),
          )
          .toList();
    }
    return null;
  }
}
