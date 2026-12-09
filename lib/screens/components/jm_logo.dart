import 'package:material_ui/material_ui.dart';

/// Keep the in-app identity aligned with the packaged launcher icon.
class JmLogo extends StatelessWidget {
  const JmLogo({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}
