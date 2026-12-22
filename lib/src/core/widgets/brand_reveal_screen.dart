import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../../features/auth/connected_account_screen.dart';
import 'ajerni_logo.dart';

/// The brand-reveal moment shown right after signing in: the mark scales
/// in with a soft overshoot, a light sweeps once across it, and a welcome
/// line fades in underneath — then it hands off to Home (or Staff Workspace
/// for server-verified staff accounts) on its own.
/// Deliberately a one-shot entrance (not a looping loader): this is the
/// "wow" beat, [LogoLoader] is the quiet one used elsewhere.
class BrandRevealScreen extends ConsumerStatefulWidget {
  const BrandRevealScreen({super.key});

  @override
  ConsumerState<BrandRevealScreen> createState() => _BrandRevealScreenState();
}

class _BrandRevealScreenState extends ConsumerState<BrandRevealScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;
  late final Animation<double> _shimmer;
  late final Animation<double> _glow;
  late final Animation<double> _captionFade;
  late final Animation<Offset> _captionSlide;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

    _scale = Tween(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack)),
    );
    _fade = CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.3, curve: Curves.easeOut));
    _shimmer = CurvedAnimation(parent: _controller, curve: const Interval(0.3, 0.75, curve: Curves.easeInOut));
    _glow = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 45),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.45), weight: 55),
    ]).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.1, 0.7, curve: Curves.easeInOut)));
    _captionFade = CurvedAnimation(parent: _controller, curve: const Interval(0.55, 0.9, curve: Curves.easeOut));
    _captionSlide = Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.55, 0.9, curve: Curves.easeOutCubic)),
    );

    _controller.forward();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _navTimer = Timer(const Duration(milliseconds: 450), () {
          if (!mounted) return;
          final role = ref.read(connectedAccountProvider)?.profile?.role;
          context.go(role == 'admin' ? '/browse/account/admin' : '/home');
        });
      }
    });
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.card,
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: _fade.value,
                  child: Transform.scale(
                    scale: _scale.value,
                    child: SizedBox(
                      width: 168,
                      height: 168,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  AppColors.green.withValues(alpha: 0.22 * _glow.value),
                                  AppColors.green.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                          ShaderMask(
                            blendMode: BlendMode.srcATop,
                            shaderCallback: (bounds) {
                              final x = _shimmer.value;
                              return LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: const [Colors.transparent, Colors.white, Colors.transparent],
                                stops: [
                                  (x - 0.35).clamp(0.0, 1.0),
                                  x.clamp(0.0, 1.0),
                                  (x + 0.35).clamp(0.0, 1.0),
                                ],
                              ).createShader(bounds);
                            },
                            child: const AjerniLogo(width: 148),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SlideTransition(
                  position: _captionSlide,
                  child: FadeTransition(
                    opacity: _captionFade,
                    child: Text(
                      context.t('welcomeBackCaption'),
                      style: context.type.body.copyWith(color: AppColors.textMuted, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
