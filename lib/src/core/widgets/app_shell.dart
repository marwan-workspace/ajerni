import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/copilot/copilot_bubble.dart';
import '../providers/auth_controller.dart';
import '../providers/inbox_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import 'app_bottom_nav.dart';
import 'live_refresh.dart';

/// Whether the Copilot bubble would sit on top of what someone is reading or
/// filling in on a tab. It steps aside while this is true.
final copilotCoversProvider = StateProvider.family<bool, int>((ref, tab) => false);

/// Wraps a tab's page and keeps [copilotCoversProvider] in step with its
/// scrolling. The Prices form shows the bubble only when nothing is left below
/// the fold, so it never lands on a field or button. The other tabs hide it
/// while moving down the page and bring it back on the way up.
class CopilotClearance extends ConsumerWidget {
  final int tab;
  final Widget child;
  const CopilotClearance({super.key, required this.tab, required this.child});

  void _update(WidgetRef ref, ScrollMetrics page, double moved) {
    if (page.axis != Axis.vertical) return;
    final bool covers;
    if (AppBottomNav.tabs[tab] == NavTab.profile) {
      // Profile has a dedicated Copilot row. Keep the menu rows unobstructed.
      covers = page.maxScrollExtent > page.minScrollExtent;
    } else if (AppBottomNav.tabs[tab] == NavTab.valuation) {
      covers = page.extentAfter > 1;
    } else if (page.pixels <= page.minScrollExtent + 8) {
      covers = false;
    } else if (page.extentAfter < 8) {
      // Also ignores the bounce back from the end of a list.
      covers = true;
    } else if (moved.abs() > 0.5) {
      covers = moved > 0;
    } else {
      return;
    }
    ref.read(copilotCoversProvider(tab).notifier).state = covers;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Metrics cover a page that grows or shrinks without being scrolled.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notice) {
        if (notice.depth == 0) _update(ref, notice.metrics, 0);
        return false;
      },
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notice) {
          if (notice.depth == 0) _update(ref, notice.metrics, notice.scrollDelta ?? 0);
          return false;
        },
        child: child,
      ),
    );
  }
}

/// Shell for the 5 tab screens (Home, Messages, My rentals, Prices, Profile)
/// with the floating legal-copilot bubble on top.
/// Each branch keeps its own navigation stack via [StatefulShellRoute], so
/// switching tabs never discards history and the system back button pops
/// within the active tab before it ever reaches "exit app".
class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  final bool menuOpen;
  const AppShell({super.key, required this.navigationShell, required this.menuOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    followNews(ref);
    // Above an open keyboard the floating controls would cover the field being typed in.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final covers = ref.watch(copilotCoversProvider(navigationShell.currentIndex));
    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          LiveRefresh(onCheck: () async => refreshUnread(ref), child: navigationShell),
          if (!ref.watch(isGuestProvider))
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              // Rises with the menu on phones with tall system buttons.
              bottom: AppBottomNav.bottomOffsetOf(context) - AppDimens.navBottomOffset,
              child: Offstage(
                offstage: menuOpen || typing,
                child: IgnorePointer(
                  ignoring: covers,
                  child: ExcludeSemantics(
                    excluding: covers,
                    child: AnimatedOpacity(
                      opacity: covers ? 0 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      child: const CopilotBubbleLayer(),
                    ),
                  ),
                ),
              ),
            ),
          if (!menuOpen && !typing)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, AppColors.sand],
                            stops: [0, 0.78],
                          ),
                        ),
                      ),
                    ),
                  ),
                  AppBottomNav(
                    currentIndex: navigationShell.currentIndex,
                    messagesUnread: ref.watch(messagesHaveUnreadProvider),
                    onTap: (index) {
                      refreshUnread(ref);
                      navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex);
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
