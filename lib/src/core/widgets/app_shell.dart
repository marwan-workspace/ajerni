import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/copilot/copilot_bubble.dart';
import '../theme/app_colors.dart';
import 'app_bottom_nav.dart';

/// Shell for the 5 tab screens (Home, Messages, My rentals, Prices, Profile)
/// with the floating legal-copilot bubble on top.
/// Each branch keeps its own navigation stack via [StatefulShellRoute], so
/// switching tabs never discards history and the system back button pops
/// within the active tab before it ever reaches "exit app".
class AppShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          navigationShell,
          const Positioned.fill(child: CopilotBubbleLayer()),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppBottomNav(
              currentIndex: navigationShell.currentIndex,
              onTap: (index) => navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
