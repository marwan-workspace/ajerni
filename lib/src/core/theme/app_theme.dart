import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_dimens.dart';
import 'app_text_styles.dart';

/// Theme extension so any widget can do
/// `Theme.of(context).extension<AppTypography>()!.sectionHeading`.
class AppTypography extends ThemeExtension<AppTypography> {
  final AppTextStyles styles;
  const AppTypography(this.styles);

  @override
  AppTypography copyWith({AppTextStyles? styles}) =>
      AppTypography(styles ?? this.styles);

  @override
  AppTypography lerp(ThemeExtension<AppTypography>? other, double t) => this;
}

extension AppTypographyContext on BuildContext {
  AppTextStyles get type =>
      Theme.of(this).extension<AppTypography>()!.styles;
}

class AppTheme {
  AppTheme._();

  static ThemeData build(Locale locale) {
    final fontFamily = AppFonts.forLocale(locale);
    final fallback = AppFonts.fallbackFor(fontFamily);
    final typography = AppTextStyles(fontFamily);

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: AppColors.sand,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.green,
        primary: AppColors.green,
        secondary: AppColors.rust,
        surface: AppColors.card,
        error: AppColors.error,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.textMain,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fallback,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.textMain,
        ),
      ),
      textTheme: Typography.material2021().black.apply(fontFamily: fontFamily, fontFamilyFallback: fallback),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.rust,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(AppDimens.buttonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.buttonRadiusPill),
          ),
          textStyle: typography.buttonLabel,
          elevation: 0,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          borderSide: const BorderSide(color: AppColors.green, width: 2),
        ),
      ),
      dividerColor: AppColors.divider,
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? AppColors.green : Colors.transparent,
        ),
        side: const BorderSide(color: AppColors.inputBorder, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimens.cardRadius)),
        titleTextStyle: typography.cardTitle,
        contentTextStyle: typography.body,
      ),
      extensions: [AppTypography(typography)],
    );
  }
}
