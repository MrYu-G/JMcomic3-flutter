import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/network_host_probes.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/network_probe_status.dart';

class NetworkHostDialog extends StatelessWidget {
  const NetworkHostDialog({
    required this.title,
    required this.children,
    required this.onManualInput,
    this.refreshAction,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback onManualInput;
  final Widget? refreshAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      constraints: const BoxConstraints(maxWidth: 420),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 8, 4),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    ?refreshAction,
                  ],
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            Divider(height: 1, color: theme.colorScheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 4,
                overflowSpacing: 2,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.l10n.tr('取消', en: 'Cancel')),
                  ),
                  TextButton.icon(
                    onPressed: onManualInput,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(context.l10n.tr('手动输入', en: 'Manual input')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NetworkHostOption extends StatelessWidget {
  const NetworkHostOption({
    required this.host,
    required this.selected,
    required this.probe,
    required this.onTap,
    super.key,
  });

  final String host;
  final bool selected;
  final NetworkHostProbe probe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(10);
    return Semantics(
      selected: selected,
      button: true,
      child: Ink(
        decoration: selected
            ? BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: radius,
              )
            : null,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Tooltip(
                      message: host,
                      excludeFromSemantics: true,
                      child: Text(
                        host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: selected
                              ? colors.onPrimaryContainer
                              : colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 100),
                    child: ValueListenableBuilder(
                      valueListenable: probe,
                      builder: (context, result, _) =>
                          NetworkProbeStatus(probe: result),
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
}
