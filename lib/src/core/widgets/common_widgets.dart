import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';
import 'glass_surface.dart';

/// The frosted liquid-glass card wrapper used throughout every screen body.
class InfoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const InfoCard({super.key, required this.child, this.padding = const EdgeInsets.all(18)});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: double.infinity,
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: dark ? context.surfaces.card : AppColors.card,
        tintOpacity: dark ? 0.94 : 0.62,
        borderColor: dark ? context.surfaces.borderSubtle : null,
        blurSigma: 18,
        padding: padding,
        child: child,
      ),
    );
  }
}

/// A "label ... value" row with a divider underneath, as used in lease
/// terms / key terms / contract record cards.
class KeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final bool showDivider;
  final bool ltrValue;

  const KeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = true,
    this.showDivider = true,
    this.ltrValue = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final valueStyle = bold
        ? context.type.body.copyWith(
            fontWeight: FontWeight.w700,
            color: dark
                ? Theme.of(context).colorScheme.onSurface
                : AppColors.textMain,
          )
        : context.type.body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: context.type.bodyMuted),
              ltrValue ? LtrText(value, style: valueStyle) : Text(value, style: valueStyle),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}

/// Mirrors a directional icon (chevrons, arrows) in RTL so it keeps
/// pointing the way reading flows, instead of always pointing right.
class DirectionalIcon extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double? size;
  const DirectionalIcon(this.icon, {super.key, this.color, this.size});

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final child = Icon(icon, color: color, size: size);
    return isRtl && !icon.matchTextDirection
        ? Transform.flip(flipX: true, child: child)
        : child;
  }
}

/// Isolates a numbers-only fragment (date, phone, code) with Unicode
/// directional-isolate marks so it keeps LTR order even when interpolated
/// into a larger Arabic sentence — the HIG rule that numbers and media
/// stay un-mirrored.
// ignore: text_direction_code_point_in_literal, text_direction_code_point_in_comment
String ltr(String value) => '⁦$value⁩';

/// Widget form of [ltr] for a standalone value (e.g. a KeyValueRow value
/// or a monospace hash block) rather than one embedded in a sentence.
class LtrText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const LtrText(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(text, style: style),
    );
  }
}

class AvatarInitials extends StatelessWidget {
  final String initials;
  final double radius;
  final Color background;
  final Color foreground;

  const AvatarInitials({
    super.key,
    required this.initials,
    this.radius = 22,
    this.background = AppColors.green,
    this.foreground = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      child: Text(
        initials,
        style: TextStyle(color: foreground, fontWeight: FontWeight.w700, fontFamily: context.type.body.fontFamily),
      ),
    );
  }
}

class SpecChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const SpecChip({super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.textMuted),
        const SizedBox(width: 6),
        Text(label, style: context.type.small.copyWith(color: AppColors.textBody)),
      ],
    );
  }
}

/// Simple segmented toggle (List/Map, English/Arabic, Active/Offers/Past).
class SegmentedToggle extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final Color backgroundOnLight;

  const SegmentedToggle({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.backgroundOnLight = AppColors.segmentBg,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final trackColor = dark ? context.surfaces.raised : backgroundOnLight;
    final activeBg = dark ? colors.primary : AppColors.green;
    final activeFg = dark ? colors.onPrimary : Colors.white;
    final inactiveFg = dark ? colors.onSurface : AppColors.textMain;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: trackColor, borderRadius: BorderRadius.circular(999)),
      child: Material(
        color: Colors.transparent,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(labels.length, (i) {
            final selected = i == selectedIndex;
            return Semantics(
              button: true,
              selected: selected,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? activeBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: selected && !dark
                        ? [BoxShadow(color: AppColors.green.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    style: context.type.chip.copyWith(
                      color: selected ? activeFg : inactiveFg,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// The single "nothing here" treatment used across every screen (empty
/// lists, no-results searches, not-yet-built sections) — icon, title and
/// an optional quieter body line, with room for an optional action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.action});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: colors.onSurfaceVariant),
            const SizedBox(height: 14),
            Text(title, style: context.type.cardTitleMedium, textAlign: TextAlign.center),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(body!, style: context.type.small, textAlign: TextAlign.center),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// The single error-with-retry treatment used across every screen that
/// loads data (handoff/quality-rules: "error with retry", never a bare
/// exception string).
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorState({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.error),
            const SizedBox(height: 14),
            Text(context.t('somethingWentWrong'), style: context.type.cardTitleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(message, style: context.type.small, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              SecondaryButton(label: context.t('retry'), expand: false, onPressed: onRetry),
            ],
          ],
        ),
      ),
    );
  }
}
