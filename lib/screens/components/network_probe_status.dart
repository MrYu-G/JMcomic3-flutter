import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/configs/theme.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

class NetworkProbeStatus extends StatelessWidget {
  const NetworkProbeStatus({required this.probe, super.key});

  final Future<int>? probe;

  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
    future: probe,
    builder: (context, snapshot) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final String title;
      Color color = colors.onSurfaceVariant;
      if (probe == null) {
        title = '—';
      } else if (snapshot.connectionState != ConnectionState.done) {
        title = context.l10n.tr('测速中…', en: 'Testing…');
      } else if (snapshot.hasError || snapshot.requireData <= 0) {
        title = context.l10n.tr('失败', en: 'Failed');
        color = colors.error;
      } else {
        final ping = snapshot.requireData;
        final semantic = AppSemanticColors.of(context);
        title = '$ping ms';
        color = ping <= 200
            ? semantic.success
            : ping <= 500
            ? semantic.warning
            : colors.error;
      }
      return Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
          fontWeight: FontWeight.w500,
        ),
      );
    },
  );
}
