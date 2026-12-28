import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Font family per locale. Arabic script must always render in
/// IBM Plex Sans Arabic; Latin script uses DM Sans.
class AppFonts {
  AppFonts._();
  static const String latin = 'DM Sans';
  static const String arabic = 'IBM Plex Sans Arabic';

  static List<String> fallbackFor(String family) =>
      family == arabic ? const [latin] : const [arabic];

  static String forLocale(Locale locale) =>
      locale.languageCode == 'ar' ? arabic : latin;
}

/// Type scale from design/DESIGN_TOKENS.md, generated for a given locale's
/// font family so every screen picks up the right typeface automatically.
class AppTextStyles {
  final String family;
  const AppTextStyles(this.family);

  TextStyle _s(double size, FontWeight weight, {Color? color, double? height, double? letterSpacing}) =>
      TextStyle(
        fontFamily: family,
        fontFamilyFallback: AppFonts.fallbackFor(family),
        fontSize: size,
        fontWeight: weight,
        color: color ?? AppColors.textMain,
        height: height,
        letterSpacing: letterSpacing,
      );

  TextStyle get hero => _s(29, FontWeight.w600, color: AppColors.textMain, height: 1.15);
  TextStyle get heroSubtitle => _s(15, FontWeight.w400, color: AppColors.textMuted, height: 1.35);
  TextStyle get priceLarge => _s(32, FontWeight.w700);
  TextStyle get priceMedium => _s(24, FontWeight.w700);
  TextStyle get sectionHeading => _s(18, FontWeight.w700);
  TextStyle get cardTitle => _s(16, FontWeight.w700);
  TextStyle get cardTitleMedium => _s(17, FontWeight.w600);
  TextStyle get body => _s(15, FontWeight.w400, color: AppColors.textBody);
  TextStyle get bodyMuted => _s(15, FontWeight.w400, color: AppColors.textMuted);
  TextStyle get small => _s(14, FontWeight.w400, color: AppColors.textMuted);
  TextStyle get chip => _s(13, FontWeight.w600);
  TextStyle get navLabel => _s(12, FontWeight.w600);
  TextStyle get eyebrow => _s(12, FontWeight.w700, color: AppColors.rustText, letterSpacing: 0.6);
  TextStyle get buttonLabel => _s(16, FontWeight.w700, color: Colors.white);
  TextStyle get buttonLabelDark => _s(16, FontWeight.w700, color: AppColors.secondaryButtonText);
}
