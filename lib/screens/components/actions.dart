import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/screens/components/comic_sort.dart';
import 'package:jmcomic3/basic/entities.dart';

Widget buildOrderSwitch(
  BuildContext context,
  SortBy value,
  ValueChanged<SortBy> valueChanged,
) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: () async {
      final target = await chooseSortBy(context);
      if (target != null) {
        valueChanged(target);
      }
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.sort, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            sortByName(context, value),
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    ),
  );
}
