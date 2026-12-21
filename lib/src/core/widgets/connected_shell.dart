import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../../features/auth/connected_account_screen.dart';
import '../../features/communication/connected_messages_screen.dart';
import '../../features/contract/connected_contracts_screen.dart';
import '../../features/listing/public_discovery_screen.dart';
import '../l10n/app_localizations.dart';

/// Home and Explore share a result set. Private tabs are mounted only on
/// demand, and their retained widgets are discarded on account changes.
class ConnectedShell extends ConsumerStatefulWidget {
  const ConnectedShell({
    super.key,
    this.initialQuery = const PublicListingQuery(),
  });
  final PublicListingQuery initialQuery;

  @override
  ConsumerState<ConnectedShell> createState() => _ConnectedShellState();
}

class _ConnectedShellState extends ConsumerState<ConnectedShell> {
  int _index = 0;
  bool _explore = false;
  final _visited = <int>{};

  void _select(int index) {
    FocusScope.of(context).unfocus();
    if ((index == 2 || index == 3) &&
        ref.read(connectedAccountProvider)?.profile == null) {
      index = 4;
    }
    setState(() {
      _index = index;
      if (index < 2) _explore = index == 1;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(connectedAuthConfigProvider).isEnabled;
    final actor = ref.watch(connectedAccountProvider)?.profile?.id;
    ref.listen(connectedAccountProvider, (previous, next) {
      if (previous?.profile?.id != next?.profile?.id) {
        setState(() {
          _visited.removeAll([2, 3]);
          if (_index == 2 || _index == 3) _index = 4;
        });
      }
    });
    final compact =
        MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(12) > 14;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _select(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: IndexedStack(
          index: _index <= 1 ? 0 : _index - 1,
          children: [
            PublicDiscoveryScreen(
              initialQuery: widget.initialQuery,
              explore: _explore,
            ),
            if (accounts) ...[
              if (_visited.contains(2) && actor != null)
                ConnectedMessagesScreen(key: ValueKey(('messages', actor)))
              else
                const SizedBox.shrink(),
              if (_visited.contains(3) && actor != null)
                ConnectedContractsScreen(key: ValueKey(('contracts', actor)))
              else
                const SizedBox.shrink(),
              if ((_visited.contains(4) && actor != null) || _index == 4)
                ConnectedAccountScreen(onReturnHome: () => _select(0))
              else
                const SizedBox.shrink(),
            ],
          ],
        ),
        bottomNavigationBar: SafeArea(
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
