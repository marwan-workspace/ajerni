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
        AppDimens.actionBarBottomOffset,
      ),
      child: GlassSurface(
        radius: AppDimens.actionBarRadius,
        tint: AppColors.card,
        tintOpacity: 0.72,
        blurSigma: 26,
        padding: const EdgeInsets.all(16),
        shadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 30, offset: const Offset(0, 12)),
        ],
        child: SafeArea(top: false, child: child),
      ),
    );
  }
}
