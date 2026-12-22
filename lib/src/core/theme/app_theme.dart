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
  AppTextStyles get type {
    final theme = Theme.of(this);
    final styles = theme.extension<AppTypography>()?.styles;
    if (styles != null) return styles;
    final colors = theme.colorScheme;
    return AppTextStyles(
      AppFonts.forLocale(Localizations.localeOf(this)),
      mainColor: colors.onSurface,
      bodyColor: colors.onSurface,
      mutedColor: colors.onSurfaceVariant,
      eyebrowColor: colors.primary,
    );
  }

  AppSurfaceTokens get surfaces =>
      Theme.of(this).extension<AppSurfaceTokens>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppSurfaceTokens.dark
          : AppSurfaceTokens.light);
}

/// Semantic surface tiers, warm Amman-stone accents, and motion timings.
class AppSurfaceTokens extends ThemeExtension<AppSurfaceTokens> {
  const AppSurfaceTokens({
    required this.page,
    required this.card,
    required this.raised,
    required this.sandTint,
    required this.sandOnTint,
    required this.borderSubtle,
    required this.coverStart,
    required this.coverEnd,
    this.fastMotion = const Duration(milliseconds: 160),
    this.normalMotion = const Duration(milliseconds: 220),
  });

  final Color page;
  final Color card;
  final Color raised;
  final Color sandTint;
  final Color sandOnTint;
  final Color borderSubtle;
  final Color coverStart;
  final Color coverEnd;
  final Duration fastMotion;
  final Duration normalMotion;

  static const light = AppSurfaceTokens(
    page: Color(0xFFF7F6F2),
    card: Color(0xFFFFFFFF),
    raised: Color(0xFFEFEDE7),
    sandTint: Color(0xFFF3ECE0),
    sandOnTint: Color(0xFF4D3E2B),
    borderSubtle: Color(0xFFE3E0D8),
    coverStart: Color(0xFFECEAE1),
    coverEnd: Color(0xFFDFE6DF),
  );

  static const dark = AppSurfaceTokens(
    page: Color(0xFF0F1713),
    card: Color(0xFF17221D),
    raised: Color(0xFF1F2E27),
    sandTint: Color(0xFF2C251C),
    sandOnTint: Color(0xFFEAD9BF),
    borderSubtle: Color(0xFF2B3A32),
    coverStart: Color(0xFF1B2822),
    coverEnd: Color(0xFF23362C),
  );

  @override
  AppSurfaceTokens copyWith({
    Color? page,
    Color? card,
    Color? raised,
    Color? sandTint,
    Color? sandOnTint,
    Color? borderSubtle,
    Color? coverStart,
    Color? coverEnd,
    Duration? fastMotion,
    Duration? normalMotion,
  }) => AppSurfaceTokens(
    page: page ?? this.page,
    card: card ?? this.card,
    raised: raised ?? this.raised,
    sandTint: sandTint ?? this.sandTint,
    sandOnTint: sandOnTint ?? this.sandOnTint,
    borderSubtle: borderSubtle ?? this.borderSubtle,
    coverStart: coverStart ?? this.coverStart,
    coverEnd: coverEnd ?? this.coverEnd,
    fastMotion: fastMotion ?? this.fastMotion,
    normalMotion: normalMotion ?? this.normalMotion,
  );

  @override
  AppSurfaceTokens lerp(ThemeExtension<AppSurfaceTokens>? other, double t) {
    if (other is! AppSurfaceTokens) return this;
    return AppSurfaceTokens(
      page: Color.lerp(page, other.page, t) ?? page,
      card: Color.lerp(card, other.card, t) ?? card,
      raised: Color.lerp(raised, other.raised, t) ?? raised,
      sandTint: Color.lerp(sandTint, other.sandTint, t) ?? sandTint,
      sandOnTint: Color.lerp(sandOnTint, other.sandOnTint, t) ?? sandOnTint,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      coverStart: Color.lerp(coverStart, other.coverStart, t) ?? coverStart,
      coverEnd: Color.lerp(coverEnd, other.coverEnd, t) ?? coverEnd,
      fastMotion: fastMotion,
      normalMotion: normalMotion,
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData dark(Locale locale) {
    final family = AppFonts.forLocale(locale);
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      brightness: Brightness.dark,
      primary: const Color(0xffa6d9b8),
      surface: const Color(0xff17221d),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: family,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppSurfaceTokens.dark.page,
      appBarTheme: AppBarTheme(
        backgroundColor: AppSurfaceTokens.dark.page,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: family,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      extensions: [
        AppTypography(
          AppTextStyles(
            family,
            mainColor: scheme.onSurface,
            bodyColor: scheme.onSurface,
            mutedColor: scheme.onSurfaceVariant,
            eyebrowColor: scheme.primary,
          ),
        ),
        AppSurfaceTokens.dark,
      ],
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
          textStyle: TextStyle(
            fontFamily: family,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppSurfaceTokens.dark.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppSurfaceTokens.dark.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppSurfaceTokens.dark.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppSurfaceTokens.dark.card,
        indicatorColor: scheme.primary.withValues(alpha: 0.2),
        elevation: 0,
      ),
    );
  }

  static ThemeData build(Locale locale) {
    final fontFamily = AppFonts.forLocale(locale);
    final typography = AppTextStyles(fontFamily);

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: AppSurfaceTokens.light.page,
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: AppColors.card,
        elevation: 0,
        indicatorColor: Color(0xffdfeee4),
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.green,
        primary: AppColors.green,
        secondary: AppColors.rust,
        surface: AppColors.card,
        error: AppColors.error,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppSurfaceTokens.light.page,
        foregroundColor: AppColors.textMain,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.textMain,
        ),
      ),
      textTheme: Typography.material2021().black.apply(fontFamily: fontFamily),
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
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          borderSide: const BorderSide(color: AppColors.green, width: 1.5),
        ),
      ),
      dividerColor: AppColors.divider,
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.green
              : Colors.transparent,
        ),
        side: const BorderSide(color: AppColors.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        ),
        titleTextStyle: typography.cardTitle,
        contentTextStyle: typography.body,
      ),
      extensions: [AppTypography(typography), AppSurfaceTokens.light],
    );
  }
}
