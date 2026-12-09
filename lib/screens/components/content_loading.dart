import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

class ContentLoading extends StatelessWidget {
  final String? label;

  const ContentLoading({Key? key, this.label}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 34,
              height: 34,
              child: CircularProgressIndicator(
                strokeWidth: 2.8,
                color: scheme.primary,
                backgroundColor: scheme.outlineVariant.withValues(alpha: .35),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              label ?? context.l10n.loading,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
