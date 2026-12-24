import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';

const helpTopics = {
  'offer': Icons.local_offer_outlined,
  'viewing': Icons.event_outlined,
  'signing': Icons.draw_outlined,
  'qr': Icons.qr_code_scanner,
  'rent': Icons.payments_outlined,
  'owner': Icons.home_work_outlined,
  'report': Icons.flag_outlined,
};

const privacyTopics = {
  'details': Icons.person_outline,
  'chats': Icons.chat_bubble_outline,
  'contracts': Icons.description_outlined,
  'location': Icons.location_on_outlined,
  'camera': Icons.photo_camera_outlined,
  'copilot': Icons.auto_awesome,
  'device': Icons.smartphone_outlined,
  'delete': Icons.delete_outline,
};

/// Questions about using the app, each opening to a short answer.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) => _TopicsPage(
    title: context.t('settingsHelp'),
    intro: context.t('helpIntro'),
    children: [
      for (final MapEntry(key: topic, value: icon) in helpTopics.entries)
        ExpandableCard(
          icon: icon,
          title: context.t('help_$topic'),
          children: [
            Text(context.t('helpBody_$topic'), style: context.type.body),
            if (topic == 'qr') ...[
              const SizedBox(height: 14),
              SecondaryButton(
                label: context.t('verifyAContract'),
                onPressed: () => context.push('/verify-contract'),
              ),
            ],
          ],
        ),
    ],
  );
}

/// What the app keeps and who sees it. Keep this in step with the code: every
/// line describes something the app or backend really does.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => _TopicsPage(
    title: context.t('settingsPrivacy'),
    intro: context.t('privacyIntro'),
    children: [
      for (final MapEntry(key: topic, value: icon) in privacyTopics.entries)
        ExpandableCard(
          icon: icon,
          title: context.t('privacy_$topic'),
          children: [Text(context.t('privacyBody_$topic'), style: context.type.body)],
        ),
    ],
  );
}

class _TopicsPage extends StatelessWidget {
  final String title;
  final String intro;
  final List<Widget> children;
  const _TopicsPage({required this.title, required this.intro, required this.children});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.sand,
    appBar: GlassAppBar(title: title),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppDimens.screenPadding),
        children: [
          Text(intro, style: context.type.bodyMuted),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    ),
  );
}
