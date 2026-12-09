import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/log.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'error_types.dart';

class ContentError extends StatelessWidget {
  final Object? error;
  final StackTrace? stackTrace;
  final Future<void> Function() onRefresh;

  const ContentError({
    Key? key,
    required this.error,
    required this.stackTrace,
    required this.onRefresh,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rawError = "$error".trim();
    final type = errorType(rawError);
    final (IconData iconData, String message) = switch (type) {
      ERROR_TYPE_NETWORK => (
        Icons.wifi_off_rounded,
        context.l10n.tr(
          "无法连接到网络，请检查后重试",
          en: "Cannot connect. Please check your network",
        ),
      ),
      ERROR_TYPE_PERMISSION => (
        Icons.folder_off_outlined,
        context.l10n.tr("没有权限或路径不可用", en: "No permission or path unavailable"),
      ),
      ERROR_TYPE_TIME => (
        Icons.schedule_outlined,
        context.l10n.tr("请检查设备时间设置", en: "Please check device time"),
      ),
      ERROR_TYPE_UNDER_REVIEW => (
        Icons.visibility_off_outlined,
        context.l10n.tr(
          "内容暂不可用或审核中",
          en: "Resource is unavailable or under review",
        ),
      ),
      _ => (
        Icons.error_outline_rounded,
        context.l10n.tr("加载失败，请稍后重试", en: "Unable to load. Please retry"),
      ),
    };

    debugPrient("$error");
    debugPrient("$stackTrace");

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: .7),
                          ),
                        ),
                        child: Icon(
                          iconData,
                          size: 28,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        message,
                        style: theme.textTheme.titleSmall,
                        textAlign: TextAlign.center,
                      ),
                      if (rawError.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          rawError,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton.tonalIcon(
                        onPressed: onRefresh,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(context.l10n.tr('重新加载', en: 'Reload')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
