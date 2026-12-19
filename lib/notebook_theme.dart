import 'package:flutter/material.dart';

/// 让阅读面和背景有轻微明度差，夜间保留相同的层次。
ThemeData notebookTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color tone(int day, int night) => Color(dark ? night : day);
  final paper = tone(0xFFFFFFFF, 0xFF1B2928);
  final colorScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF176550),
    brightness: brightness,
  ).copyWith(
    primary: tone(0xFF126452, 0xFF91DAC4),
    onPrimary: tone(0xFFFFFFFF, 0xFF00382D),
    primaryContainer: tone(0xFFDAEFE6, 0xFF1F493F),
    onPrimaryContainer: tone(0xFF10513F, 0xFFB3F2DC),
    secondary: tone(0xFF416A6A, 0xFFADCDCA),
    secondaryContainer: tone(0xFFE6EFEA, 0xFF304543),
    onSecondaryContainer: tone(0xFF275248, 0xFFC2E3DD),
    tertiary: tone(0xFFA35122, 0xFFF8BF8F),
    tertiaryContainer: tone(0xFFFFEBD7, 0xFF493426),
    onTertiaryContainer: tone(0xFF763B17, 0xFFFFDCC2),
    surface: tone(0xFFF6F7F3, 0xFF101B1B),
    onSurface: tone(0xFF1B302E, 0xFFE6F0EA),
    onSurfaceVariant: tone(0xFF566863, 0xFFAABEB8),
    surfaceContainerLowest: paper,
    surfaceContainerLow: paper,
    surfaceContainer: tone(0xFFF0F3EE, 0xFF21312F),
    surfaceContainerHigh: tone(0xFFEBF0EA, 0xFF263936),
    surfaceContainerHighest: tone(0xFFE5ECE6, 0xFF2C403E),
    outline: tone(0xFF6E817A, 0xFF879D94),
    outlineVariant: tone(0xFFDFE6E0, 0xFF324542),
  );
  const rounding = BorderRadius.all(Radius.circular(14));
  final border = OutlineInputBorder(
    borderRadius: rounding,
    borderSide: BorderSide(color: colorScheme.outlineVariant),
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(20),
    side: BorderSide(color: colorScheme.outlineVariant, width: .7),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colorScheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      actionsIconTheme: IconThemeData(color: colorScheme.onSurface, size: 23),
      titleTextStyle: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardTheme(
      color: colorScheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: shape,
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paper,
      prefixIconColor: colorScheme.onSurfaceVariant,
      hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colorScheme.surfaceContainerHighest,
      selectedColor: colorScheme.primaryContainer,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      labelStyle: TextStyle(
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: TextStyle(
        color: colorScheme.onPrimaryContainer,
        fontWeight: FontWeight.w600,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: const RoundedRectangleBorder(
          borderRadius: rounding,
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: const RoundedRectangleBorder(
          borderRadius: rounding,
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.outlineVariant,
      thickness: .7,
      space: 1,
    ),
  );
}

/// 让工具栏、搜索框和词条在宽屏上沿同一条边对齐。
double notebookInset(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width > 968) return (width - 920) / 2;
  return width >= 600 ? 24 : 16;
}
