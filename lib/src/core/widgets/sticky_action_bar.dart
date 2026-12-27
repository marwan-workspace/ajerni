import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import 'glass_surface.dart';

/// The floating frosted-glass action bar pinned to the bottom of a screen
/// (Details, MakeOffer, Review, Sign, Signed).
class StickyActionBar extends StatelessWidget {
  final Widget child;
  const StickyActionBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDimens.actionBarMargin,
        0,
        AppDimens.actionBarMargin,
        // The bar floats above the system buttons, so they add no empty space inside it.
        math.max(AppDimens.actionBarBottomOffset, MediaQuery.paddingOf(context).bottom),
      ),
      child: GlassSurface(
        radius: AppDimens.actionBarRadius,
        tint: AppColors.card,
        // Nearly solid: text scrolling behind must not mix with the buttons.
        tintOpacity: 0.94,
        blurSigma: 26,
        borderColor: AppColors.border,
        padding: const EdgeInsets.all(16),
        shadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 8)),
        ],
        child: child,
      ),
    );
  }
}
