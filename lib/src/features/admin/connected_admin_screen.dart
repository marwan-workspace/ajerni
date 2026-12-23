import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/glass_surface.dart';
import '../auth/connected_account_screen.dart';
import '../auth/simulated_verification_screen.dart';
import '../communication/connected_conversation_reports.dart';
import '../listing/connected_listing_reports.dart';
import '../moderation/listing_moderation_screen.dart';

/// Each queue checks its own staff assignment against the signed-in session.
class ConnectedAdminScreen extends ConsumerStatefulWidget {
  const ConnectedAdminScreen({super.key});

  @override
  ConsumerState<ConnectedAdminScreen> createState() =>
      _ConnectedAdminScreenState();
}

class _ConnectedAdminScreenState extends ConsumerState<ConnectedAdminScreen> {
  int _tab = 0;
  static const _identity =
      kDebugMode && bool.fromEnvironment('AJERNI_DEMO_IDENTITY');

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(connectedAccountProvider)?.profile;
    if (profile == null || profile.role != 'admin') {
      return Scaffold(
        appBar: AppBar(title: Text(context.t('adminPanelTitle'))),
        body: EmptyState(
          icon: Icons.lock_outline,
          title: context.t('moderationDenied'),
          action: TextButton(
            onPressed: () =>
                context.go(profile == null ? '/welcome' : '/browse'),
            child: Text(
              context.t(profile == null ? 'backToLogin' : 'browseMarketplace'),
            ),
          ),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final queues = <Widget>[
      const ListingModerationTile(staff: true),
      ListTile(
        leading: const Icon(Icons.forum_outlined),
        title: Text(context.t('conversationReportsTitle')),
        subtitle: Text(context.t('conversationReportReviewQueue')),
        trailing: const DirectionalIcon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ConversationReportsScreen(
              actor: profile.id,
              initialStaffMode: true,
            ),
          ),
        ),
      ),
    ];
    final checks = <Widget>[
      if (_identity)
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: Text(context.t('simulatedIdentityQueue')),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  SimulatedVerificationScreen.identity(actor: profile.id),
            ),
          ),
        ),
      if (simulatedOwnershipEnabled)
        ListTile(
          leading: const Icon(Icons.rule_folder_outlined),
          title: Text(context.t('simulatedOwnershipQueue')),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  SimulatedVerificationScreen.ownershipQueue(actor: profile.id),
            ),
          ),
        ),
    ];
    final actions = [
      IconButton(
        icon: const Icon(Icons.home_outlined),
        tooltip: context.t('browseMarketplace'),
        onPressed: () => context.go('/browse'),
      ),
      IconButton(
        icon: const Icon(Icons.logout),
        tooltip: context.t('connectedSignOut'),
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          messenger.clearSnackBars();
          try {
            await ref.read(connectedAccountProvider.notifier).signOut();
            if (context.mounted) context.go('/welcome');
          } catch (_) {
            if (context.mounted) {
              messenger.showSnackBar(
                SnackBar(content: Text(context.t('connectedAccountError'))),
              );
            }
          }
        },
      ),
    ];
    return Scaffold(
      backgroundColor: dark ? colors.surface : AppColors.sand,
      appBar: dark
          ? AppBar(title: Text(context.t('adminPanelTitle')), actions: actions)
          : GlassAppBar(title: context.t('adminPanelTitle'), actions: actions),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              key: ValueKey(profile.id),
              padding: const EdgeInsets.all(AppDimens.screenPadding),
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                      child: const Icon(Icons.admin_panel_settings_outlined),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        profile.fullName,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (checks.isNotEmpty) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedToggle(
                      labels: [
                        context.t('adminReports'),
                        context.t('accountSafety'),
                      ],
                      selectedIndex: _tab,
                      onChanged: (index) => setState(() => _tab = index),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  context.t(_tab == 0 ? 'staffIntro' : 'staffChecks'),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
                GlassSurface(
                  tint: dark ? colors.surfaceContainer : AppColors.card,
                  tintOpacity: .7,
                  blurSigma: 18,
                  child: Material(
                    color: Colors.transparent,
                    child: ListTileTheme(
                      data: ListTileThemeData(
                        iconColor: colors.primary,
                        minVerticalPadding: 18,
                      ),
                      child: Column(
                        children: ListTile.divideTiles(
                          context: context,
                          tiles: _tab == 0 || checks.isEmpty ? queues : checks,
                        ).toList(),
                      ),
                    ),
                  ),
                ),
                if (_tab == 0) ...[
                  const SizedBox(height: 24),
                  Text(
                    context.t('personalActivity'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const ConnectedListingReportsTile(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
