import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/screens/components/feedback.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/configs/auto_clean.dart';
import 'package:jmcomic3/configs/network_api_host.dart';
import 'package:jmcomic3/configs/network_cdn_host.dart';
import 'package:jmcomic3/configs/pager_column_number.dart';
import 'package:jmcomic3/configs/pager_controller_mode.dart';
import 'package:jmcomic3/configs/pager_cover_rate.dart';
import 'package:jmcomic3/configs/pager_view_mode.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'network_api_host_setting.dart';
import 'network_cdn_host_setting.dart';

class BrowserBottomSheetAction extends StatelessWidget {
  const BrowserBottomSheetAction({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.l10n.tr('显示与线路选项', en: 'Display & route options'),
      onPressed: () {
        _displayBrowserBottomSheet(context);
      },
      icon: const Icon(Icons.tune_rounded),
    );
  }
}

Future<void> _displayBrowserBottomSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) => const _BrowserBottomSheet(),
  );
}

class _BrowserBottomSheet extends StatefulWidget {
  const _BrowserBottomSheet();

  @override
  State<StatefulWidget> createState() => _BrowserBottomSheetState();
}

class _BrowserBottomSheetState extends State<_BrowserBottomSheet> {
  bool _manualCleaning = false;

  bool get _cleaning => _manualCleaning || cacheCleaningInProgress;

  @override
  void initState() {
    currentPagerControllerModeEvent.subscribe(_setState);
    currentPagerViewModeEvent.subscribe(_setState);
    super.initState();
  }

  @override
  void dispose() {
    currentPagerControllerModeEvent.unsubscribe(_setState);
    currentPagerViewModeEvent.unsubscribe(_setState);
    super.dispose();
  }

  void _setState(_) {
    if (mounted) setState(() {});
  }

  Future<void> _runManualClean() async {
    if (_cleaning) {
      return;
    }
    setState(() {
      _manualCleaning = true;
    });
    defaultToast(
      context,
      context.l10n.tr('开始清理缓存', en: 'Start cleaning cache'),
    );
    final result = await cleanCache();
    if (!mounted) {
      return;
    }
    setState(() {
      _manualCleaning = false;
    });
    if (result.success) {
      defaultToast(
        context,
        context.l10n.tr(
          '清理完成 (${result.duration.inMilliseconds}ms)',
          en: 'Cleanup complete (${result.duration.inMilliseconds}ms)',
        ),
      );
      return;
    }
    debugPrient('clean cache failed: ${result.error}');
    defaultToast(
      context,
      context.l10n.tr(
        '清理失败，请稍后重试',
        en: 'Cleanup failed, please try again later',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = [
      (
        icon: Icons.view_quilt_outlined,
        title: currentPagerViewModeName(context),
        onPressed: () async {
          await choosePagerViewMode(context);
          if (mounted) setState(() {});
        },
      ),
      (
        icon: Icons.view_day_outlined,
        title: currentPagerControllerModeName(context),
        onPressed: () async {
          await choosePagerControllerMode(context);
          if (mounted) setState(() {});
        },
      ),
      (
        icon: Icons.grid_view_outlined,
        title: pagerCoverRateName(currentPagerCoverRate, context),
        onPressed: () async {
          await choosePagerCoverRate(context);
          if (mounted) setState(() {});
        },
      ),
      (
        icon: Icons.view_column_outlined,
        title: l10n.tr('$pagerColumnNumber 列', en: '$pagerColumnNumber cols'),
        onPressed: () async {
          await choosePagerColumnCount(context);
          if (mounted) setState(() {});
        },
      ),
      (
        icon: Icons.cleaning_services_outlined,
        title: _cleaning
            ? l10n.tr('清理中...', en: 'Cleaning...')
            : l10n.tr('清理', en: 'Clean'),
        onPressed: _cleaning ? null : _runManualClean,
      ),
      (
        icon: Icons.auto_delete_outlined,
        title: autoCleanNameOf(context),
        onPressed: () async {
          await chooseAutoClean(context);
          if (mounted) setState(() {});
        },
      ),
      (
        icon: Icons.alt_route_rounded,
        title: currentApiHostName,
        onPressed: () async {
          await chooseApiHost(context);
          if (mounted) setState(() {});
        },
      ),
      (
        icon: Icons.dns_outlined,
        title: currentCdnHostName,
        onPressed: () async {
          await chooseCdnHost(context);
          if (mounted) setState(() {});
        },
      ),
    ];

    final compact = MediaQuery.sizeOf(context).width < 840;
    return SafeArea(
      top: false,
      child: Padding(
        // Lift the grid on phones so actions stay in comfortable one-hand reach.
        padding: EdgeInsets.fromLTRB(16, 4, 16, compact ? 48 : 22),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < 340 ? 2 : 4;
            final spacing = 10.0;
            final itemWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      l10n.tr('显示与线路', en: 'Display & routes'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (final item in items)
                        SizedBox(
                          width: itemWidth,
                          child: _sheetTile(
                            icon: item.icon,
                            title: item.title,
                            onPressed: item.onPressed,
                            compact: compact,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _sheetTile({
    required IconData icon,
    required String title,
    required VoidCallback? onPressed,
    required bool compact,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final disabled = onPressed == null;
    final fg = disabled
        ? scheme.onSurface.withValues(alpha: .38)
        : scheme.onSurface;
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 8,
            vertical: compact ? 14 : 12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: disabled ? fg : scheme.primary),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
