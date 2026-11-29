import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colors that are the same in light and dark mode.
class AppColors {
  AppColors._();

  /// Soft lime of the design: chips, selected mode, call-to-action.
  static const lime = Color(0xFFD5F07B);
  static const limeDark = Color(0xFFC3E762); // end of the CTA gradient
  static const ink = Color(0xFF1B1B18); // text/icons on lime

  /// Herb green: selected meal, highlighted words, success.
  static const green = Color(0xFF3F8A2A);
  static const greenDeep = Color(0xFF2E6B1D);
  static const coral = Color(0xFFFF7A59);
  static const amber = Color(0xFFFFC94D); // "check you have it" (basics)
  static const white = Color(0xFFFFFFFF);
}

/// Theme-dependent colors. Read them with `context.palette`.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.glassTop,
    required this.glassBottom,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.muted,
    required this.subtle,
    required this.limeText,
    required this.limeTint,
    required this.limeDeep,
    required this.coralText,
    required this.coralTint,
    required this.contrast,
    required this.onContrast,
    required this.backGlow,
    required this.limeGlow,
    required this.stack1,
    required this.stack2,
  });

  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color glassTop;
  final Color glassBottom;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color muted;
  final Color subtle;

  /// Lime used as text/icons (darker green in light mode for contrast).
  final Color limeText;
  final Color limeTint;

  /// Pill background for "صوت" and "شارك على واتساب".
  final Color limeDeep;
  final Color coralText;
  final Color coralTint;

  /// Selected mood pill / play button (white in dark, black in light).
  final Color contrast;
  final Color onContrast;
  final Color backGlow;
  final Color limeGlow;

  /// Cards peeking behind the swipe deck.
  final Color stack1;
  final Color stack2;

  static const dark = Palette(
    isDark: true,
    bg: Color(0xFF0E0E10),
    surface: Color(0xFF18181C),
    surface2: Color(0xFF222227),
    glassTop: Color(0xFF202120),
    glassBottom: Color(0xFF141416),
    border: Color(0xFF2A2A30),
    borderStrong: Color(0xFF34343B),
    text: Color(0xFFF5F5F2),
    muted: Color(0xFF9A9AA0),
    subtle: Color(0xFFA3A3A9),
    limeText: Color(0xFFD5F07B),
    limeTint: Color(0x1FD5F07B),
    limeDeep: Color(0xFF1F2A12),
    coralText: Color(0xFFFF9C80),
    coralTint: Color(0x24FF7A59),
    contrast: Color(0xFFF5F5F2),
    onContrast: Color(0xFF0C0C0E),
    backGlow: Color(0x33A6D93A),
    limeGlow: Color(0x80D5F07B),
    stack1: Color(0xFF2B2B30),
    stack2: Color(0xFF212125),
  );

  /// Warm kitchen look (cream, wood, herb green) — the main design.
  static const light = Palette(
    isDark: false,
    bg: Color(0xFFF8F2E9),
    surface: Color(0xFFFFFCF7),
    surface2: Color(0xFFF3EBDF),
    glassTop: Color(0xF2FFFDF9),
    glassBottom: Color(0xE6FAF4EA),
    border: Color(0xFFEADFCF),
    borderStrong: Color(0xFFDCCEBA),
    text: Color(0xFF1F1B16),
    muted: Color(0xFF6F665B),
    subtle: Color(0xFF4F483F),
    limeText: Color(0xFF2E7A1F),
    limeTint: Color(0x40CDEB72),
    limeDeep: Color(0xFFE8F5C8),
    coralText: Color(0xFFC2410C),
    coralTint: Color(0x1AFF7A59),
    contrast: Color(0xFF3F8A2A),
    onContrast: Color(0xFFFFFFFF),
    backGlow: Color(0x3388B860),
    limeGlow: Color(0x66B9DD57),
    stack1: Color(0xFFE6DACA),
    stack2: Color(0xFFEFE6D9),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    return t < 0.5 ? this : other;
  }
}

extension PaletteContext on BuildContext {
  Palette get palette => Theme.of(this).extension<Palette>() ?? Palette.dark;
}

ThemeData buildAppTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;

  // Only the font family name comes from google_fonts: passing a whole
  // TextTheme breaks when google_fonts targets a different Material version.
  final fontFamily = GoogleFonts.readexPro().fontFamily;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: fontFamily,
    scaffoldBackgroundColor: p.bg,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: AppColors.lime,
      onPrimary: AppColors.ink,
      secondary: AppColors.coral,
      onSecondary: AppColors.ink,
      error: const Color(0xFFE5484D),
      onError: AppColors.white,
      surface: p.surface,
      onSurface: p.text,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.contrast,
      contentTextStyle: TextStyle(color: p.onContrast, fontFamily: fontFamily),
    ),
    extensions: [p],
  );
}

/// Light (warm kitchen) by default, toggled from the home header.
/// TODO: persist the choice with shared_preferences.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void toggle(Brightness current) {
    state = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
