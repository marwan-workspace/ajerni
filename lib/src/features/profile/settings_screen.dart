import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_inbox.dart';
import '../notifications/push_settings_card.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. Connected accounts change their real in-app
/// alert choices here; in mock mode the toggles are local UI state.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _pushNotifications = true;
  bool _notifyOffers = true;
  bool _notifyMessages = true;
  bool _notifyContracts = true;

  InboxPreferences? _preferences;
  bool _saving = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(authControllerProvider.notifier).isConnected) _loadPreferences();
  }

  Future<InboxPreferences> _inbox(Future<InboxPreferences> Function(PrivateInboxRepository inbox) action) => ref
      .read(authControllerProvider.notifier)
      .authenticated((account) => action(PrivateInboxRepository(account)));

  Future<void> _loadPreferences() async {
    setState(() => _failed = false);
    try {
      final loaded = await _inbox((inbox) => inbox.getPreferences());
      if (mounted) setState(() => _preferences = loaded);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _savePreferences(InboxPreferences next) async {
    final previous = _preferences;
    setState(() {
      _preferences = next;
      _saving = true;
    });
    try {
      final saved = await _inbox((inbox) => inbox.savePreferences(next));
      if (mounted) setState(() => _preferences = saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _preferences = previous);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('inboxPreferencesFailed'))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<Widget> _connectedAlerts(BuildContext context) {
    final preferences = _preferences;
    if (preferences == null) {
      return [
        if (_failed)
          ErrorState(message: context.t('inboxPreferencesFailed'), onRetry: _loadPreferences)
        else
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
      ];
    }
    Widget row(IconData icon, String label, bool value, InboxPreferences Function(bool value) change) =>
        _NotificationTypeRow(
          icon: icon,
          label: context.t(label),
          value: value,
          enabled: true,
          onChanged: _saving ? null : (v) => _savePreferences(change(v)),
        );
    return [
      Text(context.t('settingsNotificationTypes'), style: context.type.sectionHeading),
      const SizedBox(height: 4),
      Text(context.t('inboxPreferencesHint'), style: context.type.small),
      const SizedBox(height: 10),
      InfoCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            row(Icons.event_outlined, 'inboxViewingReminders', preferences.viewingReminders,
                (v) => preferences.copyWith(viewingReminders: v)),
            const Divider(height: 1, indent: 60),
            row(Icons.saved_search_outlined, 'inboxSavedSearchAlerts', preferences.savedSearchAlerts,
                (v) => preferences.copyWith(savedSearchAlerts: v)),
            const Divider(height: 1, indent: 60),
            row(Icons.payments_outlined, 'inboxPaymentDueReminders', preferences.paymentDueReminders,
                (v) => preferences.copyWith(paymentDueReminders: v)),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          children: [
            if (ref.read(authControllerProvider.notifier).isConnected)
              ...[const PushSettingsCard(), const SizedBox(height: 20), ..._connectedAlerts(context)]
            else ...[
              InfoCard(
                child: Row(
                  children: [
                    const Icon(Icons.notifications_outlined, color: AppColors.green),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('settingsNotifications'), style: context.type.cardTitleMedium),
                          const SizedBox(height: 2),
                          Text(context.t('settingsNotificationsHint'), style: context.type.small),
                        ],
                      ),
                    ),
                    Switch(
                      value: _pushNotifications,
                      activeTrackColor: AppColors.green,
                      onChanged: (v) => setState(() => _pushNotifications = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(context.t('settingsNotificationTypes'), style: context.type.sectionHeading),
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
            Text(context.t('settingsAbout'), style: context.type.sectionHeading),
            const SizedBox(height: 10),
            _SettingsTile(
              icon: Icons.help_outline,
              label: context.t('settingsHelp'),
              onTap: () => context.push('/help'),
            ),
            _SettingsTile(
              icon: Icons.privacy_tip_outlined,
              label: context.t('settingsPrivacy'),
              onTap: () => context.push('/privacy'),
            ),
            const SizedBox(height: 10),
            InfoCard(
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: AppColors.textMuted),
                  const SizedBox(width: 14),
                  Expanded(child: Text(context.t('settingsAppVersion'), style: context.type.cardTitleMedium)),
                  Text('0.1.0 (MVP)', style: context.type.small),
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
  final String? hint;
  final bool value;
  final bool enabled;
  final ValueChanged<bool>? onChanged;

  const _NotificationTypeRow({
    required this.icon,
    required this.label,
    this.hint,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: AppColors.green, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.type.body.copyWith(fontWeight: FontWeight.w600)),
                  if (hint != null) ...[
                    const SizedBox(height: 2),
                    Text(hint!, style: context.type.small),
                  ],
                ],
              ),
            ),
            Switch(
              value: value && enabled,
              activeTrackColor: AppColors.green,
              onChanged: enabled ? onChanged : null,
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
  const _SettingsTile({required this.icon, required this.label, required this.onTap});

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
              Icon(icon, color: AppColors.green),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: context.type.cardTitleMedium)),
              const DirectionalIcon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
