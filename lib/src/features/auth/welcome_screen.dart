import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ajerni_logo.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass_surface.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/connected_accounts.dart';

/// First screen the app opens on: the owner's welcome-screen concept — the
/// Amman street photo fills the entire screen, with a scrim fading up from
/// the bottom so the branding and "continue as" role buttons stay legible
/// there. Picking a role hands it to the (separately clean) login screen
/// rather than signing the user in itself.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  /// A smooth, many-stop fade from transparent to the page background,
  /// with the alpha eased rather than ramped linearly — the hand-tuned
  /// equivalent of a long, soft Photoshop gradient instead of the flat
  /// 2-3 stop version, which read as a visible seam.
  LinearGradient _fadeGradient() {
    const start = 0.30;
    const end = 0.86;
    const steps = 12;
    final stops = List<double>.generate(steps + 1, (i) => i / steps);
    final colors = stops.map((s) {
      final t = ((s - start) / (end - start)).clamp(0.0, 1.0);
      final eased = Curves.easeInOutCubic.transform(t);
      return AppColors.card.withValues(alpha: eased);
    }).toList();
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: stops,
      colors: colors,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Someone already signed in goes straight to Home without seeing this page.
    if (ref.watch(sessionRestoreProvider).isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.card,
        body: Center(child: AjerniLogo(width: 96)),
      );
    }
    final locale = ref.watch(localeControllerProvider);
    final isAr = locale.languageCode == 'ar';

    return Scaffold(
      backgroundColor: AppColors.card,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/welcome_townhouse.jpg',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          // Scrim fading up from the bottom so the branding/buttons panel
          // reads clearly over the photo, which now fills the whole screen.
          // Many stops on an eased curve (not a 3-stop linear ramp) so the
          // transition reads as a soft dissolve rather than a visible band.
          DecoratedBox(decoration: BoxDecoration(gradient: _fadeGradient())),
          // A faint top scrim keeps the status bar legible against bright sky.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.14],
                colors: [Color(0x33000000), Colors.transparent],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // In Arabic the logo lands on the dark stone building, so
                      // it gets the same frosted backing as the language switch.
                      GlassSurface(
                        radius: 18,
                        tint: Colors.white,
                        tintOpacity: 0.78,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: AjerniLogo(width: 78, color: AppColors.green),
                      ),
                      GlassSurface(
                        radius: 999,
                        tint: Colors.white,
                        tintOpacity: 0.92,
                        padding: EdgeInsets.zero,
                        child: Material(
                          color: Colors.transparent,
                          child: Semantics(
                            button: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => ref.read(localeControllerProvider.notifier).toggle(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.language, color: AppColors.green, size: 18),
                                    const SizedBox(width: 6),
                                    // Names the other language, so it needs that
                                    // language's typeface, not the current one.
                                    Text(
                                      isAr ? 'English' : 'العربية',
                                      locale: Locale(isAr ? 'en' : 'ar'),
                                      style: TextStyle(
                                        fontFamily: isAr ? AppFonts.latin : AppFonts.arabic,
                                        color: AppColors.textMain,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Sits at the bottom; scrolls when large text needs the room.
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SingleChildScrollView(
                      reverse: true,
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.screenPadding,
                    0,
                    AppDimens.screenPadding,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t('welcomeHeadlineLine1'),
                        style: context.type.hero.copyWith(fontSize: 32, height: isAr ? 1.5 : 1.12),
                      ),
                      SizedBox(height: isAr ? 4 : 0),
                      Text(
                        context.t('welcomeHeadlineLine2'),
                        style: context.type.hero.copyWith(fontSize: 32, height: isAr ? 1.5 : 1.12, color: AppColors.green),
                      ),
                      const SizedBox(height: 10),
                      Text(context.t('welcomeTagline'), style: context.type.heroSubtitle),
                      const SizedBox(height: 26),
                      PrimaryButton(
                        label: context.t('continueAsTenant'),
                        onPressed: () => context.push('/login', extra: UserRole.tenant),
                      ),
                      const SizedBox(height: 10),
                      SecondaryButton(
                        label: context.t('continueAsOwner'),
                        onPressed: () => context.push('/login', extra: UserRole.owner),
                      ),
                      if (ref.watch(connectedAccountsEnabledProvider))
                        Center(
                          child: TextLinkButton(
                            label: context.t('browseAsGuest'),
                            color: AppColors.green,
                            onPressed: () {
                              ref.read(guestBrowsingProvider.notifier).state = true;
                              context.go('/home');
                            },
                          ),
                        ),
                    ],
                  ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
