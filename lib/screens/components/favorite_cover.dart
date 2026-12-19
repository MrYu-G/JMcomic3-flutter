import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

/// Positioned overlays never change the cover's size or intercept its gestures.
/// Subscribes selectively so unrelated favorite updates do not rebuild this cover.
class FavoriteCover extends StatefulWidget {
  const FavoriteCover({
    super.key,
    required this.comicId,
    required this.child,
    this.alignment = Alignment.bottomRight,
  });

  final int comicId;
  final Widget child;
  final Alignment alignment;

  @override
  State<FavoriteCover> createState() => _FavoriteCoverState();
}

class _FavoriteCoverState extends State<FavoriteCover> {
  late bool _visible = favoriteStatus.isBadgeVisible(widget.comicId);

  @override
  void initState() {
    super.initState();
    favoriteStatus.addListener(_syncVisibility);
  }

  @override
  void didUpdateWidget(covariant FavoriteCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.comicId != widget.comicId) {
      _visible = favoriteStatus.isBadgeVisible(widget.comicId);
    }
  }

  @override
  void dispose() {
    favoriteStatus.removeListener(_syncVisibility);
    super.dispose();
  }

  void _syncVisibility() {
    final next = favoriteStatus.isBadgeVisible(widget.comicId);
    if (next != _visible) {
      setState(() => _visible = next);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (_visible)
        Positioned.fill(
          child: IgnorePointer(
            child: _FavoriteBadge(
              comicId: widget.comicId,
              alignment: widget.alignment,
            ),
          ),
        ),
    ],
  );
}

class _FavoriteBadge extends StatelessWidget {
  const _FavoriteBadge({required this.comicId, required this.alignment});

  static const _decoration = BoxDecoration(
    color: Color(0xFFEF6C00),
    borderRadius: BorderRadius.all(Radius.circular(5)),
    border: Border.fromBorderSide(BorderSide(color: Colors.white, width: 1)),
    boxShadow: [
      BoxShadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1)),
    ],
  );

  final int comicId;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 90;
      return Align(
        alignment: alignment,
        child: Padding(
          padding: EdgeInsets.all(compact ? 3 : 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Semantics(
              label: context.l10n.tr('已收藏', en: 'Favorited'),
              child: Container(
                key: ValueKey('favorite-badge-$comicId'),
                width: compact ? 20 : 24,
                height: compact ? 22 : 26,
                decoration: _decoration,
                child: Icon(
                  Icons.bookmark,
                  size: compact ? 14 : 18,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
