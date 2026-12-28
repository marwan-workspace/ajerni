import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// The rounded surface behind every card, bar and floating control. On a plain
/// page it is a clean solid card with a fine edge; with [blurSigma] set it is
/// frosted glass over the photo or the content scrolling behind it.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color tint;
  final double tintOpacity;
  /// Blur is costly to draw, so only set it over photos or scrolling content;
  /// on a plain page it changes nothing.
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
    this.blurSigma = 0,
    this.padding,
    this.showRim = true,
    this.shadow,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final blurred = blurSigma > 0;
    final fill = tint.withValues(alpha: tintOpacity);
    final edge = borderColor ?? (blurred ? Colors.white.withValues(alpha: 0.55) : AppColors.border);
    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        // Solid without blur: a see-through fill lets the shadow underneath
        // show, which turned white cards a muddy grey.
        color: blurred ? fill : Color.alphaBlend(fill, AppColors.card),
        border: borderColor != null || showRim ? Border.all(color: edge, width: 1.2) : null,
      ),
      // Lets taps inside the card draw their ripple on top of the fill.
      child: Material(type: MaterialType.transparency, child: child),
    );
    // The shadow sits outside the clip, which would otherwise cut it off.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow ??
            [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: blurred
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: surface,
              )
            : surface,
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
    final button = Material(
      color: tint.withValues(alpha: tintOpacity),
      shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.4), width: 1)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Center(child: child)),
      ),
    );
    return ClipOval(
      child: tintOpacity == 1
          ? button
          : BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: button),
    );
  }
}
