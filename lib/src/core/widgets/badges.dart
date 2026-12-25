import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class AppBadge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  const AppBadge({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  factory AppBadge.verifiedTitle(String label) => AppBadge(
        label: label,
        background: AppColors.green,
        foreground: Colors.white,
        icon: Icons.verified_outlined,
      );

  factory AppBadge.basicListing(String label) =>
      AppBadge(label: label, background: AppColors.badgeAmberBg, foreground: AppColors.badgeAmberText);

  factory AppBadge.ownerNoCommission(String label) =>
      AppBadge(label: label, background: AppColors.badgeGreenBg, foreground: AppColors.badgeGreenText);

  factory AppBadge.digitalContract(String label) =>
      AppBadge(label: label, background: AppColors.badgeBlueBg, foreground: AppColors.badgeBlueText);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(child: Text(label, style: context.type.chip.copyWith(color: foreground))),
        ],
      ),
    );
  }
}
