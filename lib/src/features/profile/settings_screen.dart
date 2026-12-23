import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/private_inbox_repository.dart';
import '../auth/connected_account_screen.dart';
import '../notifications/push_settings_card.dart';

/// Awni's Settings screen.
///
/// In connected mode (`connected: true`), every notification toggle reads from
/// and persists to the real backend [PrivateInboxRepository] preferences — no
/// local-only switches pretend to persist server state.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.connected = false});
  final bool connected;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // Fixture-mode local state (used only when widget.connected == false).
  bool _pushNotifications = true;
  bool _notifyOffers = true;
  bool _notifyMessages = true;
  bool _notifyContracts = true;

  // Connected server-persisted preferences state.
  InboxPreferences? _prefs;
  bool _loading = false;
  bool _saving = false;
  bool _failed = false;
  String? _actor;

  @override
  void initState() {
    super.initState();
    if (widget.connected) {
      _actor = ref.read(connectedAccountProvider)?.profile?.id;
      Future.microtask(_loadConnected);
    }
  }

  bool get _sameActor =>
      mounted &&
      ref.read(connectedAccountProvider)?.profile?.id == _actor &&
      _actor != null;

  Future<void> _loadConnected() async {
    if (!_sameActor) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final prefs = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => ref.read(privateInboxRepositoryProvider).getPreferences(),
          );
      if (_sameActor) setState(() => _prefs = prefs);
    } catch (_) {
      if (_sameActor) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveConnected(InboxPreferences next) async {
    if (!_sameActor || _saving) return;
    final previous = _prefs;
    setState(() {
      _prefs = next;
      _saving = true;
      _failed = false;
    });
    try {
      final saved = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => ref.read(privateInboxRepositoryProvider).savePreferences(next),
          );
      if (_sameActor) setState(() => _prefs = saved);
    } catch (_) {
      if (mounted && _sameActor) {
        setState(() {
          _prefs = previous;
          _failed = true;
        });
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(content: Text(context.t('inboxPreferencesFailed'))),
          );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showInfoDialog(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(MaterialLocalizations.of(dialogContext).okButtonLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accent = dark ? colors.primary : AppColors.green;
    final pageBg = dark ? context.surfaces.page : AppColors.sand;

    if (widget.connected) {
      final currentActor = ref.watch(connectedAccountProvider)?.profile?.id;
      if (currentActor == null) {
        return const ConnectedAccountScreen();
      }
      if (currentActor != _actor) {
        _actor = currentActor;
        _prefs = null;
        Future.microtask(_loadConnected);
      }
    }

    final prefs = _prefs;
    final allEnabled =
        prefs != null &&
        (prefs.viewingReminders ||
            prefs.savedSearchAlerts ||
            prefs.paymentDueReminders);

    return Scaffold(
      backgroundColor: pageBg,
      appBar: GlassAppBar(title: context.t('settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          children: [
            if (widget.connected) ...[
              if (_loading || _saving)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(color: accent),
                ),
              if (_failed && prefs == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ErrorState(
                    message: context.t('inboxPreferencesFailed'),
                    onRetry: _loadConnected,
                  ),
                ),
              if (prefs != null) ...[
                InfoCard(
                  child: Row(
                    children: [
                      Icon(Icons.notifications_outlined, color: accent),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t('settingsNotifications'),
                              style: context.type.cardTitleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.t('inboxPreferencesHint'),
                              style: context.type.small,
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: allEnabled,
                        activeTrackColor: accent,
                        onChanged: _saving
                            ? null
                            : (v) => _saveConnected(
                                InboxPreferences(
                                  viewingReminders: v,
                                  savedSearchAlerts: v,
                                  paymentDueReminders: v,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  context.t('settingsNotificationTypes'),
                  style: context.type.sectionHeading,
                ),
                const SizedBox(height: 10),
                InfoCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _NotificationTypeRow(
                        icon: Icons.event_outlined,
                        label: context.t('inboxViewingReminders'),
                        hint: context.t('inbox_viewing_reminder'),
                        value: prefs.viewingReminders,
                        enabled: true,
                        busy: _saving,
                        onChanged: (v) => _saveConnected(
                          InboxPreferences(
                            viewingReminders: v,
                            savedSearchAlerts: prefs.savedSearchAlerts,
                            paymentDueReminders: prefs.paymentDueReminders,
                          ),
                        ),
                      ),
                      const Divider(height: 1, indent: 60),
                      _NotificationTypeRow(
                        icon: Icons.saved_search,
                        label: context.t('inboxSavedSearchAlerts'),
                        hint: context.t('inbox_saved_search_match'),
                        value: prefs.savedSearchAlerts,
                        enabled: true,
                        busy: _saving,
                        onChanged: (v) => _saveConnected(
                          InboxPreferences(
                            viewingReminders: prefs.viewingReminders,
                            savedSearchAlerts: v,
                            paymentDueReminders: prefs.paymentDueReminders,
                          ),
                        ),
                      ),
                      const Divider(height: 1, indent: 60),
                      _NotificationTypeRow(
                        icon: Icons.payments_outlined,
                        label: context.t('inboxPaymentDueReminders'),
                        hint: context.t('inbox_payment_due_reminder'),
                        value: prefs.paymentDueReminders,
                        enabled: true,
                        busy: _saving,
                        onChanged: (v) => _saveConnected(
                          InboxPreferences(
                            viewingReminders: prefs.viewingReminders,
                            savedSearchAlerts: prefs.savedSearchAlerts,
                            paymentDueReminders: v,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ] else ...[
              InfoCard(
                child: Row(
                  children: [
                    Icon(Icons.notifications_outlined, color: accent),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t('settingsNotifications'),
                            style: context.type.cardTitleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.t('settingsNotificationsHint'),
                            style: context.type.small,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _pushNotifications,
                      activeTrackColor: accent,
                      onChanged: (v) => setState(() => _pushNotifications = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                context.t('settingsNotificationTypes'),
                style: context.type.sectionHeading,
              ),
              const SizedBox(height: 10),
              InfoCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _NotificationTypeRow(
                      icon: Icons.local_offer_outlined,
                      label: context.t('settingsNotifyOffers'),
                      hint: context.t('settingsNotifyOffersHint'),
                      value: _notifyOffers,
                      enabled: _pushNotifications,
                      onChanged: (v) => setState(() => _notifyOffers = v),
                    ),
                    const Divider(height: 1, indent: 60),
                    _NotificationTypeRow(
                      icon: Icons.chat_bubble_outline,
                      label: context.t('settingsNotifyMessages'),
                      hint: context.t('settingsNotifyMessagesHint'),
                      value: _notifyMessages,
                      enabled: _pushNotifications,
                      onChanged: (v) => setState(() => _notifyMessages = v),
                    ),
                    const Divider(height: 1, indent: 60),
                    _NotificationTypeRow(
                      icon: Icons.description_outlined,
                      label: context.t('settingsNotifyContracts'),
                      hint: context.t('settingsNotifyContractsHint'),
                      value: _notifyContracts,
                      enabled: _pushNotifications,
                      onChanged: (v) => setState(() => _notifyContracts = v),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              context.t('settingsAppearance'),
              style: context.type.sectionHeading,
            ),
            const SizedBox(height: 10),
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.brightness_6_outlined, color: accent),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t('settingsAppearance'),
                              style: context.type.cardTitleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.t('settingsAppearanceHint'),
                              style: context.type.small,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedToggle(
                      labels: [
                        context.t('themeSystem'),
                        context.t('themeLight'),
                        context.t('themeDark'),
                      ],
                      selectedIndex: switch (ref.watch(themeControllerProvider)) {
                        ThemeMode.system => 0,
                        ThemeMode.light => 1,
                        ThemeMode.dark => 2,
                      },
                      onChanged: (i) => ref
                          .read(themeControllerProvider.notifier)
                          .setThemeMode(
                            const [
                              ThemeMode.system,
                              ThemeMode.light,
                              ThemeMode.dark,
                            ][i],
                          ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.connected) ...[
              const SizedBox(height: 16),
              const PushSettingsCard(),
            ],
            const SizedBox(height: 20),
            Text(
              context.t('settingsAbout'),
              style: context.type.sectionHeading,
            ),
            const SizedBox(height: 10),
            _SettingsTile(
              icon: Icons.help_outline,
              label: context.t('settingsHelp'),
              onTap: () => _showInfoDialog(
                context.t('settingsHelp'),
                context.t('settingsHelpBody'),
              ),
            ),
            _SettingsTile(
              icon: Icons.privacy_tip_outlined,
              label: context.t('settingsPrivacy'),
              onTap: () => _showInfoDialog(
                context.t('settingsPrivacy'),
                context.t('settingsPrivacyBody'),
              ),
            ),
            const SizedBox(height: 10),
            InfoCard(
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: colors.onSurfaceVariant),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      context.t('settingsAppVersion'),
                      style: context.type.cardTitleMedium,
                    ),
                  ),
                  Text('1.0.0', style: context.type.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTypeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final bool value;
  final bool enabled;
  final bool busy;
  final ValueChanged<bool> onChanged;

  const _NotificationTypeRow({
    required this.icon,
    required this.label,
    required this.hint,
    required this.value,
    required this.enabled,
    this.busy = false,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accent = dark ? colors.primary : AppColors.green;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: context.type.body.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(hint, style: context.type.small),
                ],
              ),
            ),
            Switch(
              value: value && enabled,
              activeTrackColor: accent,
              onChanged: enabled && !busy ? onChanged : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SettingsTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
          child: InfoCard(
            child: Row(
              children: [
                Icon(icon, color: dark ? colors.primary : AppColors.green),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(label, style: context.type.cardTitleMedium),
                ),
                DirectionalIcon(
                  Icons.chevron_right,
                  color: dark ? colors.onSurfaceVariant : AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
