import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The official Ajerni mark — the flowing "اجرني / AJERNI" wordmark, in
/// deep green, as a vector (assets/images/ajerni_logo_new.svg) so it stays
/// crisp at any size and can be used as the basis for the brand-reveal
/// animation. [glow] adds a soft halo for extra contrast on busy/dark
/// backgrounds.
class AjerniLogo extends StatelessWidget {
  final double width;
  final bool card;
  final double cardRadius;
  final EdgeInsetsGeometry cardPadding;
  final bool glow;
  final Color? color;

  const AjerniLogo({
    super.key,
    this.width = 120,
    this.card = false,
    this.cardRadius = 20,
    this.cardPadding = const EdgeInsets.all(12),
    this.glow = false,
    this.color,
  });

  // The logo's native viewBox (0 0 980 580).
  static const double _aspect = 980 / 580;

  @override
  Widget build(BuildContext context) {
    final image = SizedBox(
      width: width,
      height: width / _aspect,
      child: SvgPicture.asset(
        'assets/images/ajerni_logo_new.svg',
        fit: BoxFit.contain,
        colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
      ),
    );
    if (card) {
      return Container(
        padding: cardPadding,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(cardRadius),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        ),
        child: image,
      );
    }
    if (!glow) return image;
    // A soft, light, circular glow sized to the crest's round artwork —
    // not a BoxShadow, which draws behind the image's rectangular bounds
    // and reads as a dark stretched halo around a round mark.
    return SizedBox(
      width: width,
      height: width / _aspect,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: width * 0.88,
            height: width * 0.88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0)],
              ),
            ),
          ),
          image,
        ],
      ),
    );
  }
}
