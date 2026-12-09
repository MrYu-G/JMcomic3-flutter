import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/configs/theme.dart';

class ReaderSettingTile extends StatelessWidget {
  const ReaderSettingTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onPressed,
    this.description,
    this.toggled,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onPressed;
  final String? description;
  final bool? toggled;

  @override
  Widget build(BuildContext context) {
    final active = toggled == true;
    final foreground = active ? ReaderChromeColors.accent : Colors.white;
    final borderRadius = BorderRadius.circular(12);
    return Semantics(
      container: true,
      button: toggled == null,
      enabled: onPressed != null,
      toggled: toggled,
      child: Tooltip(
        message: description == null
            ? '$label: $value'
            : '$label: $value\n$description',
        child: Material(
          color: active
              ? foreground.withValues(alpha: .16)
              : Colors.white.withValues(alpha: .06),
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius,
            side: BorderSide(
              color: active
                  ? foreground.withValues(alpha: .65)
                  : Colors.white12,
            ),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: borderRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 24, color: foreground),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      height: 1.2,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
