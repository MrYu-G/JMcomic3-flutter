import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/entities.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'chapter_flow.dart';

class ComicDetailChapters extends StatelessWidget {
  final AlbumResponse album;
  final Future<ViewLog?> viewFuture;
  final void Function(int chapterId, int page) onRead;

  const ComicDetailChapters({
    required this.album,
    required this.viewFuture,
    required this.onRead,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (album.series.isEmpty) {
      return _chapterPanel(context, _singleChapter(context));
    }
    return FutureBuilder<ViewLog?>(
      future: viewFuture,
      builder: (context, snapshot) {
        final log = snapshot.data;
        return ComicChapterButtons(
          chapters: album.series,
          lastChapterId: log?.id == album.id ? log?.lastViewChapterId : null,
          onRead: onRead,
        );
      },
    );
  }

  Widget _singleChapter(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        children: [
          Text(
            context.l10n.tr('单章节作品', en: 'Single chapter'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.tr(
              '点击下方开始阅读，或直接打开本章。',
              en: 'Start reading below, or open this chapter.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w400,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            key: ValueKey('comic-detail-chapter-${album.id}'),
            style: TextButton.styleFrom(
              foregroundColor: _accent(context),
              minimumSize: const Size(0, 48),
              textStyle: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
            onPressed: () => onRead(album.id, 0),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: Text(
              context.l10n.tr('打开本章', en: 'Open chapter'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Color _accent(BuildContext context) => _chapterAccent(context);
}

/// Shared by online details and the downloaded album's offline reading entry.
class ComicChapterButtons extends StatelessWidget {
  final List<Series> chapters;
  final int? lastChapterId;
  final void Function(int chapterId, int page) onRead;
  final String keyPrefix;

  const ComicChapterButtons({
    required this.chapters,
    required this.onRead,
    this.lastChapterId,
    this.keyPrefix = 'comic-detail-chapter',
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final history = context.l10n.tr('上次阅读', en: 'Last read');
    return _chapterPanel(
      context,
      ChapterFlow(
        labels: [
          for (final chapter in chapters)
            (
              title: _chapterTitle(chapter),
              subtitle: chapter.id == lastChapterId ? history : null,
              trailingWidth: 0,
            ),
        ],
        itemBuilder: (context, index) => _chapterButton(
          context,
          chapters[index],
          chapters[index].id == lastChapterId,
        ),
      ),
    );
  }

  String _chapterTitle(Series chapter) {
    final sort = chapter.sort.trim();
    final name = chapter.name.trim();
    if (sort.isEmpty) return name;
    if (name.isEmpty || name == sort) return sort;
    return '$sort - $name';
  }

  Widget _chapterButton(BuildContext context, Series chapter, bool lastRead) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = _accent(context);
    final color = lastRead
        ? accent.withValues(alpha: dark ? .12 : .07)
        : dark
        ? Colors.white.withValues(alpha: .05)
        : Colors.white;
    return Semantics(
      selected: lastRead,
      child: OutlinedButton(
        key: ValueKey('$keyPrefix-${chapter.id}'),
        style: OutlinedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: lastRead ? accent : theme.colorScheme.onSurface,
          minimumSize: const Size(56, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: chapterHorizontalPadding,
            vertical: 12,
          ),
          side: BorderSide(
            color: lastRead
                ? accent.withValues(alpha: .3)
                : theme.colorScheme.onSurface.withValues(alpha: .06),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: chapterTitleStyle(context),
        ),
        onPressed: () => onRead(chapter.id, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(_chapterTitle(chapter), textAlign: TextAlign.center),
            if (lastRead) ...[
              const SizedBox(height: 4),
              Text(
                context.l10n.tr('上次阅读', en: 'Last read'),
                style: chapterSubtitleStyle,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _accent(BuildContext context) => _chapterAccent(context);
}

Color _chapterAccent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF22D3EE)
    : const Color(0xFF087F9B);

Widget _chapterPanel(BuildContext context, Widget child) => Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: .03)
        : const Color(0xFFF4F5F7),
    borderRadius: BorderRadius.circular(12),
  ),
  child: child,
);
