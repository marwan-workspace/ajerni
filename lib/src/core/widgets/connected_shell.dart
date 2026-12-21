import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../../features/auth/connected_account_screen.dart';
import '../../features/communication/connected_messages_screen.dart';
import '../../features/listing/public_discovery_screen.dart';
import '../l10n/app_localizations.dart';
import 'app_bottom_nav.dart';
import '../providers/auth_controller.dart';
import '../../data/models/app_user.dart';
import '../../features/listing/connected_owner_listings_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/valuation/valuation_screen.dart' as prices;
import '../../features/copilot/copilot_bubble.dart';
import '../../features/auth/rental_law_screen.dart';
import '../../features/rentals/connected_rentals_screen.dart';
import 'package:go_router/go_router.dart';

/// Home and Explore share a result set. Private tabs are mounted only on
/// demand, and their retained widgets are discarded on account changes.
class ConnectedShell extends ConsumerStatefulWidget {
  const ConnectedShell({
    super.key,
    this.explore = false,
    this.initialQuery = const PublicListingQuery(),
  });
  final PublicListingQuery initialQuery;
  final bool explore;

  @override
  ConsumerState<ConnectedShell> createState() => _ConnectedShellState();
}

class _ConnectedShellState extends ConsumerState<ConnectedShell> {
  int _index = 0;
  late bool _explore = widget.explore;
  bool _accountForm = false;
  @override
  void didUpdateWidget(ConnectedShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.explore != widget.explore) {
      _explore = widget.explore;
      _index = 0;
    }
  }
  final _visited = <int>{};

  void _select(int index) {
    FocusScope.of(context).unfocus();
    if ((index == 2 || index == 3) &&
        ref.read(connectedAccountProvider)?.profile == null) {
      index = 4;
    }
    if (index == 0 && widget.explore) {
      context.go('/browse');
    }
    setState(() {
      _accountForm = index == 4 && ref.read(connectedAccountProvider)?.profile == null;
      _index = index;
      if (index < 2) _explore = index == 1;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(connectedAuthConfigProvider).isEnabled;
    final profile = ref.watch(connectedAccountProvider)?.profile;
    final actor = profile?.id;
    final signedIn = actor != null && accounts;
    final owner = signedIn && profile?.isLessor == true &&
        ref.watch(authControllerProvider).role == UserRole.owner;
    ref.listen(connectedAccountProvider, (previous, next) {
      if (previous?.profile?.id != next?.profile?.id) {
        ref.read(copilotBubbleVisibleProvider.notifier).state = true;
        setState(() {
          _visited.removeAll([2, 3, 5]);
          if (_index == 2 || _index == 3 || _index == 5) _index = 4;
        });
      }
    });
    final compact =
        MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(12) > 14;
    return PopScope(
      canPop: _index == 0 && !widget.explore,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _select(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Stack(children: [
        Positioned.fill(child:IndexedStack(
          index: _index <= 1 ? 0 : _index - 1,
          children: [
            if(owner && !_explore)
              if(_index == 0) ConnectedOwnerHomeScreen(key:ValueKey(actor)) else const SizedBox.shrink()
            else PublicDiscoveryScreen(
              initialQuery: widget.initialQuery,
              explore: _explore,
            ),
            if (accounts) ...[
              if (_visited.contains(2) && actor != null)
                ConnectedMessagesScreen(key: ValueKey(('messages', actor)))
              else
                const SizedBox.shrink(),
              if (_visited.contains(3) && actor != null)
                ConnectedRentalsScreen(key: ValueKey(('contracts', actor)))
              else
                const SizedBox.shrink(),
              if ((_visited.contains(4) && actor != null) || _index == 4)
                if (actor != null && !_accountForm)
                  ProfileScreen(key: ValueKey(('profile', actor)))
                else ConnectedAccountScreen(onReturnHome: () => _select(0))
              else
                const SizedBox.shrink(),
              if (_visited.contains(5) && actor != null)
                prices.ValuationScreen(key: ValueKey(('prices', actor)), actor: actor)
              else const SizedBox.shrink(),
            ],
          ],
        )),
        if (signedIn && MediaQuery.viewInsetsOf(context).bottom == 0)
          Positioned.fill(child: CopilotBubbleLayer(
            key: ValueKey(('copilot',actor)),
            onOpen: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => RentalLawScreen(actor: actor),
            )),
          )),
        ]),
        bottomNavigationBar: signedIn ? SafeArea(
          top:false,
          child: AppBottomNav(
            connected:true,
            currentIndex:const {0:0,1:0,2:1,3:2,5:3,4:4}[_index]!,
            onTap:(i)=>_select(const [0,2,3,5,4][i]),
          ),
        ) : SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Material(
            elevation: 5,
            shadowColor: Colors.black38,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(28),
            child: NavigationBar(
              backgroundColor: Theme.of(context).brightness == Brightness.light
                  ? const Color(0xFFEDEAE0)
                  : null,

              selectedIndex: _index,
              onDestinationSelected: _select,
              height: 68,
              labelBehavior: compact
                  ? NavigationDestinationLabelBehavior.alwaysHide
                  : NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home),
                  label: context.t('navHome'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.explore_outlined),
                  selectedIcon: const Icon(Icons.explore),
                  label: context.t('navExplore'),
                ),
                if (accounts) ...[
                  NavigationDestination(
                    icon: const Icon(Icons.chat_bubble_outline),
                    selectedIcon: const Icon(Icons.chat_bubble),
                    tooltip: context.t('navMessages'),
                    label: context.t('navMessages'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.key_outlined),
                    selectedIcon: const Icon(Icons.key),
                    tooltip: context.t('navRentals'),
                    label: context.t('navRentals'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.person_outline),
                    selectedIcon: const Icon(Icons.person),
                    label: context.t('navProfile'),
                    tooltip: context.t('connectedAccountTitle'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
