import 'json_response.dart';

/// Device mode IDs are used only for the current window. Preferences use the
/// physical mode instead, because Android can renumber IDs after a restart.
class AndroidDisplayMode {
  const AndroidDisplayMode({
    required this.id,
    required this.width,
    required this.height,
    required this.refreshRate,
  });

  final int id;
  final int width;
  final int height;
  final double refreshRate;

  String get preference => '${width}x$height@$refreshRate';

  String get label {
    final rate = refreshRate
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '$rate Hz · $width × $height';
  }

  static List<AndroidDisplayMode> decode(Object? raw) {
    final modes = <String, AndroidDisplayMode>{};
    for (final value in jsonList<Map>(raw, 'androidGetModes')) {
      final mode = AndroidDisplayMode(
        id: jsonValue<int>(value['id'], 'display mode.id'),
        width: jsonValue<int>(value['width'], 'display mode.width'),
        height: jsonValue<int>(value['height'], 'display mode.height'),
        refreshRate: jsonValue<num>(
          value['refreshRate'],
          'display mode.refreshRate',
        ).toDouble(),
      );
      if (mode.id <= 0 ||
          mode.width <= 0 ||
          mode.height <= 0 ||
          !mode.refreshRate.isFinite ||
          mode.refreshRate <= 0) {
        throw const FormatException('Invalid Android display mode');
      }
      modes.putIfAbsent(mode.preference, () => mode);
    }
    return List.unmodifiable(modes.values);
  }
}
