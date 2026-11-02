import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. Notification toggle is local UI state only —
/// there is no notification backend to wire it to yet (handoff section 2).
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

  void _placeholderNotice(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
            const SizedBox(height: 20),
            Text(context.t('settingsAbout'), style: context.type.sectionHeading),
            const SizedBox(height: 10),
            _SettingsTile(
              icon: Icons.help_outline,
              label: context.t('settingsHelp'),
              onTap: () => _placeholderNotice(context.t('settingsHelpPlaceholder')),
            ),
            _SettingsTile(
              icon: Icons.privacy_tip_outlined,
              label: context.t('settingsPrivacy'),
              onTap: () => _placeholderNotice(context.t('settingsPrivacyPlaceholder')),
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
  final String hint;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _NotificationTypeRow({
    required this.icon,
    required this.label,
    required this.hint,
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
                  const SizedBox(height: 2),
                  Text(hint, style: context.type.small),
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
