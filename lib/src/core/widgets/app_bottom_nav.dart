import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import 'glass_surface.dart';

class NavTab {
  final IconData icon;
  final String labelKey;
  final bool showDot;
  const NavTab(this.icon, this.labelKey, {this.showDot = false});

  static const home = NavTab(Icons.home_outlined, 'navHome');
  static const messages = NavTab(Icons.chat_bubble_outline, 'navMessages');
  static const rentals = NavTab(Icons.description_outlined, 'navRentals');
  static const valuation = NavTab(Icons.insights_outlined, 'navPrices');
  static const profile = NavTab(Icons.person_outline, 'navProfile');
}

/// Floating liquid-glass pill bottom navigation. Driven by a
/// [StatefulShellRoute] so each tab keeps its own back stack and switching
/// tabs never discards navigation history (design tokens: 16 margin, 24
/// from bottom, height 68, radius 28).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const AppBottomNav({super.key, required this.currentIndex, required this.onTap, this.connected = false});
  final bool connected;

  List<NavTab> get tabs => [NavTab.home, NavTab.messages, NavTab.rentals, if (connected) NavTab.valuation, NavTab.profile];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final compact = MediaQuery.sizeOf(context).width < 380 || MediaQuery.textScalerOf(context).scale(12) > 15;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDimens.navMargin,
        0,
        AppDimens.navMargin,
        AppDimens.navBottomOffset,
      ),
      child: GlassSurface(
        radius: AppDimens.navRadius,
        // Fully opaque fill — any transparency here let the white page show
        // through and the pill kept reading as invisible. A solid, slightly
        // darker neutral plus a firm border makes it unmistakably a separate
        // floating surface instead of a glass effect on white.
        tint: dark ? context.surfaces.raised : const Color(0xFFEDEAE0),
        tintOpacity: 1,
        blurSigma: 0,
        padding: EdgeInsets.zero,
        borderColor: dark ? context.surfaces.borderSubtle : const Color(0xFFCFCBBC),
        shadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2)),
          BoxShadow(color: Colors.black.withValues(alpha: 0.20), blurRadius: 30, offset: const Offset(0, 14)),
        ],
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            height: AppDimens.navHeight,
            child: Row(
              children: List.generate(tabs.length, (i) {
                final tab = tabs[i];
                final active = i == currentIndex;
                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: active,
                    child: Tooltip(
                      message: context.t(tab == NavTab.profile && connected ? 'connectedAccountTitle' : tab.labelKey),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppDimens.navRadius),
                        onTap: () => onTap(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(tab.icon, color: active ? Theme.of(context).colorScheme.primary : dark ? Theme.of(context).colorScheme.onSurfaceVariant : AppColors.navInactive, size: 22),
                                if (tab.showDot)
                                  const PositionedDirectional(
                                    end: -2,
                                    top: -2,
                                    child: CircleAvatar(radius: 4, backgroundColor: AppColors.badgeDot),
                                  ),
                              ],
                            ),
                            if (!compact) const SizedBox(height: 4),
                            if (!compact) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(
                              context.t(tab.labelKey),
                              style: context.type.navLabel.copyWith(
                                color: active ? Theme.of(context).colorScheme.primary : dark ? Theme.of(context).colorScheme.onSurfaceVariant : AppColors.navInactive,
                              ),
                            ))),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
