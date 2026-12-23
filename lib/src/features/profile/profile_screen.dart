import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/app_user.dart';
import '../auth/connected_account_screen.dart';
import 'package:flutter/foundation.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider);
    final connected = ref.watch(connectedAccountProvider)?.profile;
    final locale = ref.watch(localeControllerProvider);
    final isAr = locale.languageCode == 'ar';
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      body: SafeArea(
        bottom: false,
        child: ListView(
              padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 140),
              children: [
                Text(context.t('profileTitle'), style: context.type.sectionHeading),
                const SizedBox(height: 18),
                InfoCard(
                  child: Row(
                    children: [
                      AvatarInitials(initials: user.initials.isEmpty ? '?' : user.initials, radius: 26),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.name.isEmpty ? context.t('roleTenant') : user.name, style: context.type.cardTitle),
                            if(user.phone.isNotEmpty) LtrText(user.phone, style: context.type.small),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if ((connected == null || connected.isLessor) && (user.role == UserRole.tenant || user.role == UserRole.owner)) ...[
                  InfoCard(
                    child: Row(
                      children: [
                        Icon(
                          user.role == UserRole.owner ? Icons.home_work_outlined : Icons.person_outline,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.role == UserRole.owner ? context.t('roleOwner') : context.t('roleTenant'),
                                style: context.type.cardTitleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(context.t('settingsAccountTypeHint'), style: context.type.small),
                            ],
                          ),
                        ),
                        Switch(
                          value: user.role == UserRole.owner,
                          activeTrackColor: AppColors.green,
                          onChanged: (toOwner) {
                            ref.read(authControllerProvider.notifier).switchRole(toOwner ? UserRole.owner : UserRole.tenant);
                            ScaffoldMessenger.of(context)
                              ..clearSnackBars()
                              ..showSnackBar(SnackBar(content: Text(context.t('roleSwitched'))));
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if(connected != null) ...[
                  _MenuTile(icon: Icons.edit_outlined,label:context.t('editProfile'),onTap:()=>context.push('/browse/account/edit')),
                  _sectionLabel(context,'hubActivity'),
                  if(connected.isLessor) _MenuTile(icon:Icons.home_work_outlined,label:context.t('myListings'),onTap:()=>context.push('/browse/account/listings')),
                  _MenuTile(icon:Icons.bookmark_border,label:context.t('connectedFavoritesTitle'),onTap:()=>context.push('/browse/account/saved')),
                  _MenuTile(icon:Icons.saved_search,label:context.t('savedSearchesTitle'),onTap:()=>context.push('/browse/account/searches')),
                  _MenuTile(icon:Icons.local_offer_outlined,label:context.t('offersTab'),onTap:()=>context.push('/browse/account/offers')),
                  _MenuTile(icon:Icons.description_outlined,label:context.t('connectedContracts'),onTap:()=>context.push('/browse/account/contracts')),
                  _MenuTile(icon:Icons.notifications_none,label:context.t('notificationsTitle'),onTap:()=>context.push('/browse/account/notifications')),
                  _sectionLabel(context,'hubTools'),
                  _MenuTile(icon:Icons.auto_awesome,label:context.t('rentalLawTitle'),onTap:()=>context.push('/browse/account/copilot')),
                  _MenuTile(icon:Icons.verified_outlined,label:context.t('verifyAContract'),onTap:()=>context.push('/browse/account/verify-contract')),
                  if(kDebugMode && const bool.fromEnvironment('AJERNI_DEMO_IDENTITY'))
                    _MenuTile(icon:Icons.badge_outlined,label:context.t('simulatedIdentityTitle'),onTap:()=>context.push('/browse/account/identity')),
                  _MenuTile(icon:Icons.flag_outlined,label:context.t('accountSafety'),onTap:()=>context.push('/browse/account')),
                  _MenuTile(icon:Icons.settings_outlined,label:context.t('settings'),onTap:()=>context.push('/browse/account/settings')),
                ] else ...[
                _MenuTile(icon: Icons.edit_outlined, label: context.t('editProfile'), onTap: () => context.push('/edit-profile')),
                if (user.role == UserRole.tenant || user.role == UserRole.owner) ..._hubTiles(context, user.role == UserRole.owner, ref.read(authControllerProvider.notifier).isConnected),
                _MenuTile(icon: Icons.verified_outlined, label: context.t('verifyAContract'), onTap: () => context.push('/verify-contract')),
                _MenuTile(icon: Icons.settings_outlined, label: context.t('settings'), onTap: () => context.push('/settings')),
                ],
                const SizedBox(height: 10),
                InfoCard(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.language, color: AppColors.green),
                          const SizedBox(width: 14),
                          Text(
                            context.t('language'),
                            style: context.type.cardTitleMedium,
                          ),
                        ],
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedToggle(
                          labels: [
                            context.t('englishLabel'),
                            context.t('arabicLabel'),
                          ],
                          selectedIndex: isAr ? 1 : 0,
                          onChanged: (i) => ref
                              .read(localeControllerProvider.notifier)
                              .setLocale(Locale(i == 1 ? 'ar' : 'en')),
                        ),
                      ),
                    ],
                  ),
                ),
                if (connected != null
                    ? connected.role == 'admin'
                    : user.role == UserRole.admin) ...[
                  const SizedBox(height: 10),
                  _MenuTile(
                    icon: Icons.admin_panel_settings_outlined,
                    label: context.t('adminArea'),
                    onTap: () => context.push(
                      connected == null ? '/admin' : '/browse/account/admin',
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                _MenuTile(
                  icon: Icons.logout,
                  label: context.t('logOut'),
                  color: Theme.of(context).colorScheme.error,
                  onTap: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(dialogContext.t('logOutConfirmTitle')),
                        content: Text(dialogContext.t('logOutConfirmBody')),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: Text(dialogContext.t('cancel')),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Theme.of(
                                dialogContext,
                              ).colorScheme.error,
                              foregroundColor: Theme.of(
                                dialogContext,
                              ).colorScheme.onError,
                            ),
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            child: Text(dialogContext.t('logOut')),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !context.mounted) return;
                    final auth = ref.read(authControllerProvider.notifier);
                    final target = auth.isConnected ? '/welcome' : '/login';
                    ScaffoldMessenger.of(context).clearSnackBars();
                    try {
                      await auth.logOut();
                    } finally {
                      if (context.mounted) context.go(target);
                    }
                  },
                ),
              ],
        ),
      ),
    );
  }
}

Widget _sectionLabel(BuildContext context, String key) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Text(context.t(key), style: context.type.small),
    );

/// Fixture-only fallback account hub when running without a live backend.
List<Widget> _hubTiles(BuildContext context, bool owner, bool connected) {
  return [
    _sectionLabel(context, 'hubActivity'),
    if (owner)
      _MenuTile(icon: Icons.home_work_outlined, label: context.t('myListings'), onTap: () => context.push('/my-listings')),
    _MenuTile(
      icon: Icons.local_offer_outlined,
      label: context.t(owner ? 'hubOffersReceived' : 'hubMyOffers'),
      onTap: () => context.go('/rentals'),
    ),
    _MenuTile(icon: Icons.description_outlined, label: context.t('hubContracts'), onTap: () => context.go('/rentals')),
    _MenuTile(
      icon: Icons.notifications_none,
      label: context.t('hubNotifications'),
      onTap: () => context.go('/notifications'),
    ),
  ];
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  const _MenuTile({required this.icon, required this.label, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        child: InfoCard(
          child: Row(
            children: [
              Icon(icon, color: color ?? (dark ? colors.primary : AppColors.green)),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: context.type.cardTitleMedium.copyWith(color: color))),
              if (color == null)
                DirectionalIcon(
                  Icons.chevron_right,
                  color: dark ? colors.onSurfaceVariant : AppColors.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
