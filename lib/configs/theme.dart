import 'package:event/event.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'package:jmcomic3/screens/components/dialogs.dart';

import '../basic/log.dart';
import '../basic/methods.dart';
import '../basic/reader_system_ui.dart';
import 'string_property.dart';

/// Calm ink-teal brand seed that stays restful alongside manga artwork.
const _seedColor = Color(0xFF1F7A8C);

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.info,
    required this.infoContainer,
    required this.favorite,
    required this.authorAccent,
    required this.workAccent,
    required this.tagPalette,
  });

  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color info;
  final Color infoContainer;
  final Color favorite;
  final Color authorAccent;
  final Color workAccent;
  final List<Color> tagPalette;

  static const light = AppSemanticColors(
    success: Color(0xFF1F7A4C),
    successContainer: Color(0xFFE3F3EA),
    warning: Color(0xFF9A6316),
    warningContainer: Color(0xFFFAF0DC),
    info: Color(0xFF1D6B99),
    infoContainer: Color(0xFFE2F0F8),
    favorite: Color(0xFFC84B78),
    authorAccent: Color(0xFF5A529B),
    workAccent: Color(0xFF8C6324),
    tagPalette: [
      Color(0xFF166E80),
      Color(0xFF5A529B),
      Color(0xFF964673),
      Color(0xFF287358),
    ],
  );

  static const dark = AppSemanticColors(
    success: Color(0xFF72D19E),
    successContainer: Color(0xFF183325),
    warning: Color(0xFFE8BE72),
    warningContainer: Color(0xFF352A17),
    info: Color(0xFF70B9E6),
    infoContainer: Color(0xFF182E3E),
    favorite: Color(0xFFEE8EB0),
    authorAccent: Color(0xFFB7B0F0),
    workAccent: Color(0xFFE2BE7C),
    tagPalette: [
      Color(0xFF6CCAD9),
      Color(0xFFB7B0F0),
      Color(0xFFE39BC2),
      Color(0xFF7DD0AA),
    ],
  );

  static AppSemanticColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Color? info,
    Color? infoContainer,
    Color? favorite,
    Color? authorAccent,
    Color? workAccent,
    List<Color>? tagPalette,
  }) => AppSemanticColors(
    success: success ?? this.success,
    successContainer: successContainer ?? this.successContainer,
    warning: warning ?? this.warning,
    warningContainer: warningContainer ?? this.warningContainer,
    info: info ?? this.info,
    infoContainer: infoContainer ?? this.infoContainer,
    favorite: favorite ?? this.favorite,
    authorAccent: authorAccent ?? this.authorAccent,
    workAccent: workAccent ?? this.workAccent,
    tagPalette: tagPalette ?? this.tagPalette,
  );

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      info: Color.lerp(info, other.info, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      favorite: Color.lerp(favorite, other.favorite, t)!,
      authorAccent: Color.lerp(authorAccent, other.authorAccent, t)!,
      workAccent: Color.lerp(workAccent, other.workAccent, t)!,
      tagPalette: [
        for (var i = 0; i < tagPalette.length; i++)
          Color.lerp(tagPalette[i], other.tagPalette[i], t)!,
      ],
    );
  }
}

/// Shared dark-ink surfaces for the reader canvas regardless of app theme.
class ReaderChromeColors {
  static const Color canvas = Colors.black;
  static const Color bar = Color(0xCC111519);
  static const Color sheet = Color(0xF014191F);
  static const Color overlay = Color(0xD9111519);
  static const Color accent = Color(0xFF63C7D9);
}

final ColorScheme _lightColorScheme =
    ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.light,
    ).copyWith(
      primary: const Color(0xFF166E80),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD6EEF3),
      onPrimaryContainer: const Color(0xFF093640),
      secondary: const Color(0xFF4B626B),
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFDCE7EC),
      onSecondaryContainer: const Color(0xFF1B3139),
      tertiary: const Color(0xFF5A529B),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFE7E4F8),
      onTertiaryContainer: const Color(0xFF231D54),
      surface: const Color(0xFFF7F9FB),
      onSurface: const Color(0xFF161D22),
      onSurfaceVariant: const Color(0xFF55636C),
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFF0F4F7),
      surfaceContainer: const Color(0xFFE9EFF4),
      surfaceContainerHigh: const Color(0xFFE1E8EE),
      surfaceContainerHighest: const Color(0xFFD8E1E8),
      outline: const Color(0xFF8A99A4),
      outlineVariant: const Color(0xFFD5DFE6),
      error: const Color(0xFFC23B3B),
      onError: Colors.white,
      errorContainer: const Color(0xFFFBE5E5),
      onErrorContainer: const Color(0xFF661616),
      inverseSurface: const Color(0xFF1E262C),
      onInverseSurface: const Color(0xFFF0F4F7),
    );

final ColorScheme _darkColorScheme =
    ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF63C7D9),
      onPrimary: const Color(0xFF062E37),
      primaryContainer: const Color(0xFF16444F),
      onPrimaryContainer: const Color(0xFFCCEBF2),
      secondary: const Color(0xFF9DB4BE),
      onSecondary: const Color(0xFF14262D),
      secondaryContainer: const Color(0xFF23343C),
      onSecondaryContainer: const Color(0xFFD5E5EC),
      tertiary: const Color(0xFFB7B0F0),
      onTertiary: const Color(0xFF231D54),
      tertiaryContainer: const Color(0xFF332D58),
      onTertiaryContainer: const Color(0xFFE4E0FA),
      surface: const Color(0xFF111519),
      onSurface: const Color(0xFFE6EDF2),
      onSurfaceVariant: const Color(0xFF9AA8B2),
      surfaceContainerLowest: const Color(0xFF0C1013),
      surfaceContainerLow: const Color(0xFF171D23),
      surfaceContainer: const Color(0xFF1C232A),
      surfaceContainerHigh: const Color(0xFF232C35),
      surfaceContainerHighest: const Color(0xFF2B3540),
      outline: const Color(0xFF6E7D88),
      outlineVariant: const Color(0xFF2A343E),
      error: const Color(0xFFF08383),
      onError: const Color(0xFF4D1111),
      errorContainer: const Color(0xFF4B1E20),
      onErrorContainer: const Color(0xFFFCDADA),
      inverseSurface: const Color(0xFFE6EDF2),
      onInverseSurface: const Color(0xFF161D22),
    );

final ThemeData _lightTheme = _buildAppTheme(
  _lightColorScheme,
  Brightness.light,
  AppSemanticColors.light,
);
final ThemeData _darkTheme = _buildAppTheme(
  _darkColorScheme,
  Brightness.dark,
  AppSemanticColors.dark,
);

ThemeData get lightTheme => theme != "2" ? _lightTheme : _darkTheme;

ThemeData get darkTheme => theme != "1" ? _darkTheme : _lightTheme;

const _propertyName = "theme";
late String theme = "0";

/// 归一化本地持久化的主题配置。
///
/// 旧缓存和手工脚本可能保存 `auto/light/dark`、大小写混合文本或 JSON 字符串包装；
/// 初始化时统一收敛到现有协议的 `0/1/2`，避免设置页显示 `-` 或状态栏颜色误判。
String normalizeThemeCode(String raw) {
  final value = parseStringPropertyValue(raw, trim: true).toLowerCase();
  switch (value) {
    case "0":
    case "auto":
    case "system":
      return "0";
    case "1":
    case "light":
      return "1";
    case "2":
    case "dark":
      return "2";
    default:
      return "0";
  }
}

Map<String, String> _nameMap(BuildContext context) {
  return {
    "0": context.l10n.tr("自动 (如果设备支持)", en: "Auto (if supported)"),
    "1": context.l10n.tr("保持亮色", en: "Always light"),
    "2": context.l10n.tr("保持暗色", en: "Always dark"),
  };
}

ThemeData _buildAppTheme(
  ColorScheme scheme,
  Brightness brightness,
  AppSemanticColors semantic,
) {
  final isDark = brightness == Brightness.dark;
  final typography = Typography.material2021();
  final baseTextTheme = isDark ? typography.white : typography.black;
  final textTheme = _buildTextTheme(baseTextTheme, scheme);
  final cardSurface = isDark
      ? scheme.surfaceContainerLow
      : scheme.surfaceContainerLowest;
  final overlayStyle = isDark
      ? const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemStatusBarContrastEnforced: false,
        )
      : const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemStatusBarContrastEnforced: false,
        );

  return ThemeData(
    useMaterial3: true,
    extensions: [semantic],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    colorScheme: scheme,
    typography: typography,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      systemOverlayStyle: overlayStyle,
      toolbarHeight: 50,
      centerTitle: false,
      titleTextStyle: textTheme.titleMedium,
    ),
    bottomAppBarTheme: BottomAppBarThemeData(color: cardSurface, elevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardSurface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      elevation: 0,
      height: 62,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return (textTheme.labelMedium ?? const TextStyle(fontSize: 11))
            .copyWith(
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: cardSurface,
      indicatorColor: scheme.primaryContainer,
      selectedIconTheme: IconThemeData(
        color: scheme.onPrimaryContainer,
        size: 22,
      ),
      unselectedIconTheme: IconThemeData(
        color: scheme.onSurfaceVariant,
        size: 22,
      ),
      selectedLabelTextStyle:
          (textTheme.labelMedium ?? const TextStyle(fontSize: 11)).copyWith(
            fontWeight: FontWeight.w600,
            color: scheme.primary,
          ),
      unselectedLabelTextStyle:
          (textTheme.labelMedium ?? const TextStyle(fontSize: 11)).copyWith(
            fontWeight: FontWeight.w400,
            color: scheme.onSurfaceVariant,
          ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: scheme.primary,
      dividerColor: Colors.transparent,
      labelStyle: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      unselectedLabelStyle: textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w400,
      ),
    ),
    splashFactory: InkRipple.splashFactory,
    splashColor: scheme.primary.withValues(alpha: .10),
    highlightColor: scheme.primary.withValues(alpha: .05),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    cardTheme: CardThemeData(
      color: cardSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .7)),
      ),
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      barrierColor: Colors.black54,
      backgroundColor: cardSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      modalBarrierColor: Colors.black54,
      backgroundColor: cardSurface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outlineVariant,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      behavior: SnackBarBehavior.floating,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark
          ? scheme.surfaceContainerLow
          : scheme.surfaceContainerLowest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      labelStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      hintStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? null : scheme.primary,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? null : scheme.onPrimary,
        ),
        shape: WidgetStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? null
              : scheme.secondaryContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? null
              : scheme.onSecondaryContainer,
        ),
        shape: WidgetStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? null
              : BorderSide(color: scheme.outlineVariant),
        ),
        shape: WidgetStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.primaryContainer,
      secondarySelectedColor: scheme.primaryContainer,
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .75)),
      labelStyle: textTheme.bodySmall?.copyWith(color: scheme.onSurface),
      secondaryLabelStyle: textTheme.bodySmall?.copyWith(
        color: scheme.onPrimaryContainer,
        fontWeight: FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.onSurface.withValues(alpha: .18),
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: .14),
      trackHeight: 3,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: .8),
      thickness: 0.8,
    ),
  );
}

TextTheme _buildTextTheme(TextTheme base, ColorScheme scheme) {
  return base.copyWith(
    titleLarge: (base.titleLarge ?? const TextStyle()).copyWith(
      fontSize: 19,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: scheme.onSurface,
    ),
    titleMedium: (base.titleMedium ?? const TextStyle()).copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: scheme.onSurface,
    ),
    titleSmall: (base.titleSmall ?? const TextStyle()).copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.35,
      color: scheme.onSurface,
    ),
    bodyLarge: (base.bodyLarge ?? const TextStyle()).copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: scheme.onSurface,
    ),
    bodyMedium: (base.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: scheme.onSurface,
    ),
    bodySmall: (base.bodySmall ?? const TextStyle()).copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.35,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: (base.labelLarge ?? const TextStyle()).copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.2,
      color: scheme.onSurface,
    ),
    labelMedium: (base.labelMedium ?? const TextStyle()).copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      height: 1.2,
      color: scheme.onSurfaceVariant,
    ),
    labelSmall: (base.labelSmall ?? const TextStyle()).copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w400,
      height: 1.2,
      color: scheme.onSurfaceVariant,
    ),
  );
}

Future initTheme() async {
  try {
    // System UI is an optional platform capability. A desktop/web embedder
    // may not implement the channel; initialization must still continue with
    // the selected theme instead of redirecting the whole app to an error
    // screen.
    await setTrackedSystemUiMode(
      SystemUiMode.edgeToEdge,
      overlays: SystemUiOverlay.values,
    );
  } catch (error, stackTrace) {
    debugPrient(
      'system-ui initialization unavailable: '
      '${error.runtimeType}/${stackTrace.runtimeType}',
    );
  }
  theme = normalizeThemeCode(await methods.loadProperty(_propertyName));
  themeEvent.broadcast();
  _reloadBarColor();
}

String themeName(BuildContext context) {
  return _nameMap(context)[theme] ?? "-";
}

Future chooseTheme(BuildContext context) async {
  final nameMap = _nameMap(context);
  String? choose = await chooseMapDialog(
    context,
    title: context.l10n.tr("选择主题", en: "Choose theme"),
    values: nameMap.map((key, value) => MapEntry(value, key)),
  );
  if (choose != null) {
    await methods.saveProperty(_propertyName, choose);
    theme = choose;
    themeEvent.broadcast();
    _reloadBarColor();
  }
}

void reloadBarColor({bool op = false}) {
  _reloadBarColor(op: op);
}

void _reloadBarColor({bool op = false}) {
  final isDark =
      theme == "2" ||
      (theme == "0" &&
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark);
  final navigationColor = op
      ? Colors.transparent
      : isDark
      ? _darkColorScheme.surface
      : _lightColorScheme.surface;
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: navigationColor,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    ),
  );
}

final themeEvent = Event();

Widget themeSetting(BuildContext context) {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        onTap: () async {
          await chooseTheme(context);
          setState(() => {});
        },
        title: Text(context.l10n.tr("主题", en: "Theme")),
        subtitle: Text(themeName(context)),
      );
    },
  );
}
