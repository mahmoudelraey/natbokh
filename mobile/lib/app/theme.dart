import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Colors that are the same in light and dark mode.
class AppColors {
  AppColors._();

  /// Soft lime of the design: chips, selected mode, call-to-action.
  static const lime = Color(0xFFD8F36B);
  static const limeDark = Color(0xFFC8F36A); // end of the CTA gradient
  static const ink = Color(0xFF111522); // text/icons on lime

  /// Herb green: selected meal, highlighted words, success.
  static const green = Color(0xFF39AD7B);
  static const greenDeep = Color(0xFF299B68);
  static const coral = Color(0xFFFF7A59);
  static const amber = Color(0xFFF3B23F); // "check you have it" (basics)

  /// Round action buttons on dish cards: ✕ not today · add to menu · ✓ cook it.
  static const skip = Color(0xFFEF5350);
  static const menu = Color(0xFFF3B23F);
  static const cook = Color(0xFF39AD7B);

  /// Text on top of food photos (always over a dark fade).
  static const onPhotoMuted = Color(0xFFD5D8E0);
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
    required this.bg2,
    required this.elevated,
    required this.faint,
    required this.accent,
    required this.accent2,
    required this.danger,
    required this.warning,
    required this.shadow,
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

  /// Secondary page background (bottom bar, grouped areas).
  final Color bg2;

  /// Raised surface (menus, chips on cards).
  final Color elevated;

  /// Least important text (placeholders, metadata).
  final Color faint;

  /// Lime: selected states.
  final Color accent;

  /// Green: main buttons, success.
  final Color accent2;
  final Color danger;
  final Color warning;

  /// Card shadows (soft in light, none in dark).
  final List<BoxShadow> shadow;

  /// Night navy: the food photos stand out.
  static const dark = Palette(
    isDark: true,
    bg: Color(0xFF111522),
    bg2: Color(0xFF171D2B),
    surface: Color(0xFF1B2232),
    surface2: Color(0xFF232C3D),
    elevated: Color(0xFF293346),
    glassTop: Color(0xFF1E2636),
    glassBottom: Color(0xFF181E2C),
    border: Color(0xFF30394B),
    borderStrong: Color(0xFF414B5F),
    text: Color(0xFFF4F5F8),
    muted: Color(0xFFA7ADBC),
    subtle: Color(0xFFC3C8D3),
    faint: Color(0xFF788397),
    accent: Color(0xFFD8F36B),
    accent2: Color(0xFF39AD7B),
    danger: Color(0xFFEF5350),
    warning: Color(0xFFF3B23F),
    limeText: Color(0xFFD8F36B),
    limeTint: Color(0x1FD8F36B),
    limeDeep: Color(0xFF1F2C24),
    coralText: Color(0xFFFF8A80),
    coralTint: Color(0x24EF5350),
    contrast: Color(0xFFF4F5F8),
    onContrast: Color(0xFF111522),
    backGlow: Color(0x3339AD7B),
    limeGlow: Color(0x66D8F36B),
    stack1: Color(0xFF293346),
    stack2: Color(0xFF1F2738),
    shadow: [],
  );

  /// Fresh light: soft sage-white, green accents (its own look, not inverted).
  static const light = Palette(
    isDark: false,
    bg: Color(0xFFF6F7F4),
    bg2: Color(0xFFEEF1EB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF0F2ED),
    elevated: Color(0xFFFFFFFF),
    glassTop: Color(0xFFFFFFFF),
    glassBottom: Color(0xFFFAFBF8),
    border: Color(0xFFE1E5DC),
    borderStrong: Color(0xFFC8D0C3),
    text: Color(0xFF172033),
    muted: Color(0xFF667085),
    subtle: Color(0xFF3F4A5E),
    faint: Color(0xFF98A195),
    accent: Color(0xFFC8F36A),
    accent2: Color(0xFF299B68),
    danger: Color(0xFFDF514B),
    warning: Color(0xFFD99524),
    limeText: Color(0xFF299B68),
    limeTint: Color(0x40C8F36A),
    limeDeep: Color(0xFFE6F6D2),
    coralText: Color(0xFFC0392B),
    coralTint: Color(0x1ADF514B),
    contrast: Color(0xFF172033),
    onContrast: Color(0xFFFFFFFF),
    backGlow: Color(0x33299B68),
    limeGlow: Color(0x66B5E04F),
    stack1: Color(0xFFE1E5DC),
    stack2: Color(0xFFEEF1EB),
    shadow: [BoxShadow(color: Color(0x0F172033), blurRadius: 24, offset: Offset(0, 8))],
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
  final fontFamily = GoogleFonts.ibmPlexSansArabic().fontFamily;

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
      error: p.danger,
      onError: AppColors.white,
      surface: p.surface,
      onSurface: p.text,
    ),
    // Main buttons: solid lime, dark text, rounded corners.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: p.surface2,
        disabledForegroundColor: p.faint,
        minimumSize: const Size(0, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: fontFamily),
      ),
    ),
    // Secondary buttons: neutral surface with a soft border.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        backgroundColor: p.surface,
        minimumSize: const Size(0, 50),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamily: fontFamily),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.limeText,
        textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, fontFamily: fontFamily),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface2,
      hintStyle: TextStyle(color: p.faint, fontSize: 15),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.accent2, width: 1.5)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: p.borderStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent2, linearTrackColor: p.surface2),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.white : p.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent2 : p.surface2),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.text,
      elevation: 0,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.text, fontFamily: fontFamily),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.contrast,
      contentTextStyle: TextStyle(color: p.onContrast, fontFamily: fontFamily),
      actionTextColor: p.isDark ? p.accent2 : p.accent,
      showCloseIcon: true,
      closeIconColor: p.onContrast.withValues(alpha: 0.7),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    extensions: [p],
  );
}

/// Follows the phone's light/dark setting until the user picks one with the
/// theme button; that choice is remembered.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    Future.microtask(_load);
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = switch (prefs.getString(_key)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  void toggle(Brightness current) {
    state = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setString(_key, state == ThemeMode.light ? 'light' : 'dark'));
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
