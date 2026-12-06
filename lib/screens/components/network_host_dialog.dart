import 'package:flutter/material.dart';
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 8,
                children: [
                  Text(title, style: theme.textTheme.titleLarge),
                  ?refreshAction,
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.l10n.tr('取消', en: 'Cancel')),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: onManualInput,
                    icon: const Icon(Icons.edit_outlined, size: 18),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected
              ? colors.secondaryContainer
              : colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? colors.primary : colors.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          host,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: selected ? FontWeight.w600 : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ListenableBuilder(
                          listenable: probe,
                          builder: (context, _) => Wrap(
                            spacing: 12,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (probe.result != null)
                                DefaultTextStyle(
                                  style: theme.textTheme.bodySmall!.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                  child: NetworkProbeStatus(
                                    probe: probe.result!,
                                  ),
                                ),
                              TextButton.icon(
                                onPressed: probe.running ? null : probe.run,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  minimumSize: const Size(0, 32),
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.speed, size: 16),
                                label: Text(
                                  probe.result == null
                                      ? context.l10n.tr('测速', en: 'Test')
                                      : context.l10n.tr('重测', en: 'Retest'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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

class NetworkHostProbe extends ChangeNotifier {
  NetworkHostProbe(this.request);

  final Future<int> Function() request;
  Future<int>? result;
  bool running = false;
  bool _disposed = false;

  Future<void> run() async {
    if (running || _disposed) return;
    running = true;
    result = Future<int>.sync(request);
    notifyListeners();
    try {
      await result;
    } catch (_) {
      // 失败由状态组件展示；保留结果直到用户主动重测。
    } finally {
      running = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
