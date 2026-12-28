import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import 'glass_surface.dart';

class NavTab {
  final IconData icon;
  final String labelKey;
  const NavTab(this.icon, this.labelKey);

  static const home = NavTab(Icons.home_outlined, 'navHome');
  static const messages = NavTab(Icons.chat_bubble_outline, 'navMessages');
  static const rentals = NavTab(Icons.description_outlined, 'navRentals');
  static const valuation = NavTab(Icons.insights_outlined, 'navPrices');
  static const profile = NavTab(Icons.person_outline, 'navProfile');
}

/// Floating pill bottom navigation. Driven by a [StatefulShellRoute] so each
/// tab keeps its own back stack and switching tabs never discards navigation
/// history (design tokens: 16 margin, 24 from bottom, height 68, radius 28).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  /// Marks the Messages tab while something there is unread.
  final bool messagesUnread;
  const AppBottomNav({super.key, required this.currentIndex, required this.onTap, this.messagesUnread = false});

  static const tabs = [NavTab.home, NavTab.messages, NavTab.rentals, NavTab.valuation, NavTab.profile];

  /// Narrowest a tab may get before its share of the spare room is added.
  static const _minTabWidth = 44.0;

  /// Space under the pill; more than the design's 24 on phones whose system
  /// buttons are taller than that.
  static double bottomOffsetOf(BuildContext context) =>
      math.max(AppDimens.navBottomOffset, MediaQuery.viewPaddingOf(context).bottom);

  /// Width each tab's label needs. Equal fifths cut off the longest labels on
  /// a narrow phone while the short ones had room to spare.
  List<double> _labelWidths(BuildContext context, TextStyle style, TextScaler scaler) {
    return [
      for (final tab in tabs)
        () {
          final painter = TextPainter(
            text: TextSpan(text: context.t(tab.labelKey), style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return math.max(_minTabWidth, width + 2);
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDimens.navMargin,
        0,
        AppDimens.navMargin,
        bottomOffsetOf(context),
      ),
      child: GlassSurface(
        radius: AppDimens.navRadius,
        // Solid sand with a firm border, so the pill always reads as a
        // separate floating surface on the white page.
        tint: const Color(0xFFEDEAE0),
        tintOpacity: 1,
        padding: EdgeInsets.zero,
        borderColor: const Color(0xFFCFCBBC),
        shadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 22, offset: const Offset(0, 6)),
        ],
        child: SizedBox(
          height: AppDimens.navHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The pill has a fixed height, so its labels only grow a little.
              final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
              final style = DefaultTextStyle.of(context).style.merge(context.type.navLabel);
              final widths = _labelWidths(context, style, scaler);
              final spare = constraints.maxWidth - widths.fold<double>(0, (sum, width) => sum + width);
              final share = math.max(0.0, spare / tabs.length);
              return Row(
                children: List.generate(tabs.length, (i) {
                  final tab = tabs[i];
                  final active = i == currentIndex;
                  final unread = messagesUnread && tab == NavTab.messages;
                  final color = active ? AppColors.green : AppColors.navInactive;
                  return Expanded(
                    flex: ((widths[i] + share) * 100).round(),
                    child: Semantics(
                      button: true,
                      selected: active,
                      value: unread ? context.t('unreadLabel') : null,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppDimens.navRadius),
                        onTap: () => onTap(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // The current tab is marked by shape as well as color.
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: active ? AppColors.green.withValues(alpha: 0.13) : null,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(tab.icon, color: color, size: 22),
                                  if (unread)
                                    const Positioned(
                                      right: -2,
                                      top: -2,
                                      child: CircleAvatar(radius: 4, backgroundColor: AppColors.badgeDot),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                context.t(tab.labelKey),
                                maxLines: 1,
                                softWrap: false,
                                textScaler: scaler,
                                style: context.type.navLabel.copyWith(color: color),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ),
    );
  }
}
