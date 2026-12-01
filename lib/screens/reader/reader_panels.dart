part of '../comic_reader_screen.dart';

class _EpChooser extends StatefulWidget {
  final ChapterResponse chapter;
  final FutureOr Function(int, bool) onChangeEp;
  final List<Series>? series;

  const _EpChooser(this.chapter, this.onChangeEp, {this.series});

  @override
  State<StatefulWidget> createState() => _EpChooserState();
}

class _EpChooserState extends State<_EpChooser> {
  bool _selectionInFlight = false;

  Future<void> _selectChapter(int id) async {
    if (_selectionInFlight || !mounted) {
      return;
    }
    _selectionInFlight = true;
    try {
      if (mounted) {
        Navigator.of(context).pop();
      }
      await Future<void>.sync(() => widget.onChangeEp(id, false));
    } catch (error, stackTrace) {
      debugPrient(
        "chapter selection failed: ${error.runtimeType}/${stackTrace.runtimeType}",
      );
    } finally {
      _selectionInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.series ?? widget.chapter.series;
    if (series.isEmpty) {
      return Center(
        child: Text(
          context.l10n.tr("无章节可选择", en: "No chapters available"),
          style: const TextStyle(color: Colors.white),
        ),
      );
    }

    final entries = _sortReaderSeries(series);
    final index = entries.map((e) => e.id).toList().indexOf(widget.chapter.id);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: zoomable.ZoomablePositionedList.builder(
          enableZoom: false,
          initialScrollIndex: index < 2 ? 0 : index - 2,
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final selected = widget.chapter.id == entry.id;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Semantics(
                selected: selected,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: selected ? Colors.white12 : null,
                    minimumSize: const Size.fromHeight(48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    side: const BorderSide(color: Colors.white24),
                  ),
                  onPressed: _selectionInFlight
                      ? null
                      : () => unawaited(_selectChapter(entry.id)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (selected) ...[
                        const Icon(Icons.check, size: 18),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          entry.sort +
                              (entry.name.isEmpty ? '' : ' - ${entry.name}'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SettingPanel extends StatefulWidget {
  @override
  State<StatefulWidget> createState() => _SettingPanelState();
}

class _SettingPanelState extends State<_SettingPanel> {
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        // Scale the displayed font sizes; Android accessibility scaling is
        // nonlinear, so scaling a tile dimension would underestimate text.
        final minTileWidth = max(84.0, textScaler.scale(12) * 5.2);
        final columns = ((constraints.maxWidth - 16) / (minTileWidth + 8))
            .floor()
            .clamp(2, 7);
        return GridView.count(
          key: const ValueKey('reader-settings-grid'),
          padding: EdgeInsets.fromLTRB(
            12,
            12,
            12,
            12 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          crossAxisCount: columns,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          mainAxisExtent:
              50 +
              2 * (textScaler.scale(11) * 1.2).ceilToDouble() +
              2 * (textScaler.scale(12) * 1.2).ceilToDouble(),
          children: [
            ReaderSettingTile(
              icon: Icons.crop_sharp,
              label: context.l10n.tr('阅读方向', en: 'Reading direction'),
              value: readerDirectionName(currentReaderDirection, context),
              onPressed: () async {
                await chooseReaderDirection(context);
                if (mounted) setState(() {});
              },
            ),
            ReaderSettingTile(
              icon: Icons.view_day_outlined,
              label: context.l10n.tr('阅读模式', en: 'Reader mode'),
              value: readerTypeName(currentReaderType, context),
              onPressed: () async {
                await chooseReaderType(context);
                if (mounted) setState(() {});
              },
            ),
            ReaderSettingTile(
              icon: Icons.control_camera_outlined,
              label: context.l10n.tr('操控方式', en: 'Controls'),
              value: switch (currentReaderControllerType) {
                ReaderControllerType.touchOnce => context.l10n.tr(
                  '单击',
                  en: 'Tap',
                ),
                ReaderControllerType.controller => context.l10n.tr(
                  '按钮',
                  en: 'Buttons',
                ),
                ReaderControllerType.touchDouble => context.l10n.tr(
                  '双击',
                  en: 'Double tap',
                ),
                ReaderControllerType.touchDoubleOnceNext => context.l10n.tr(
                  '双击＋翻页',
                  en: 'Tap + double tap',
                ),
                ReaderControllerType.threeArea => context.l10n.tr(
                  '三区',
                  en: 'Three areas',
                ),
              },
              description: currentReaderControllerTypeName(context),
              onPressed: () async {
                await chooseReaderControllerType(context);
                if (mounted) setState(() {});
              },
            ),
            ReaderSettingTile(
              icon: Icons.straighten_sharp,
              label: context.l10n.tr('进度条位置', en: 'Slider position'),
              value: currentReaderSliderPositionName(context),
              onPressed: () async {
                await chooseReaderSliderPosition(context);
                if (mounted) setState(() {});
              },
            ),
            ReaderSettingTile(
              icon: Icons.photo_library_outlined,
              label: context.l10n.tr('预加载页数', en: 'Preload pages'),
              value: readerPreloadCountName(context),
              description: context.l10n.tr(
                '每个方向预加载的页数',
                en: 'Pages to preload in each direction',
              ),
              onPressed: () async {
                await chooseReaderPreloadCount(context);
                if (mounted) setState(() {});
              },
            ),
            ReaderSettingTile(
              icon: switch (currentReaderPreloadDirection) {
                ReaderPreloadDirection.both => Icons.swap_horiz,
                ReaderPreloadDirection.forward => Icons.redo,
                ReaderPreloadDirection.backward => Icons.undo,
              },
              label: context.l10n.tr('预加载方向', en: 'Preload direction'),
              value: switch (currentReaderPreloadDirection) {
                ReaderPreloadDirection.both => context.l10n.tr(
                  '双向',
                  en: 'Both',
                ),
                ReaderPreloadDirection.forward => context.l10n.tr(
                  '向前',
                  en: 'Ahead',
                ),
                ReaderPreloadDirection.backward => context.l10n.tr(
                  '向后',
                  en: 'Behind',
                ),
              },
              description: readerPreloadDirectionName(
                currentReaderPreloadDirection,
                context,
              ),
              onPressed: () async {
                await chooseReaderPreloadDirection(context);
                if (mounted) setState(() {});
              },
            ),
            const ReaderQuietModeSetting(readerPanel: true),
          ],
        );
      },
    );
  }
}
