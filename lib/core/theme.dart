import 'package:flutter/material.dart';

/// LIRA colours (sampled from the reference palette).
class LiraColors {
  static const green = Color(0xFF415B57); // main brand colour, hero cards
  static const greenDark = Color(0xFF2F4441); // text on light backgrounds
  static const sage = Color(0xFFA2C1BB); // soft accents, avatars, chips
  static const sageLight = Color(0xFFD6E6E2);
  static const peach = Color(0xFFFFC3A1); // main action buttons
  static const peachDark = Color(0xFFE8996D);
  static const onPeach = Color(0xFF3B2A20); // text on peach
  static const mint = Color(0xFFEBF9F7); // page background
  static const white = Colors.white;
  static const muted = Color(0xFF6E827E); // secondary text
  static const border = Color(0xFFDCEBE7);
  static const danger = Color(0xFFC4554D);

  /// Platform feet: left = green family, right = peach family.
  static const left = Color(0xFF4E8A80);
  static const right = Color(0xFFF0956A);

  /// Lighter versions to draw on the dark green hero cards.
  static const leftOnDark = Color(0xFFA2D4CB);
  static const rightOnDark = Color(0xFFFFC3A1);
}

ThemeData buildLiraTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: LiraColors.green,
    onPrimary: Colors.white,
    secondary: LiraColors.peach,
    onSecondary: LiraColors.onPeach,
    tertiary: LiraColors.sage,
    onTertiary: LiraColors.greenDark,
    error: LiraColors.danger,
    onError: Colors.white,
    surface: Colors.white,
    onSurface: LiraColors.greenDark,
    onSurfaceVariant: LiraColors.muted,
    outline: LiraColors.sage,
    outlineVariant: LiraColors.border,
  );

  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: LiraColors.mint,
    appBarTheme: const AppBarTheme(
      backgroundColor: LiraColors.mint,
      foregroundColor: LiraColors.greenDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: LiraColors.greenDark),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    // Main actions = peach with dark text (like the "+" button in the reference).
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: LiraColors.peach,
        foregroundColor: LiraColors.onPeach,
        disabledBackgroundColor: LiraColors.peach.withAlpha(110),
        minimumSize: const Size(64, 52),
        shape: rounded,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: LiraColors.green,
        side: const BorderSide(color: LiraColors.sage),
        minimumSize: const Size(64, 48),
        shape: rounded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: LiraColors.green),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: LiraColors.peach,
      foregroundColor: LiraColors.onPeach,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LiraColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LiraColors.green, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LiraColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LiraColors.danger, width: 1.6),
      ),
      prefixIconColor: LiraColors.muted,
      labelStyle: const TextStyle(color: LiraColors.muted),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? LiraColors.green : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : LiraColors.greenDark,
        ),
        side: const WidgetStatePropertyAll(BorderSide(color: LiraColors.border)),
        shape: WidgetStatePropertyAll(rounded),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 14)),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: LiraColors.green,
      inactiveTrackColor: LiraColors.sageLight,
      thumbColor: LiraColors.green,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: LiraColors.sageLight,
      side: const BorderSide(color: LiraColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: LiraColors.greenDark,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: const DividerThemeData(color: LiraColors.border, space: 1),
  );
}
