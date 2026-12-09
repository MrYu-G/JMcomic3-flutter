import 'package:flutter/material.dart' as legacy;
import 'package:material_ui/material_ui.dart';

/// The current modal_bottom_sheet, filesystem_picker and flutter_markdown_plus
/// releases still resolve the SDK's Material theme/localizations. Keep the
/// official migration bridge at the app boundary until those packages migrate.
Widget legacyMaterialBoundary(BuildContext context, Widget? child) {
  final theme = Theme.of(context);
  final appBar = theme.appBarTheme;
  final textButton = theme.textButtonTheme.style;
  return MaterialUiCompatibilityBridge(
    child: Builder(
      builder: (context) => legacy.Theme(
        // The bridge maps colorScheme/textTheme; these package-consumed app
        // customizations also need to cross the temporary Material boundary.
        data: legacy.Theme.of(context).copyWith(
          appBarTheme: legacy.AppBarThemeData(
            backgroundColor: appBar.backgroundColor,
            foregroundColor: appBar.foregroundColor,
            surfaceTintColor: appBar.surfaceTintColor,
            shadowColor: appBar.shadowColor,
            iconTheme: appBar.iconTheme,
            elevation: appBar.elevation,
            scrolledUnderElevation: appBar.scrolledUnderElevation,
            systemOverlayStyle: appBar.systemOverlayStyle,
            toolbarHeight: appBar.toolbarHeight,
            centerTitle: appBar.centerTitle,
            titleTextStyle: appBar.titleTextStyle,
          ),
          // App themes use InkRipple; its factory belongs to each Material
          // library and cannot be passed directly across the bridge.
          splashFactory: legacy.InkRipple.splashFactory,
          splashColor: theme.splashColor,
          highlightColor: theme.highlightColor,
          textButtonTheme: legacy.TextButtonThemeData(
            style: legacy.ButtonStyle(
              shape: textButton?.shape,
              textStyle: textButton?.textStyle,
            ),
          ),
          cardTheme: legacy.CardThemeData(color: theme.cardTheme.color),
        ),
        child: child!,
      ),
    ),
  );
}
