import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/copilot/copilot_bubble.dart';
import '../providers/auth_controller.dart';
import '../providers/inbox_providers.dart';
import '../theme/app_colors.dart';
import 'app_bottom_nav.dart';
import 'live_refresh.dart';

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
    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          LiveRefresh(onCheck: () async => refreshUnread(ref), child: navigationShell),
          if (!ref.watch(isGuestProvider))
            Positioned.fill(child: Offstage(offstage: menuOpen, child: const CopilotBubbleLayer())),
          // Above an open keyboard the menu would cover the field being typed in.
          if (!menuOpen && MediaQuery.viewInsetsOf(context).bottom == 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppBottomNav(
              currentIndex: navigationShell.currentIndex,
              messagesUnread: ref.watch(messagesHaveUnreadProvider),
              onTap: (index) {
                refreshUnread(ref);
                navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex);
              },
            ),
          ),
        ],
      ),
    );
  }
}
