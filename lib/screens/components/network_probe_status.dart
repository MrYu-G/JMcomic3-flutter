import 'package:flutter/material.dart';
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
        title = '$ping ms';
        final dark = colors.brightness == Brightness.dark;
        color = ping <= 200
            ? (dark ? const Color(0xFF95D5AD) : const Color(0xFF227248))
            : ping <= 500
            ? (dark ? const Color(0xFFF1CC88) : const Color(0xFF815615))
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
