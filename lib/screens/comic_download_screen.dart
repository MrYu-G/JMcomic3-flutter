import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/basic/navigator.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'components/feedback.dart';
import 'components/right_click_pop.dart';
import 'comic_download_shared.dart';
import 'downloads_screen.dart';

class ComicDownloadScreen extends StatefulWidget {
  final AlbumResponse album;

  const ComicDownloadScreen(this.album, {super.key});

  @override
  State<ComicDownloadScreen> createState() => _ComicDownloadScreenState();
}

class _ComicDownloadScreenState extends State<ComicDownloadScreen>
    with WidgetsBindingObserver, RouteAware {
  late final List<Series> _series = downloadSeriesForAlbum(widget.album);
  final Map<int, DownloadCreateChapter> _existing = {};
  final Set<int> _selected = {};
  final _selectionBarKey = GlobalKey();
  bool _loading = false;
  bool _loaded = false;
  bool _loadFailed = false;
  bool _submitting = false;
  bool _submitFailed = false;
  bool _refreshing = false;
  bool _refreshAfterPending = false;
  bool _foreground = true;
  bool _routeVisible = true;
  ModalRoute<void>? _route;
  Timer? _progressTimer;
  int _taskGeneration = 0;

  bool get _busy => _loading || _submitting;
  Set<int> get _available =>
      selectableDownloadChapterIds(_series, _existing.keys.toSet());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _refresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _route) {
      routeObserver.unsubscribe(this);
      _route = route;
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _routeVisible = false;
    _progressTimer?.cancel();
  }

  @override
  void didPopNext() {
    _routeVisible = true;
    _refreshOnReturn();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _progressTimer?.cancel();
    if (_foreground && _routeVisible) _refreshOnReturn();
  }

  void _refreshOnReturn() {
    if (_loadFailed) return;
    if (_refreshing) {
      // Downloads may have changed while this route/app was hidden. Discard a
      // read started before returning and follow it with one current snapshot.
      _taskGeneration++;
      _refreshAfterPending = true;
    } else {
      _refresh(silent: true);
    }
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    routeObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _scheduleProgressRefresh() {
    _progressTimer?.cancel();
    if (!mounted || !_foreground || !_routeVisible || _loadFailed || _busy) {
      return;
    }
    if (!_existing.values.any(
      (chapter) =>
          chapter.dlStatus == null ||
          chapter.dlStatus == 0 ||
          chapter.dlStatus == 3,
    )) {
      return;
    }
    _progressTimer = Timer(const Duration(seconds: 2), () {
      if (_route?.isCurrent != false) _refresh(silent: true);
    });
  }

  void _applyTask(DownloadCreate? task) {
    _existing
      ..clear()
      ..addEntries(
        (task?.chapters ?? const <DownloadCreateChapter>[]).map(
          (chapter) => MapEntry(chapter.id, chapter),
        ),
      );
    _selected.removeAll(_existing.keys);
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_busy || _refreshing) return;
    _progressTimer?.cancel();
    _refreshing = true;
    final generation = _taskGeneration;
    setState(() {
      _loading = !silent || !_loaded;
      _loadFailed = false;
    });
    try {
      final task = await methods.downloadById(widget.album.id);
      if (!mounted) return;
      // A pending background read must not overwrite a newer create response.
      if (generation != _taskGeneration) return;
      setState(() {
        _applyTask(task);
        _loaded = true;
      });
    } catch (_) {
      if (mounted && generation == _taskGeneration) {
        setState(() => _loadFailed = true);
      }
    } finally {
      _refreshing = false;
      final refreshAgain = _refreshAfterPending;
      _refreshAfterPending = false;
      if (mounted) {
        setState(() => _loading = false);
        if (refreshAgain && _foreground && _routeVisible && !_submitting) {
          _refresh(silent: true);
        } else {
          _scheduleProgressRefresh();
        }
      }
    }
  }

  Future<void> _submit() async {
    if (_busy || !_loaded || _loadFailed || _selected.isEmpty) return;
    _taskGeneration++;
    _progressTimer?.cancel();
    setState(() {
      _submitting = true;
      _submitFailed = false;
    });
    try {
      // Another page or sync may have added chapters since this screen opened.
      // Reconcile before creating, without losing the remaining selection.
      final latest = await methods.downloadById(widget.album.id);
      if (!mounted) return;
      setState(() => _applyTask(latest));
      final chapters = selectedDownloadChapters(_series, _selected);
      if (chapters.isEmpty) {
        _notify(
          context.l10n.tr(
            '所选章节已在下载列表中',
            en: 'The selected chapters are already in Downloads.',
          ),
        );
        return;
      }
      final album = widget.album;
      await methods.createDownload(
        DownloadCreate(
          album: DownloadCreateAlbum(
            id: album.id,
            name: album.name,
            author: album.author,
            tags: album.tags,
            works: album.works,
            description: album.description,
          ),
          chapters: chapters,
        ),
      );
      if (!mounted) return;
      setState(() {
        for (final chapter in chapters) {
          _existing[chapter.id] = DownloadCreateChapter(
            id: chapter.id,
            name: chapter.name,
            sort: chapter.sort,
            dlStatus: 0,
          );
          _selected.remove(chapter.id);
        }
      });
      _notify(
        context.l10n.tr(
          '下载已开始，已添加 ${chapters.length} 个章节',
          en: 'Download started · ${chapters.length} ${chapters.length == 1 ? 'chapter' : 'chapters'} added',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitFailed = true);
      _notify(
        context.l10n.tr(
          '未能开始下载，请重试',
          en: 'Could not start the download. Please retry.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
        _scheduleProgressRefresh();
      }
    }
  }

  void _notify(String message) {
    // Measure after selection/error text updates so feedback clears the fixed
    // controls even with large text or a taller retry message.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bar =
          _selectionBarKey.currentContext?.findRenderObject() as RenderBox?;
      defaultToast(context, message, bottomInset: bar?.size.height ?? 0);
    });
  }

  Future<void> _openDownloads() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return rightClickPop(
      context: context,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.tr('选择下载章节', en: 'Select chapters')),
          actions: [
            IconButton(
              onPressed: _busy ? null : _refresh,
              tooltip: l10n.tr('刷新下载状态', en: 'Refresh download status'),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              onPressed: _busy ? null : _openDownloads,
              tooltip: l10n.downloads,
              icon: const Icon(Icons.download_done_outlined),
            ),
          ],
        ),
        bottomNavigationBar: _selectionBar(context),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                children: [
                  if (_loading) const LinearProgressIndicator(),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 600;
                        final horizontal = compact ? 12.0 : 16.0;
                        final columns =
                            constraints.maxWidth >= 760 &&
                                MediaQuery.textScalerOf(context).scale(14) < 21
                            ? 2
                            : 1;
                        return CustomScrollView(
                          key: const PageStorageKey('download-chapters'),
                          slivers: [
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                horizontal,
                                compact ? 8 : 16,
                                horizontal,
                                4,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: _summary(context, compact: compact),
                              ),
                            ),
                            if (_loadFailed)
                              SliverToBoxAdapter(child: _loadError(context)),
                            if (_loaded) ...[
                              SliverPadding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontal,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: _selectionHeading(context),
                                ),
                              ),
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  horizontal,
                                  2,
                                  horizontal,
                                  compact ? 12 : 24,
                                ),
                                sliver: SliverList.builder(
                                  itemCount: (_series.length / columns).ceil(),
                                  itemBuilder: (context, index) => Padding(
                                    padding: EdgeInsets.only(
                                      bottom: compact ? 6 : 10,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (
                                          var column = 0;
                                          column < columns;
                                          column++
                                        ) ...[
                                          if (column > 0)
                                            const SizedBox(width: 12),
                                          Expanded(
                                            child:
                                                index * columns + column <
                                                    _series.length
                                                ? _chapterRow(
                                                    context,
                                                    _series[index * columns +
                                                        column],
                                                    compact: compact,
                                                  )
                                                : const SizedBox.shrink(),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ] else if (_loading)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    l10n.tr(
                                      '正在读取下载状态…',
                                      en: 'Checking download status…',
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _downloadGreen(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF81C995)
      : const Color(0xFF27834A);

  Widget _summary(BuildContext context, {required bool compact}) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final completed = _series
        .where((chapter) => _existing[chapter.id]?.dlStatus == 1)
        .length;
    final added = _series
        .where((chapter) => _existing.containsKey(chapter.id))
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.album.name,
          style: compact
              ? theme.textTheme.titleMedium
              : theme.textTheme.titleLarge,
        ),
        if (widget.album.author.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            widget.album.author.join(' · '),
            style: theme.textTheme.bodySmall,
          ),
        ],
        SizedBox(height: compact ? 6 : 10),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            _summaryStat(
              context,
              Icons.auto_stories_outlined,
              l10n.tr(
                '${_series.length} 个章节',
                en: '${_series.length} ${_series.length == 1 ? 'chapter' : 'chapters'}',
              ),
            ),
            if (_loaded) ...[
              if (completed > 0)
                _summaryStat(
                  context,
                  Icons.check_rounded,
                  l10n.tr('$completed 已下载', en: '$completed downloaded'),
                  color: _downloadGreen(context),
                ),
              if (added > completed)
                _summaryStat(
                  context,
                  Icons.arrow_downward_rounded,
                  l10n.tr(
                    '${added - completed} 已添加',
                    en: '${added - completed} added',
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _summaryStat(
    BuildContext context,
    IconData icon,
    String label, {
    Color? color,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 15,
        color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );

  Widget _loadError(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.tr(
            '无法读取下载状态，请重试',
            en: 'Could not check download status. Please retry.',
          ),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        TextButton.icon(
          onPressed: _busy ? null : _refresh,
          icon: const Icon(Icons.refresh),
          label: Text(context.l10n.tr('重试', en: 'Retry')),
        ),
      ],
    ),
  );

  Widget _selectionHeading(BuildContext context) {
    final available = _available;
    final allSelected =
        available.isNotEmpty && _selected.containsAll(available);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      children: [
        Text(
          available.isEmpty
              ? context.l10n.tr('全部章节已添加', en: 'All chapters added')
              : context.l10n.tr(
                  '${available.length} 个章节可下载',
                  en: '${available.length} available',
                ),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        TextButton(
          onPressed: _busy || _loadFailed || available.isEmpty
              ? null
              : () => setState(() {
                  _selected.clear();
                  if (!allSelected) _selected.addAll(available);
                }),
          child: Text(
            allSelected
                ? context.l10n.tr('取消全选', en: 'Clear selection')
                : context.l10n.tr('全选可下载', en: 'Select available'),
          ),
        ),
      ],
    );
  }

  Widget _chapterRow(
    BuildContext context,
    Series chapter, {
    required bool compact,
  }) {
    final theme = Theme.of(context);
    final colors = Theme.of(context).colorScheme;
    final existing = _existing.containsKey(chapter.id);
    final selected = _selected.contains(chapter.id);
    final detail = _existing[chapter.id];
    final status = detail?.dlStatus;
    final progress = detail?.dlProgress;
    final enabled = !existing && !_busy && !_loadFailed;
    final label = existing
        ? switch (status) {
            1 => context.l10n.tr('已下载', en: 'Downloaded'),
            0 =>
              progress == null
                  ? context.l10n.tr('排队中', en: 'Queued')
                  : context.l10n.tr(
                      '下载中 · ${(progress * 100).floor()}%',
                      en: 'Downloading · ${(progress * 100).floor()}%',
                    ),
            2 => context.l10n.tr('下载失败', en: 'Failed'),
            3 => context.l10n.tr('正在删除', en: 'Deleting'),
            4 => context.l10n.tr('已暂停', en: 'Paused'),
            _ => context.l10n.tr('已添加到下载列表', en: 'Already in Downloads'),
          }
        : null;
    final foreground = status == 2
        ? colors.error
        : status == 1
        ? _downloadGreen(context)
        : colors.onSurfaceVariant;
    final title = chapter.name.trim().isEmpty || chapter.name == chapter.sort
        ? context.l10n.tr('第 ${chapter.sort} 章', en: 'Chapter ${chapter.sort}')
        : '${chapter.sort} · ${chapter.name}';
    return Semantics(
      selected: selected,
      enabled: enabled,
      button: true,
      child: Material(
        color: selected
            ? colors.primaryContainer
            : existing
            ? colors.surfaceContainerLow
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 12 : 14),
          side: BorderSide(
            color: selected
                ? colors.primary.withValues(alpha: .5)
                : colors.outlineVariant.withValues(alpha: .6),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('download-chapter-${chapter.id}'),
          onTap: !enabled
              ? null
              : () => setState(() {
                  toggleSelectedDownloadChapterId(
                    _selected,
                    _existing.keys.toSet(),
                    chapter.id,
                  );
                  _submitFailed = false;
                }),
          child: Stack(
            children: [
              if (selected)
                PositionedDirectional(
                  start: 0,
                  top: 12,
                  bottom: 12,
                  child: Container(
                    key: ValueKey('download-selection-accent-${chapter.id}'),
                    width: 3,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact ? 52 : 64),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 12 : 16,
                    vertical: compact ? 10 : 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: selected
                                    ? colors.onPrimaryContainer
                                    : colors.onSurface,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                            if (label != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                label,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: foreground,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (existing) ...[
                        const SizedBox(width: 12),
                        ExcludeSemantics(
                          child: _chapterStatusIcon(
                            context,
                            chapter.id,
                            status,
                            progress,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chapterStatusIcon(
    BuildContext context,
    int id,
    int? status,
    double? progress,
  ) {
    final colors = Theme.of(context).colorScheme;
    if (status == 1) {
      return Icon(
        Icons.check_rounded,
        color: _downloadGreen(context),
        size: 26,
      );
    }
    if (status == 2 || status == 3 || status == 4) {
      return Icon(
        switch (status) {
          2 => Icons.error_outline_rounded,
          3 => Icons.delete_outline_rounded,
          _ => Icons.pause_rounded,
        },
        color: status == 2 ? colors.error : colors.onSurfaceVariant,
        size: 24,
      );
    }
    return SizedBox.square(
      dimension: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              key: ValueKey('download-progress-$id'),
              // An unknown image list is queued, not indeterminate progress.
              value: progress ?? 0,
              strokeWidth: 2.5,
              strokeCap: StrokeCap.round,
              color: _downloadGreen(context),
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF555B60)
                  : const Color(0xFFD6DBDE),
            ),
          ),
          Icon(Icons.arrow_downward_rounded, color: colors.primary, size: 19),
        ],
      ),
    );
  }

  Widget _selectionBar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: _selectionBarKey,
      color: colors.surface,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1008),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final expanded =
                      constraints.maxWidth >= 600 &&
                      MediaQuery.textScalerOf(context).scale(14) < 21;
                  final action = _downloadButton(context, expanded: expanded);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_submitFailed) ...[
                        Text(
                          context.l10n.tr(
                            '未能开始下载，已保留选择。请重试。',
                            en: 'Could not start. Your selection is kept; please retry.',
                          ),
                          style: TextStyle(color: colors.error),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (expanded)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.l10n.tr(
                                  '已选择 ${_selected.length} 个章节',
                                  en: '${_selected.length} ${_selected.length == 1 ? 'chapter' : 'chapters'} selected',
                                ),
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            const SizedBox(width: 24),
                            SizedBox(width: 260, child: action),
                          ],
                        )
                      else
                        action,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _downloadButton(BuildContext context, {required bool expanded}) {
    final colors = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final label = _submitting
        ? l10n.tr('正在添加…', en: 'Adding chapters…')
        : !expanded && _selected.isNotEmpty
        ? l10n.tr(
            '下载 ${_selected.length} 个章节',
            en: 'Download ${_selected.length} ${_selected.length == 1 ? 'chapter' : 'chapters'}',
          )
        : expanded
        ? l10n.tr('下载所选章节', en: 'Download selected')
        : _loaded && _available.isEmpty
        ? l10n.tr('全部章节已添加', en: 'All chapters added')
        : l10n.tr('选择章节后下载', en: 'Select chapters to download');
    return FilledButton.icon(
      key: const ValueKey('start-download'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        disabledBackgroundColor: colors.onSurface.withValues(alpha: .12),
        disabledForegroundColor: colors.onSurface.withValues(alpha: .38),
      ),
      onPressed: _busy || !_loaded || _loadFailed || _selected.isEmpty
          ? null
          : _submit,
      icon: _submitting
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.download_outlined),
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}
