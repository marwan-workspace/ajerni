import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_dimens.dart';
import '../theme/app_theme.dart';

/// Awni's glass card with theme-aware contrast and a Material ink layer.
/// Lists sit on a solid background and do not need a blur pass.
class ConnectedSurface extends StatelessWidget {
  const ConnectedSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: AppDimens.cardRadiusLarge,
    tint: context.surfaces.card,
    tintOpacity: Theme.of(context).brightness == Brightness.dark ? .95 : .75,
    borderColor: context.surfaces.borderSubtle,
    blurSigma: 0,
    shadow: const [],
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// Apple-style "liquid glass" material: a blurred, translucent surface with
/// a soft light rim and depth shadow. Used for every card, nav bar and
/// floating control in the app so chrome reads as frosted glass over
/// whatever scrolls behind it.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color tint;
  final double tintOpacity;
  final double blurSigma;
  final EdgeInsetsGeometry? padding;
  final bool showRim;
  final List<BoxShadow>? shadow;
  final Color? borderColor;

  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 24,
    this.tint = Colors.white,
    this.tintOpacity = 0.55,
    this.blurSigma = 24,
    this.padding,
    this.showRim = true,
    this.shadow,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tint.withValues(alpha: (tintOpacity + 0.14).clamp(0, 1)),
                tint.withValues(alpha: tintOpacity),
              ],
            ),
            border: borderColor != null
                ? Border.all(color: borderColor!, width: 1.2)
                : showRim
                    ? Border.all(
                        color: Colors.white.withValues(alpha: dark ? 0.14 : 0.55),
                        width: 1.2,
                      )
                    : null,
            boxShadow: shadow ??
                [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 6, offset: const Offset(0, 2)),
                  BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 32, offset: const Offset(0, 14)),
                ],
          ),
          child: showRim
              ? Stack(
                  children: [
                    child,
                    Positioned(
                      left: radius * 0.4,
                      right: radius * 0.4,
                      top: 0,
                      child: Container(
                        height: 1,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(1),
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(alpha: dark ? 0.2 : 0.85),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : child,
        ),
      ),
    );
  }
}

/// A round glass button/icon chip — the liquid-glass equivalent of a flat
/// icon button (back arrows, bell, favorite heart, close).
class GlassCircle extends StatelessWidget {
  final Widget child;
  final double size;
  final VoidCallback? onTap;
  final Color tint;
  final double tintOpacity;

  const GlassCircle({
    super.key,
    required this.child,
    this.size = 48,
    this.onTap,
    this.tint = Colors.white,
    this.tintOpacity = 0.30,
  });

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Material(
          color: tint.withValues(alpha: tintOpacity),
          shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.4), width: 1)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: size, height: size, child: Center(child: child)),
          ),
        ),
      ),
    );
  }
}
