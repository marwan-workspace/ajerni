import 'package:flutter/material.dart';

/// Single source of truth for Ajerni brand colors (design/DESIGN_TOKENS.md).
/// Near-duplicate tokens from the PNGs (e.g. two rust shades, two text greens)
/// are unified into one value each here.
class AppColors {
  AppColors._();

  static const Color green = Color(0xFF23402F);
  static const Color greenSoft = Color(0xFF34543F);
  static const Color greenDeep = Color(0xFF2B4A36);
  static const Color sand = Color(0xFFFFFFFF);
  static const Color card = Color(0xFFFFFFFF);
  // Repointed off the brief's warm tan/rust/olive family to a single green
  // accent plus neutral greys, per owner direction: white primary, no
  // "brownish orange" secondary colors. Token names kept so call sites
  // (badges, accents, borders) didn't need touching one by one.
  static const Color tan = Color(0xFFF2F0EA);
  static const Color rust = Color(0xFF23402F);
  static const Color rustText = Color(0xFF5E5A4E);
  static const Color diamond = Color(0xFF7A8A58);
  static const Color border = Color(0xFFE3E3E0);

  /// Outline of fields and checkboxes: 3:1 on white, so people can see where
  /// to type. [border] is only for quiet card edges.
  static const Color inputBorder = Color(0xFF8F8A7A);
  static const Color divider = Color(0xFFECECE8);
  static const Color segmentBg = Color(0xFFF0EFEA);
  static const Color textMain = Color(0xFF1F2A24);
  static const Color textMuted = Color(0xFF5E5A4E);
  static const Color textBody = Color(0xFF3F4A42);
  // Dark enough for 12 px labels on the sand navigation pill (over 4.5:1).
  static const Color navInactive = Color(0xFF5E5A4E);
  static const Color badgeDot = Color(0xFFFF3B30);
  static const Color star = Color(0xFFD9A441);

  /// Neutral chip/icon-button fill for white surfaces (headers, bars) —
  /// the iOS-style light grey used instead of brand color for chrome.
  static const Color surfaceMuted = Color(0xFFF2F0EA);

  static const Color badgeGreenBg = Color(0xFFEDF3EC);
  static const Color badgeGreenText = Color(0xFF346538);
  static const Color badgeBlueBg = Color(0xFFE1F3FE);
  static const Color badgeBlueText = Color(0xFF1F6C9F);
  static const Color badgeAmberBg = Color(0xFFF2F0EA);
  static const Color badgeAmberText = Color(0xFF5E5A4E);

  static const Color secondaryButtonBg = Color(0xFFDBDCC7);
  static const Color secondaryButtonText = Color(0xFF233F32);

  static const Color error = Color(0xFFB3261E);
}
