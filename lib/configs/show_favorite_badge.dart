import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

import 'bool_property.dart';

const _propertyName = 'show_favorite_badge';

Future<void> initShowFavoriteBadge() async {
  favoriteStatus.setEnabled(
    parseBoolPropertyValue(
      await methods.loadProperty(_propertyName),
      fallback: true,
    ),
  );
}

class ShowFavoriteBadgeSetting extends StatefulWidget {
  const ShowFavoriteBadgeSetting({super.key});

  @override
  State<ShowFavoriteBadgeSetting> createState() =>
      _ShowFavoriteBadgeSettingState();
}

class _ShowFavoriteBadgeSettingState extends State<ShowFavoriteBadgeSetting> {
  bool _saving = false;

  Future<void> _save(bool value) async {
    setState(() => _saving = true);
    final l10n = context.l10n;
    try {
      await methods.saveProperty(_propertyName, '$value');
      favoriteStatus.setEnabled(value);
    } catch (_) {
      if (mounted) {
        defaultToast(
          context,
          l10n.tr('保存失败，请重试', en: 'Could not save. Retry.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  String _subtitle(AppLocalizations l10n) {
    if (!favoriteStatus.enabled) {
      return l10n.tr('不显示收藏书签', en: 'Favorite bookmarks are hidden');
    }
    if (!favoriteStatus.signedIn) {
      return l10n.tr(
        '登录后在封面上显示收藏书签',
        en: 'Show bookmarks on covers after signing in',
      );
    }
    if (favoriteStatus.loading) {
      return l10n.tr('正在加载收藏状态…', en: 'Loading favorite status…');
    }
    if (favoriteStatus.error != null) {
      return l10n.tr(
        '收藏状态加载失败，点击刷新重试',
        en: 'Could not load favorites. Refresh to retry.',
      );
    }
    return l10n.tr(
      '在已收藏漫画的封面上显示书签',
      en: 'Show bookmarks on favorited comic covers',
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: favoriteStatus,
    builder: (context, _) {
      final l10n = context.l10n;
      return SwitchListTile(
        key: const ValueKey('show-favorite-badge-setting'),
        title: Text(l10n.tr('显示已收藏标记', en: 'Show favorite badges')),
        subtitle: Text(_subtitle(l10n)),
        secondary: favoriteStatus.enabled && favoriteStatus.signedIn
            ? IconButton(
                key: const ValueKey('refresh-favorite-badges'),
                tooltip: l10n.tr('刷新收藏状态', en: 'Refresh favorite status'),
                onPressed: favoriteStatus.loading
                    ? null
                    : favoriteStatus.refresh,
                icon: favoriteStatus.loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              )
            : const Icon(Icons.bookmark_added_outlined),
        value: favoriteStatus.enabled,
        onChanged: _saving ? null : _save,
      );
    },
  );
}
