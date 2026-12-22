import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_theme.dart';
import 'glass_surface.dart';

/// The green hero header used by every screen in the rental journey
/// (MakeOffer, Owner, Counter, Verify, Review, Sign, Signed), with an
/// optional step progress bar and leading back/close button.
class JourneyHeader extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final String heroTitle;
  final String? subtitle;
  final int totalSteps;
  final int currentStep; // 1-based; 0 to hide the bar
  final VoidCallback? onBack;
  final bool useCloseIcon;
  final List<Widget>? trailing;

  const JourneyHeader({
    super.key,
    required this.title,
    this.eyebrow,
    required this.heroTitle,
    this.subtitle,
    this.totalSteps = 0,
    this.currentStep = 0,
    this.onBack,
    this.useCloseIcon = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Container(
      color: dark ? context.surfaces.card : AppColors.card,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
            child: Row(
              children: [
                _HeaderIconButton(
                  icon: useCloseIcon ? Icons.close : Icons.arrow_back,
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: dark ? colors.onSurface : AppColors.textMain,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      fontFamily: context.type.body.fontFamily,
                    ),
                  ),
                ),
                if (trailing != null) ...trailing!,
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(eyebrow!.toUpperCase(), style: context.type.eyebrow),
                  const SizedBox(height: 10),
                ],
                Text(heroTitle, style: context.type.hero),
                if (subtitle != null) ...[
                  const SizedBox(height: 8),
                  Text(subtitle!, style: context.type.heroSubtitle),
                ],
              ],
            ),
          ),
          if (totalSteps > 0) ...[
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
              child: Row(
                children: List.generate(totalSteps, (i) {
                  final filled = i < currentStep;
                  return Expanded(
                    child: Container(
                      margin: EdgeInsetsDirectional.only(end: i == totalSteps - 1 ? 0 : 6),
                      height: 4,
                      decoration: BoxDecoration(
                        color: filled ? AppColors.green : AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  const _HeaderIconButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: GlassCircle(
        size: AppDimens.iconButtonSize,
        tint: AppColors.surfaceMuted,
        tintOpacity: 1,
        onTap: onPressed,
        child: Icon(icon, color: AppColors.textMain, size: 20),
      ),
    );
  }
}
