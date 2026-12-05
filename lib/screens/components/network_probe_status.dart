import 'package:flutter/material.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

/// Displays one host probe owned by its option row, without starting new probes
/// when a chooser rebuilds or its locale changes.
class NetworkProbeStatus extends StatelessWidget {
  const NetworkProbeStatus({required this.probe, super.key});

  final Future<int> probe;

  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
    future: probe,
    builder: (context, snapshot) {
      final String title;
      final Color color;
      if (snapshot.connectionState != ConnectionState.done) {
        title = context.l10n.tr('测速中', en: 'Testing');
        color = Colors.blue;
      } else if (snapshot.hasError) {
        title = context.l10n.tr('失败', en: 'Failed');
        color = Colors.red;
      } else {
        final ping = snapshot.requireData;
        title = '${ping}ms';
        color = ping <= 200
            ? Colors.green
            : ping <= 500
            ? Colors.yellow
            : Colors.orange;
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('\u2022', style: TextStyle(color: color)),
          Text(' $title'),
        ],
      );
    },
  );
}
