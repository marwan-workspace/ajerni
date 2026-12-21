import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Font family per locale. Arabic script must always render in
/// IBM Plex Sans Arabic; Latin script uses DM Sans.
class AppFonts {
  AppFonts._();
  static const String latin = 'DM Sans';
  static const String arabic = 'IBM Plex Sans Arabic';

  static String forLocale(Locale locale) =>
      locale.languageCode == 'ar' ? arabic : latin;
}

/// Type scale from design/DESIGN_TOKENS.md, generated for a given locale's
/// font family so every screen picks up the right typeface automatically.
class AppTextStyles {
  final String family;
  final Color _mainColor;
  final Color _bodyColor;
  final Color _mutedColor;
  final Color _eyebrowColor;

  const AppTextStyles(
    this.family, {
    Color mainColor = AppColors.textMain,
    Color bodyColor = AppColors.textBody,
    Color mutedColor = AppColors.textMuted,
    Color eyebrowColor = AppColors.rustText,
  }) : _mainColor = mainColor,
       _bodyColor = bodyColor,
       _mutedColor = mutedColor,
       _eyebrowColor = eyebrowColor;

  TextStyle _s(double size, FontWeight weight, {Color? color, double? height, double? letterSpacing}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        color: color ?? _mainColor,
        height: height,
        letterSpacing: letterSpacing,
      );

  TextStyle get hero => _s(29, FontWeight.w600, color: _mainColor, height: 1.15);
  TextStyle get heroSubtitle => _s(15, FontWeight.w400, color: _mutedColor, height: 1.35);
  TextStyle get priceLarge => _s(32, FontWeight.w700);
  TextStyle get priceMedium => _s(24, FontWeight.w700);
  TextStyle get sectionHeading => _s(18, FontWeight.w700);
  TextStyle get cardTitle => _s(16, FontWeight.w700);
  TextStyle get cardTitleMedium => _s(17, FontWeight.w600);
  TextStyle get body => _s(15, FontWeight.w400, color: _bodyColor);
  TextStyle get bodyMuted => _s(15, FontWeight.w400, color: _mutedColor);
  TextStyle get small => _s(14, FontWeight.w400, color: _mutedColor);
  TextStyle get chip => _s(13, FontWeight.w600);
  TextStyle get navLabel => _s(12, FontWeight.w600);
  TextStyle get eyebrow => _s(12, FontWeight.w700, color: _eyebrowColor, letterSpacing: 0.6);
  TextStyle get buttonLabel => _s(16, FontWeight.w700, color: Colors.white);
  TextStyle get buttonLabelDark => _s(16, FontWeight.w700, color: _mainColor);
}
