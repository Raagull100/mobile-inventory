import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData get dark => _build(
    brightness: Brightness.dark,
    canvas: const Color(0xFF121214),
    surface: const Color(0xFF1B1B1F),
    input: const Color(0xFF25252B),
    border: const Color(0xFF2A2A32),
    text: const Color(0xFFF5F5F7),
    muted: const Color(0xFF9A9AA6),
  );

  static ThemeData get light => _build(
    brightness: Brightness.light,
    canvas: const Color(0xFFF4F5F7),
    surface: const Color(0xFFFFFFFF),
    input: const Color(0xFFEEF0F4),
    border: const Color(0xFFDFE2E8),
    text: const Color(0xFF141416),
    muted: const Color(0xFF5C5F6A),
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color canvas,
    required Color surface,
    required Color input,
    required Color border,
    required Color text,
    required Color muted,
  }) {
    const yellow = Color(0xFFFFE055);
    final primary = brightness == Brightness.dark
        ? yellow
        : const Color(0xFF806600);
    final focusBorder = brightness == Brightness.dark
        ? yellow
        : const Color(0xFF806600);
    final onPrimary = brightness == Brightness.dark
        ? const Color(0xFF141416)
        : Colors.white;
    final scheme = ColorScheme.fromSeed(
      seedColor: yellow,
      brightness: brightness,
      surface: surface,
      primary: primary,
      onPrimary: onPrimary,
      onSurface: text,
      error: brightness == Brightness.dark
          ? const Color(0xFFFF6B6B)
          : const Color(0xFFC92A2A),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      cardColor: surface,
      dividerColor: border,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: input,
        hintStyle: TextStyle(color: muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: focusBorder, width: 1.5),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: text,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
      ),
      textTheme: ThemeData(
        brightness: brightness,
      ).textTheme.apply(bodyColor: text, displayColor: text),
    );
  }
}
