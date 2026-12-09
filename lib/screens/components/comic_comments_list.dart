import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/screens/components/dialogs.dart';
import 'package:jmcomic3/screens/components/feedback.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/configs/app_font_size.dart';
import 'package:jmcomic3/configs/login.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/item_builder.dart';

import '../comic_info_screen.dart';
import 'avatar.dart';
import 'text_preview_screen.dart';

class ComicCommentsList extends StatefulWidget {
  final String? mode;
  final int? aid;
  final int? uid;
  final bool gotoComic;

  const ComicCommentsList({
    required this.mode,
    required this.aid,
    this.uid,
    this.gotoComic = false,
    Key? key,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _ComicCommentsListState();
}

class _ComicCommentsListState extends State<ComicCommentsList> {
  late Future<CommentPage> _future;
  int _maxPage = 1;
  int _page = 1;

  Future<CommentPage> _loadPage() async {
    final response = await methods.forum(
      widget.mode,
      widget.aid,
      widget.uid,
      _page,
    );
    if (_page == 1) {
      if (response.total == 0 || response.list.isEmpty) {
        _maxPage = 1;
      } else {
        _maxPage = (response.total / response.list.length).ceil();
      }
    }
    return response;
  }

  Future<Comment?> _reloadComment(int cid, int page) async {
    // Reload the originating page with its discussion/user filters intact.
    final response = await methods.forum(
      widget.mode,
      widget.aid,
      widget.uid,
      page,
    );
    if (mounted && _page == page) {
      setState(() {
        _future = Future.value(response);
      });
    }
    for (final comment in response.list) {
      if (comment.CID == cid) return comment;
    }
    return null;
  }

  @override
  void initState() {
    _future = _loadPage();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return ItemBuilder(
      future: _future,
      onRefresh: () async {
        setState(() {
          _future = _loadPage();
        });
      },
      successBuilder:
          (BuildContext context, AsyncSnapshot<CommentPage> snapshot) {
            final page = _page;
            final list = snapshot.requireData.list;
            return Column(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.aid != null)
                  _buildPostComment(context, null, widget.aid!, () {
                    if (!mounted) return;
                    setState(() {
                      _future = _loadPage();
                    });
                  }),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      context.l10n.tr('暂无评论', en: 'No comments yet'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  for (final item in list)
                    _buildComment(
                      context,
                      item,
                      true,
                      widget.mode,
                      widget.gotoComic,
                      reloadComment: () => _reloadComment(item.CID, page),
                    ),
                if (_maxPage > 1) _buildPaginationBar(),
              ],
            );
          },
    );
  }

  Widget _buildPaginationBar() {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 4,
        children: [
          TextButton.icon(
            onPressed: _page > 1
                ? () {
                    setState(() {
                      _page--;
                      _future = _loadPage();
                    });
                  }
                : null,
            icon: const Icon(Icons.chevron_left, size: 18),
            label: Text(context.l10n.tr('上一页', en: 'Prev')),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('$_page / $_maxPage', style: theme.textTheme.bodySmall),
          ),
          TextButton.icon(
            iconAlignment: IconAlignment.end,
            onPressed: _page < _maxPage
                ? () {
                    setState(() {
                      _page++;
                      _future = _loadPage();
                    });
                  }
                : null,
            icon: const Icon(Icons.chevron_right, size: 18),
            label: Text(context.l10n.tr('下一页', en: 'Next')),
          ),
        ],
      ),
    );
  }
}

Widget _buildComment(
  BuildContext context,
  Comment comment,
  bool jumpList,
  String? mode,
  bool gotoComic, {
  Future<Comment?> Function()? reloadComment,
  bool isReply = false,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: !jumpList
        ? null
        : () {
            if (comment.AID != null && reloadComment != null) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => _CommentChildrenScreen(
                    aid: comment.AID!,
                    mode: mode,
                    comment: comment,
                    reloadComment: reloadComment,
                  ),
                ),
              );
            }
          },
    child: _ComicCommentItem(
      aid: comment.AID,
      mode: mode,
      comment: comment,
      gotoComic: jumpList && gotoComic,
      showReplyHint: jumpList,
      isReply: isReply,
    ),
  );
}

Widget _buildPostComment(
  BuildContext context,
  int? parentId,
  int aid,
  Function? f,
) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          final l10n = context.l10n;
          if (!await ensureJwtAccess(
            context,
            feature: l10n.tr("发表评论", en: "Post comment"),
          )) {
            return;
          }
          if (!context.mounted) return;
          final text = await displayTextInputDialog(
            context,
            title: l10n.tr('请输入评论内容', en: 'Enter your comment'),
          );
          if (!context.mounted) return;
          if (text != null && text.isNotEmpty) {
            try {
              final data = await (parentId == null
                  ? methods.comment(aid, text)
                  : methods.childComment(aid, text, parentId));
              if (!context.mounted) return;
              if (!data.isSuccess) {
                defaultToast(
                  context,
                  data.msg.isNotEmpty
                      ? data.msg
                      : l10n.tr("评论失败", en: "Comment failed"),
                );
              } else {
                defaultToast(context, l10n.tr("评论成功", en: "Comment posted"));
                f?.call();
              }
            } catch (e, st) {
              debugPrient("$e\n$st");
              if (!context.mounted) return;
              defaultToast(context, l10n.tr("评论失败", en: "Comment failed"));
            }
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 17, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.l10n.tr('我有话要讲', en: 'Say something'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Icon(
                Icons.send_rounded,
                size: 16,
                color: scheme.onSurfaceVariant.withValues(alpha: .6),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ComicCommentItem extends StatelessWidget {
  final String? mode;
  final int? aid;
  final Comment comment;
  final bool gotoComic;
  final bool showReplyHint;
  final bool isReply;

  const _ComicCommentItem({
    required this.mode,
    required this.aid,
    required this.comment,
    required this.gotoComic,
    this.showReplyHint = false,
    this.isReply = false,
  });

  @override
  Widget build(BuildContext context) {
    final contentFontSize =
        (Theme.of(context).textTheme.bodyMedium?.fontSize ?? 14) +
        currentFontSizeAdjust(FontSizeAdjustType.fontSizeAdjustCommentContent);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = comment.content
        .replaceAll("<div style='flex-direction:row;flex-wrap:wrap;'>", "")
        .replaceAll("</div>", "");

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isReply ? 10 : 6,
        vertical: isReply ? 10 : 12,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            width: .7,
            color: scheme.outlineVariant.withValues(alpha: .55),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(comment.photo, size: isReply ? 32 : 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        comment.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Lv.${comment.expinfo.level}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  comment.addtime,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onLongPress: () => confirmCopy(context, content),
                  child: Text.rich(
                    TextSpan(
                      children: content.length < 200
                          ? [...parseCommentBody(content)]
                          : [
                              ...parseCommentBody(content.substring(0, 200)),
                              const TextSpan(text: '...'),
                              TextSpan(
                                text: context.l10n.tr(
                                  '  全文',
                                  en: '  Full text',
                                ),
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            TextPreviewScreen(text: content),
                                      ),
                                    );
                                  },
                              ),
                            ],
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: contentFontSize,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.favorite,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${comment.likes}',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                    if (showReplyHint || comment.replys.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 14,
                            color: comment.replys.isNotEmpty
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            comment.replys.isNotEmpty
                                ? '${comment.replys.length}'
                                : context.l10n.tr('回复', en: 'Reply'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: comment.replys.isNotEmpty
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (gotoComic && comment.name.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      if (comment.AID != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (BuildContext context) {
                              return ComicInfoScreen(comment.AID!, null);
                            },
                          ),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        comment.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  //<img style="width:18px;height:18px" src="https://www.cdnxxx-proxy.xyz/media/emoji/0002.png" alt="doge" />
  List<InlineSpan> parseCommentBody(String comment) {
    final regex = RegExp(
      r'<img style=\"width:18px;height:18px\" src=\"(.*?)\" alt=\"(.*?)\" />',
    );
    final matches = regex.allMatches(comment);
    if (matches.isNotEmpty) {
      final list = comment.split(regex);
      final spans = <InlineSpan>[];
      for (var i = 0; i < list.length; i++) {
        spans.add(TextSpan(text: list[i]));
        if (i < list.length - 1) {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Image.network(
                matches.elementAt(i).group(1)!,
                width: 18,
                height: 18,
                fit: BoxFit.cover,
              ),
            ),
          );
        }
      }
      return spans;
    }
    return [TextSpan(text: comment)];
  }
}

class _CommentChildrenScreen extends StatefulWidget {
  final String? mode;
  final int aid;
  final Comment comment;
  final Future<Comment?> Function() reloadComment;

  const _CommentChildrenScreen({
    required this.mode,
    required this.aid,
    required this.comment,
    required this.reloadComment,
    Key? key,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _CommentChildrenScreenState();
}

class _CommentChildrenScreenState extends State<_CommentChildrenScreen> {
  late Comment _comment = widget.comment;
  bool _refreshing = false;
  bool _refreshFailed = false;

  Future<void> _refreshReplies() async {
    if (!mounted || _refreshing) return;
    setState(() {
      _refreshing = true;
      _refreshFailed = false;
    });
    try {
      final comment = await widget.reloadComment();
      if (!mounted) return;
      setState(() {
        if (comment != null) _comment = comment;
        _refreshFailed = comment == null;
      });
    } catch (e, st) {
      debugPrient("$e\n$st");
      if (mounted) setState(() => _refreshFailed = true);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final replyCount = _comment.replys.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          replyCount > 0
              ? context.l10n.tr(
                  '评论详情 ($replyCount)',
                  en: 'Comment thread ($replyCount)',
                )
              : context.l10n.tr('评论详情', en: 'Comment thread'),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            children: [
              _ComicCommentItem(
                mode: widget.mode,
                aid: widget.aid,
                comment: _comment,
                gotoComic: false,
              ),
              if (replyCount > 0) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
                  child: Text(
                    context.l10n.tr(
                      '全部回复 ($replyCount)',
                      en: 'Replies ($replyCount)',
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow.withValues(alpha: .6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      for (final reply in _comment.replys)
                        _buildComment(
                          context,
                          reply,
                          false,
                          widget.mode,
                          false,
                          isReply: true,
                        ),
                    ],
                  ),
                ),
              ],
              if (_refreshing)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        context.l10n.tr('正在刷新回复…', en: 'Refreshing replies…'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              if (_refreshFailed)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        context.l10n.tr(
                          '回复已发表，但暂时无法刷新回复列表。',
                          en: 'Reply posted. Unable to refresh replies.',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      TextButton(
                        onPressed: _refreshReplies,
                        child: Text(
                          context.l10n.tr('重试刷新', en: 'Retry refresh'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _refreshing
          ? null
          : SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: _buildPostComment(
                      context,
                      _comment.CID,
                      widget.aid,
                      _refreshReplies,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
