import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/notifications/push_notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';

/// One switch for notifications on this phone, with a line that says what is
/// really going on. Turning it on is what asks the phone for permission.
class PushSettingsCard extends ConsumerWidget {
  const PushSettingsCard({super.key});

  static String _status(PushNotificationState push) => switch (push.availability) {
    PushAvailability.unconfigured => 'unconfigured',
    PushAvailability.unavailable => 'unavailable',
    PushAvailability.permissionDenied => 'blocked',
    _ when !push.enabledByUser => 'off',
    PushAvailability.initializing || PushAvailability.permissionNeeded => 'off',
    PushAvailability.ready => switch (push.registration) {
      PushRegistrationStatus.registered => 'on',
      PushRegistrationStatus.failed => 'failed',
      PushRegistrationStatus.idle || PushRegistrationStatus.backendPending => 'waiting',
    },
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final push = ref.watch(pushNotificationControllerProvider);
    final status = _status(push);
    final usable = status != 'unconfigured' && status != 'unavailable';
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_outlined, color: AppColors.green),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('pushTitle'), style: context.type.cardTitleMedium),
                    const SizedBox(height: 2),
                    Text(context.t('pushStatus_$status'), style: context.type.small),
                    if (usable) Text(context.t('pushPrivacy'), style: context.type.small),
                  ],
                ),
              ),
              if (usable)
                Switch(
                  value: push.enabledByUser && push.availability == PushAvailability.ready,
                  activeTrackColor: AppColors.green,
                  onChanged: ref.read(pushNotificationControllerProvider.notifier).setEnabledByUser,
                ),
            ],
          ),
          if (status == 'blocked')
            TextLinkButton(label: context.t('pushOpenSettings'), onPressed: Geolocator.openAppSettings),
        ],
      ),
    );
  }
}
