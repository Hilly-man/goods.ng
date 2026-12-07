import 'package:flutter/material.dart';

/// Goods.ng brand palette, mirrored from the web app's design tokens.
class Brand {
  Brand._();

  static const Color brand50 = Color(0xFFF2F7F3);
  static const Color brand100 = Color(0xFFE2ECE4);
  static const Color brand200 = Color(0xFFC5D8C9);
  static const Color brand300 = Color(0xFFA0BDA6);
  static const Color brand400 = Color(0xFF789B80);
  static const Color brand500 = Color(0xFF537A5D);
  static const Color brand600 = Color(0xFF3A5C44);
  static const Color brand700 = Color(0xFF263A2D);
  static const Color brand800 = Color(0xFF18251D);
  static const Color brand900 = Color(0xFF101A14);

  static const Color accent400 = Color(0xFFD3FFA3);
  static const Color accent500 = Color(0xFFB7FF73);
  static const Color accent600 = Color(0xFF3F6B1A);

  static const Color premium = Color(0xFFC79A1E);
  static const Color premiumDark = Color(0xFFA87F12);

  static const Color ink = Color(0xFF0F1611);
  static const Color muted = Color(0xFF55635A);
  static const Color line = Color(0xFFE2E8E3);
  static const Color canvas = Color(0xFFF4F7F4);
  static const Color danger = Color(0xFFDC2626);
  static const Color success = Color(0xFF137A3D);
  static const Color sky50 = Color(0xFFF0F9FF);
  static const Color sky700 = Color(0xFF0369A1);
  static const Color amber50 = Color(0xFFFFFBEB);
  static const Color amber800 = Color(0xFF92400E);
  static const Color amber900 = Color(0xFF78350F);
  static const Color amber200 = Color(0xFFFDE68A);
  static const Color categoryTint = Color(0xFFEEF0FF);
}

class SoftTint {
  const SoftTint(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

const List<SoftTint> _tints = [
  SoftTint(Color(0xFFECFDF5), Color(0xFF047857)), // emerald
  SoftTint(Color(0xFFF0F9FF), Color(0xFF0369A1)), // sky
  SoftTint(Color(0xFFF5F3FF), Color(0xFF6D28D9)), // violet
  SoftTint(Color(0xFFFFF1F2), Color(0xFFBE123C)), // rose
  SoftTint(Color(0xFFFFFBEB), Color(0xFFB45309)), // amber
  SoftTint(Color(0xFFF0FDFA), Color(0xFF0F766E)), // teal
  SoftTint(Color(0xFFEEF2FF), Color(0xFF4338CA)), // indigo
  SoftTint(Color(0xFFFFF7ED), Color(0xFFC2410C)), // orange
  SoftTint(Color(0xFFF7FEE7), Color(0xFF4D7C0F)), // lime
  SoftTint(Color(0xFFECFEFF), Color(0xFF0E7490)), // cyan
  SoftTint(Color(0xFFFDF2F8), Color(0xFFBE185D)), // pink
  SoftTint(Color(0xFFFDF4FF), Color(0xFFA21CAF)), // fuchsia
];

/// Deterministic pastel tint per category slug / store slug, matching the web tiles.
SoftTint tintFor(String key) {
  var hash = 0;
  for (var i = 0; i < key.length; i++) {
    hash = (hash * 31 + key.codeUnitAt(i)) & 0xFFFFFFFF;
  }
  return _tints[hash % _tints.length];
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.brand700,
    primary: Brand.brand700,
    secondary: Brand.brand600,
    surface: Colors.white,
    error: Brand.danger,
    brightness: Brightness.light,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Brand.canvas,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Brand.brand800,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: Colors.white),
    ),
    textTheme: base.textTheme
        .apply(bodyColor: Brand.ink, displayColor: Brand.ink)
        .copyWith(
          headlineSmall: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: Brand.ink,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: Brand.ink,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Brand.ink,
          ),
          bodyMedium: const TextStyle(fontSize: 15, color: Brand.ink),
        ),
    dividerTheme: const DividerThemeData(
      color: Brand.line,
      thickness: 1,
      space: 1,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Brand.line.withValues(alpha: 0.6)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: Color(0xB355635A), fontSize: 15),
      labelStyle: const TextStyle(color: Brand.muted, fontSize: 14),
      floatingLabelStyle: const TextStyle(
        color: Brand.brand600,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: _fieldBorder(Brand.line),
      enabledBorder: _fieldBorder(Brand.line),
      focusedBorder: _fieldBorder(Brand.brand600, width: 1.5),
      errorBorder: _fieldBorder(Brand.danger),
      focusedErrorBorder: _fieldBorder(Brand.danger, width: 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.brand700,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Brand.brand200,
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Brand.ink,
        side: const BorderSide(color: Brand.line),
        backgroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Brand.brand700,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: Brand.brand50,
      disabledColor: Brand.canvas,
      side: const BorderSide(color: Brand.line),
      labelStyle: const TextStyle(
        color: Brand.ink,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: const TextStyle(
        color: Brand.brand800,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      shape: const StadiumBorder(),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? Brand.brand700
              : Brand.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 22,
          color: states.contains(WidgetState.selected)
              ? Brand.brand700
              : Brand.muted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Brand.ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: Brand.ink,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: Brand.brand700,
      textColor: Brand.ink,
    ),
  );
}

OutlineInputBorder _fieldBorder(Color color, {double width = 1}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: color, width: width),
    );

/// White card with the web's soft ring + shadow.
BoxDecoration webCard({
  Color color = Colors.white,
  double radius = 14,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: Brand.line.withValues(alpha: 0.6)),
  boxShadow: const [
    BoxShadow(color: Color(0x0F09140D), blurRadius: 3, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0A09140D), blurRadius: 2, offset: Offset(0, 1)),
  ],
);
