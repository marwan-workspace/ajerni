import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';
import '../theme/app_colors.dart';
import 'buttons.dart';
import 'common_widgets.dart';

/// Opens Log in for someone looking around without an account. Returns true
/// when it did, so the private action stops there; logging in comes back to
/// the same page.
bool askGuestToLogIn(BuildContext context, WidgetRef ref) {
  if (!ref.read(isGuestProvider)) return false;
  context.push('/login');
  return true;
}

/// A tab that needs an account: visitors see why, and a way in.
class MembersOnly extends ConsumerWidget {
  const MembersOnly({super.key, required this.icon, required this.reason, required this.child});

  final IconData icon;

  /// Text key for what logging in gives them here.
  final String reason;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isGuestProvider)) return child;
    return Scaffold(
      backgroundColor: AppColors.sand,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: EmptyState(
              icon: icon,
              title: context.t('guestTitle'),
              body: context.t(reason),
              action: PrimaryButton(
                label: context.t('logInButton'),
                expand: false,
                onPressed: () => askGuestToLogIn(context, ref),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
