import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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
    final response =
        await methods.forum(widget.mode, widget.aid, widget.uid, _page);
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
    final response =
        await methods.forum(widget.mode, widget.aid, widget.uid, page);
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
      successBuilder: (
        BuildContext context,
        AsyncSnapshot<CommentPage> snapshot,
      ) {
        final page = _page;
        return Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPrePage(),
            ...snapshot.requireData.list.map((e) => _buildComment(
                  context,
                  e,
                  true,
                  widget.mode,
                  widget.gotoComic,
                  reloadComment: () => _reloadComment(e.CID, page),
                )),
            _buildNextPage(),
            ...widget.aid != null
                ? [
                    _buildPostComment(
                      context,
                      null,
                      widget.aid!,
                      () {
                        if (!mounted) return;
                        setState(() {
                          _future = _loadPage();
                        });
                      },
                    ),
                  ]
                : [],
          ],
        );
      },
    );
  }

  Widget _buildPrePage() {
    if (_page > 1) {
      return InkWell(
        onTap: () {
          setState(() {
            _page--;
            _future = _loadPage();
          });
        },
        child: Container(
          padding: const EdgeInsets.all(30),
          child: Center(
            child: Text(context.l10n.tr('上一页', en: 'Prev')),
          ),
        ),
      );
    }
    return Container();
  }

  Widget _buildNextPage() {
    if (_page < _maxPage) {
      return InkWell(
        onTap: () {
          setState(() {
            _page++;
            _future = _loadPage();
          });
        },
        child: Container(
          padding: const EdgeInsets.all(30),
          child: Center(
            child: Text(context.l10n.tr('下一页', en: 'Next')),
          ),
        ),
      );
    }
    return Container();
  }
}

Widget _buildComment(
  BuildContext context,
  Comment comment,
  bool jumpList,
  String? mode,
  bool gotoComic, {
  Future<Comment?> Function()? reloadComment,
}) {
  return InkWell(
    onTap: () {
      if (!jumpList) {
        return;
      }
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
    ),
  );
}

Widget _buildPostComment(
    BuildContext context, int? parentId, int aid, Function? f) {
  return InkWell(
    onTap: () async {
      final l10n = context.l10n;
      if (!await ensureJwtAccess(
        context,
        feature: l10n.tr("发表评论", en: "Post comment"),
      )) {
        return;
      }
      if (!context.mounted) return;
      String? text = await displayTextInputDialog(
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
            defaultToast(
                context, l10n.tr("评论成功", en: "Comment posted"));
            f?.call();
          }
        } catch (e, st) {
          debugPrient("$e\n$st");
          if (!context.mounted) return;
          defaultToast(context, l10n.tr("评论失败", en: "Comment failed"));
        }
      }
    },
    child: Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            width: .25,
            style: BorderStyle.solid,
            color: Colors.grey.shade500.withOpacity(.5),
          ),
          bottom: BorderSide(
            width: .25,
            style: BorderStyle.solid,
            color: Colors.grey.shade500.withOpacity(.5),
          ),
        ),
      ),
      padding: const EdgeInsets.all(30),
      child: Center(
        child: Text(context.l10n.tr('我有话要讲', en: 'Say something')),
      ),
    ),
  );
}

class _ComicCommentItem extends StatefulWidget {
  // 清除缓存使用mode和aid
  final String? mode;
  final int? aid;
  final Comment comment;
  final bool gotoComic;

  const _ComicCommentItem({
    required this.mode,
    required this.aid,
    required this.comment,
    required this.gotoComic,
  });

  @override
  State<StatefulWidget> createState() => _ComicCommentItemState();
}

class _ComicCommentItemState extends State<_ComicCommentItem> {
  var likeLoading = false;

  @override
  Widget build(BuildContext context) {
    final contentFontSize = (Theme.of(context).textTheme.bodyMedium?.fontSize ??
            14) +
        currentFontSizeAdjust(FontSizeAdjustType.fontSizeAdjustCommentContent);

    var comment = widget.comment;
    var theme = Theme.of(context);
    var nameStyle = const TextStyle(fontWeight: FontWeight.w500);
    var levelStyle = TextStyle(
      fontSize: 12,
      color: theme.colorScheme.secondary.withOpacity(.8),
    );
    var gotoComicStyle = TextStyle(
      color: theme.colorScheme.secondary.withOpacity(.5),
    );
    var datetimeStyle = TextStyle(
        color: theme.textTheme.bodyMedium?.color?.withOpacity(.6),
        fontSize: 12);
    var content = comment.content
        .replaceAll(
          "<div style='flex-direction:row;flex-wrap:wrap;'>",
          "",
        )
        .replaceAll("</div>", "");
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            width: .25,
            style: BorderStyle.solid,
            color: Colors.grey.shade500.withOpacity(.5),
          ),
          bottom: BorderSide(
            width: .25,
            style: BorderStyle.solid,
            color: Colors.grey.shade500.withOpacity(.5),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(comment.photo),
          Container(width: 5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return SizedBox(
                      width: constraints.maxWidth,
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(comment.nickname, style: nameStyle),
                          Text(
                            comment.addtime,
                            style: datetimeStyle,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                Container(height: 3),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return SizedBox(
                      width: constraints.maxWidth,
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text("Lv.${comment.expinfo.level}",
                              style: levelStyle),
                          Text.rich(TextSpan(
                            style: levelStyle,
                            children: [
                              comment.replys.isNotEmpty
                                  ? TextSpan(children: [
                                      WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Icon(Icons.message,
                                            size: 13,
                                            color: theme.colorScheme.secondary
                                                .withOpacity(.7)),
                                      ),
                                      WidgetSpan(child: Container(width: 5)),
                                      TextSpan(
                                        text: '${comment.replys.length}',
                                      ),
                                    ])
                                  : const TextSpan(),
                              WidgetSpan(child: Container(width: 12)),
                              WidgetSpan(
                                  child: GestureDetector(
                                onTap: () async {
                                  setState(() {
                                    likeLoading = true;
                                  });
                                },
                                child: Text.rich(
                                  TextSpan(style: levelStyle, children: [
                                    WidgetSpan(
                                      alignment: PlaceholderAlignment.middle,
                                      child: Icon(
                                        Icons.favorite,
                                        size: 13,
                                        color: theme.colorScheme.secondary
                                            .withOpacity(.7),
                                      ),
                                    ),
                                    WidgetSpan(child: Container(width: 5)),
                                    TextSpan(
                                      text: '${comment.likes}',
                                    ),
                                  ]),
                                ),
                              )),
                            ],
                          )),
                        ],
                      ),
                    );
                  },
                ),
                Container(height: 5),
                GestureDetector(
                  onLongPress: () {
                    confirmCopy(
                      context,
                      comment.content
                          .replaceAll(
                            "<div style='flex-direction:row;flex-wrap:wrap;'>",
                            "",
                          )
                          .replaceAll("</div>", ""),
                    );
                  },
                  child: Text.rich(
                    TextSpan(
                      children: content.length < 200
                          ? [...parseCommentBody(content)]
                          : [
                              ...parseCommentBody(content.substring(0, 200)),
                              TextSpan(text: "..."),
                              TextSpan(
                                text:
                                    context.l10n.tr("  全文", en: "  Full text"),
                                style: TextStyle(
                                  color: theme.colorScheme.secondary
                                      .withOpacity(.5),
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) => TextPreviewScreen(
                                          text: content,
                                        ),
                                      ),
                                    );
                                  },
                              ),
                            ],
                    ),
                    style: TextStyle(
                      fontSize: contentFontSize,
                    ),
                  ),
                ),
                ...widget.gotoComic
                    ? [
                        Container(height: 8),
                        GestureDetector(
                          onTap: () {
                            if (comment.AID != null) {
                              Navigator.push(context, MaterialPageRoute(
                                  builder: (BuildContext context) {
                                return ComicInfoScreen(comment.AID!, null);
                              }));
                            }
                          },
                          child: LayoutBuilder(
                            builder: (
                              BuildContext context,
                              BoxConstraints constraints,
                            ) {
                              return SizedBox(
                                width: constraints.maxWidth,
                                child: Text(
                                  comment.name,
                                  style: gotoComicStyle,
                                  textAlign: TextAlign.right,
                                ),
                              );
                            },
                          ),
                        ),
                      ]
                    : [],
              ],
            ),
          ),
        ],
      ),
    );
  }

  //<img style="width:18px;height:18px" src="https://www.cdnxxx-proxy.xyz/media/emoji/0002.png" alt="doge" />
  List<InlineSpan> parseCommentBody(String comment) {
    var regex = RegExp(
        r'<img style=\"width:18px;height:18px\" src=\"(.*?)\" alt=\"(.*?)\" />');
    var matches = regex.allMatches(comment);
    if (matches.isNotEmpty) {
      var list = comment.split(regex);
      var spans = <InlineSpan>[];
      for (var i = 0; i < list.length; i++) {
        spans.add(TextSpan(text: list[i]));
        if (i < list.length - 1) {
          spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Image.network(
              matches.elementAt(i).group(1)!,
              width: 18,
              height: 18,
              fit: BoxFit.cover,
            ),
          ));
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
    return Scaffold(
      appBar: AppBar(),
      body: Column(
        children: [
          _ComicCommentItem(
            mode: widget.mode,
            aid: widget.aid,
            comment: _comment,
            gotoComic: false,
          ),
          const Divider(),
          Expanded(
            child: ListView(
              children: [
                ..._comment.replys.map((e) => _buildComment(
                      context,
                      e,
                      false,
                      widget.mode,
                      false,
                    )),
                if (_refreshing)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(context.l10n.tr('正在刷新回复…',
                            en: 'Refreshing replies…')),
                      ],
                    ),
                  ),
                if (_refreshFailed)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          context.l10n.tr('回复已发表，但暂时无法刷新回复列表。',
                              en: 'Reply posted. Unable to refresh replies.'),
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _refreshReplies,
                          child: Text(context.l10n.tr('重试刷新',
                              en: 'Retry refresh')),
                        ),
                      ],
                    ),
                  ),
                if (!_refreshing)
                  _buildPostComment(
                    context,
                    _comment.CID,
                    widget.aid,
                    _refreshReplies,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
