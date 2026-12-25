import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/members_only.dart';
import '../../core/widgets/person_avatar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/models/app_user.dart';
import '../rentals/rentals_screen.dart' show rentalsTabProvider;

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isGuestProvider)) return const _GuestProfile();
    final user = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.sand,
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
                      PersonAvatar(id: user.id, name: user.name, picture: user.picture, radius: 26),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.name.isEmpty ? context.t('roleTenant') : user.name, style: context.type.cardTitle),
                            if (user.phone.isNotEmpty) LtrText(user.phone, style: context.type.small),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (user.role == UserRole.tenant || user.role == UserRole.owner) ...[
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
                _MenuTile(icon: Icons.edit_outlined, label: context.t('editProfile'), onTap: () => context.push('/edit-profile')),
                if (user.role == UserRole.tenant || user.role == UserRole.owner) ..._hubTiles(context, ref, user.role == UserRole.owner, ref.read(authControllerProvider.notifier).isConnected),
                _MenuTile(icon: Icons.verified_outlined, label: context.t('verifyAContract'), onTap: () => context.push('/verify-contract')),
                _MenuTile(icon: Icons.settings_outlined, label: context.t('settings'), onTap: () => context.push('/settings')),
                const SizedBox(height: 10),
                const _LanguageCard(),
                if (user.role == UserRole.admin) ...[
                  const SizedBox(height: 10),
                  _MenuTile(icon: Icons.admin_panel_settings_outlined, label: context.t('adminArea'), onTap: () => context.push('/admin')),
                ],
                const SizedBox(height: 20),
                _MenuTile(
                  icon: Icons.logout,
                  label: context.t('logOut'),
                  color: AppColors.error,
                  onTap: () async {
                    final leave = await confirmAction(
                      context,
                      title: context.t('logOut'),
                      body: context.t('logOutConfirm'),
                      destructive: true,
                    );
                    if (!leave || !context.mounted) return;
                    ScaffoldMessenger.of(context).clearSnackBars();
                    ref.read(authControllerProvider.notifier).logOut();
                    context.go(ref.read(authControllerProvider.notifier).isConnected ? '/welcome' : '/login');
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

/// Marwan's account hub, split by who is using it: tenants see their saved
/// items and requests, owners see their listings and what tenants sent them.
List<Widget> _hubTiles(BuildContext context, WidgetRef ref, bool owner, bool connected) {
  void openRentals(int tab) {
    ref.read(rentalsTabProvider.notifier).state = tab;
    context.go('/rentals');
  }

  return [
    _sectionLabel(context, 'hubActivity'),
    if (owner)
      _MenuTile(icon: Icons.home_work_outlined, label: context.t('myListings'), onTap: () => context.push('/my-listings'))
    else ...[
      _MenuTile(icon: Icons.bookmark_border, label: context.t('savedListings'), onTap: () => context.push('/saved-listings')),
      _MenuTile(icon: Icons.saved_search, label: context.t('savedSearches'), onTap: () => context.push('/saved-searches')),
    ],
    _MenuTile(
      icon: Icons.local_offer_outlined,
      label: context.t(owner ? 'hubOffersReceived' : 'hubMyOffers'),
      onTap: () => openRentals(1),
    ),
    _MenuTile(icon: Icons.description_outlined, label: context.t('hubContracts'), onTap: () => openRentals(0)),
    _MenuTile(
      icon: Icons.notifications_none,
      label: context.t('hubNotifications'),
      onTap: () => connected ? context.push('/inbox') : context.go('/notifications'),
    ),
    _sectionLabel(context, 'hubTools'),
    _MenuTile(icon: Icons.auto_awesome, label: context.t('hubRentalLaw'), onTap: () => context.push('/copilot')),
    _sectionLabel(context, 'hubTrust'),
    _MenuTile(icon: Icons.badge_outlined, label: context.t('demoIdentityTitle'), onTap: () => context.push('/identity')),
    if (owner)
      _MenuTile(icon: Icons.apartment_outlined, label: context.t('hubOwnershipVerification'), onTap: () => context.push('/ownership')),
    _MenuTile(icon: Icons.flag_outlined, label: context.t('hubReports'), onTap: () => context.push('/reports')),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        child: InfoCard(
          child: Row(
            children: [
              Icon(icon, color: color ?? AppColors.green),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: context.type.cardTitleMedium.copyWith(color: color))),
              if (color == null) const DirectionalIcon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageCard extends ConsumerWidget {
  const _LanguageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    return InfoCard(
      child: Row(
        children: [
          const Icon(Icons.language, color: AppColors.green),
          const SizedBox(width: 14),
          Expanded(
            child: SpacedLine(
              children: [
                Text(context.t('language'), style: context.type.cardTitleMedium),
                SegmentedToggle(
                  labels: [context.t('englishLabel'), context.t('arabicLabel')],
                  selectedIndex: isAr ? 1 : 0,
                  onChanged: (i) => ref.read(localeControllerProvider.notifier).setLocale(Locale(i == 1 ? 'ar' : 'en')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Profile for someone looking around without an account.
class _GuestProfile extends ConsumerWidget {
  const _GuestProfile();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: AppColors.sand,
    body: SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 24, AppDimens.screenPadding, 140),
        children: [
          Text(context.t('profileTitle'), style: context.type.sectionHeading),
          const SizedBox(height: 18),
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('guestTitle'), style: context.type.cardTitle),
                const SizedBox(height: 4),
                Text(context.t('guestProfile'), style: context.type.small),
                const SizedBox(height: 16),
                PrimaryButton(label: context.t('logInButton'), onPressed: () => askGuestToLogIn(context, ref)),
                const SizedBox(height: 10),
                SecondaryButton(label: context.t('signUpLink'), onPressed: () => context.push('/signup')),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const _LanguageCard(),
          const SizedBox(height: 10),
          _MenuTile(icon: Icons.help_outline, label: context.t('settingsHelp'), onTap: () => context.push('/help')),
          _MenuTile(
            icon: Icons.privacy_tip_outlined,
            label: context.t('settingsPrivacy'),
            onTap: () => context.push('/privacy'),
          ),
        ],
      ),
    ),
  );
}
