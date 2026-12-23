import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/notifications/push_notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';

/// Displays truthful device push notification status, privacy disclosure, and
/// permission/opt-in controls without breaking when push is unconfigured.
class PushSettingsCard extends ConsumerWidget {
  const PushSettingsCard({super.key, this.openAppSettings});

  final Future<bool> Function()? openAppSettings;

  String _statusKey(PushNotificationState state) {
    if (!state.enabledByUser) return 'pushStatusDisabledByUser';
    return switch (state.availability) {
      PushAvailability.unconfigured => 'pushStatusUnconfigured',
      PushAvailability.unavailable => 'pushStatusUnavailable',
      PushAvailability.initializing => 'pushStatusPermissionNeeded',
      PushAvailability.permissionNeeded => 'pushStatusPermissionNeeded',
      PushAvailability.permissionDenied => 'pushStatusPermissionDenied',
      PushAvailability.ready => switch (state.registration) {
        PushRegistrationStatus.registered => 'pushStatusReadyRegistered',
        PushRegistrationStatus.backendPending =>
          'pushStatusReadyBackendPending',
        PushRegistrationStatus.failed => 'pushStatusReadyFailed',
        PushRegistrationStatus.idle => 'pushStatusReadyBackendPending',
      },
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final push = ref.watch(pushNotificationControllerProvider);
    final controller = ref.read(pushNotificationControllerProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accent = dark ? colors.primary : AppColors.green;
    final configurable =
        push.availability != PushAvailability.unconfigured &&
        push.availability != PushAvailability.unavailable;

    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                push.availability == PushAvailability.ready &&
                        push.enabledByUser
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_paused_outlined,
                color: accent,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  context.t('pushSettingsTitle'),
                  style: context.type.cardTitleMedium,
                ),
              ),
              if (configurable)
                Switch(
                  key: const ValueKey('push-device-toggle'),
                  value:
                      push.enabledByUser &&
                      push.availability == PushAvailability.ready,
                  activeTrackColor: accent,
                  onChanged: (value) =>
                      unawaited(controller.setEnabledByUser(value)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.t(_statusKey(push)),
            style: context.type.small,
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.lock_outline,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.t('pushSettingsPrivacyNote'),
                  style: context.type.small,
                ),
              ),
            ],
          ),
          if (push.availability == PushAvailability.permissionNeeded) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('push-enable-button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () =>
                  unawaited(controller.requestPermissionAndRegister()),
              icon: const Icon(Icons.notifications_outlined),
              label: Text(context.t('pushEnableAction')),
            ),
          ],
          if (push.availability == PushAvailability.permissionDenied) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('push-open-settings-button'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => unawaited(
                (openAppSettings ?? Geolocator.openAppSettings)(),
              ),
              icon: const Icon(Icons.settings_outlined),
              label: Text(context.t('pushOpenSystemSettings')),
            ),
          ],
        ],
      ),
    );
  }
}
