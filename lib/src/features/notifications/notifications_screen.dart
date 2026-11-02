import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/notifications_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language, matching the green hero header used by the
/// other tab roots.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final notifications = ref.watch(notificationsControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Column(
        children: [
          Container(
            color: AppColors.card,
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 12, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(context.t('notificationsTitle'), style: context.type.hero.copyWith(fontSize: 26)),
                      TextButton(
                        onPressed: () => ref.read(notificationsControllerProvider.notifier).markAllRead(),
                        child: Text(context.t('markAllRead'), style: context.type.small.copyWith(color: AppColors.rustText, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
          Expanded(
            child: notifications.isEmpty
                ? EmptyState(icon: Icons.notifications_none, title: context.t('noNotifications'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 140),
                    itemCount: notifications.length,
                    separatorBuilder: (context, i) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final n = notifications[i];
                      return InkWell(
                        onTap: () => ref.read(notificationsControllerProvider.notifier).markRead(n.id),
                        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
                        child: InfoCard(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!n.read)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.badgeDot, shape: BoxShape.circle)),
                                ),
                              if (!n.read) const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(n.title(isAr), style: context.type.cardTitleMedium),
                                    const SizedBox(height: 4),
                                    Text(n.body(isAr), style: context.type.small),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
