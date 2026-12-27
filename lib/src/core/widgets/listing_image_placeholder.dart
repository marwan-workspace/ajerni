import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Stand-in for listing photography until real photos exist: an editorial
/// skyline illustration (soft sky gradient, glow, layered gradient arches
/// with real shadow, a glass highlight sweep and a diamond ground line) —
/// built to read as a deliberate brand illustration, not a flat color-block
/// placeholder.
class ListingImagePlaceholder extends StatelessWidget {
  final int variant;
  final double? height;
  final BorderRadius? borderRadius;

  /// Real photo asset path (e.g. 'assets/images/listings/l1.jpg'). When set
  /// and the asset loads, it is shown instead of the painted illustration;
  /// if it fails to load (file not dropped in yet), the illustration is
  /// used as a silent fallback so the app never shows a broken-image icon.
  final String? photoAsset;

  /// Network URL for a backend-served listing photo. Takes precedence over
  /// [photoAsset] when present; shows the painted illustration while loading
  /// and falls back to [photoAsset] or the illustration on error.
  final String? photoUrl;

  const ListingImagePlaceholder({
    super.key,
    this.variant = 0,
    this.height,
    this.borderRadius,
    this.photoAsset,
    this.photoUrl,
  });

  // Cool neutral skies with a green + charcoal arch family — replaces the
  // earlier warm tan/rust illustration palette (owner feedback: "brownish
  // orange and cheap colors") with something that reads as premium/modern.
  static const List<_Palette> _palettes = [
    _Palette(
      sky: [Color(0xFFF6F5F0), Color(0xFFEAE8E0)],
      glow: Color(0xFFDCE6D9),
      arches: [AppColors.green, AppColors.greenDeep, Color(0xFF3A3A36)],
    ),
    _Palette(
      sky: [Color(0xFFF3F4F0), Color(0xFFE6E8E0)],
      glow: Color(0xFFD3E0DB),
      arches: [AppColors.greenDeep, AppColors.greenSoft, AppColors.green],
    ),
    _Palette(
      sky: [Color(0xFFF5F3EC), Color(0xFFE8E5DB)],
      glow: Color(0xFFDBE2D7),
      arches: [Color(0xFF3A3A36), AppColors.green, AppColors.greenDeep],
    ),
    _Palette(
      sky: [Color(0xFFF2F4EE), Color(0xFFE4E7DE)],
      glow: Color(0xFFD5E2D9),
      arches: [AppColors.greenSoft, AppColors.greenDeep, Color(0xFF3A3A36)],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final illustration = _buildIllustration();
    // Decode no larger than the screen needs; photos can be far bigger.
    final cacheWidth = (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round();
    final hasNetwork = photoUrl != null && photoUrl!.isNotEmpty;
    if (!hasNetwork && photoAsset == null) return illustration;

    Widget assetOrIllustration() {
      if (photoAsset == null) return illustration;
      final photo = Image.asset(
        photoAsset!,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        errorBuilder: (context, error, stackTrace) => illustration,
      );
      if ((height ?? 0) < 80) return photo;
      // A bundled picture is never this home's own, so it says so.
      return Stack(
        fit: StackFit.expand,
        children: [photo, const PositionedDirectional(bottom: 10, start: 10, child: _SampleLabel())],
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: borderRadius ?? BorderRadius.zero,
        child: hasNetwork && photoUrl!.startsWith('data:')
            // A private cover arrives with the API answer, not as a public address.
            ? Image.memory(
                UriData.parse(photoUrl!).contentAsBytes(),
                fit: BoxFit.cover,
                cacheWidth: cacheWidth,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) => assetOrIllustration(),
              )
            : hasNetwork
            ? Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                cacheWidth: cacheWidth,
                loadingBuilder: (context, child, loadingProgress) => loadingProgress == null ? child : illustration,
                errorBuilder: (context, error, stackTrace) => assetOrIllustration(),
              )
            : assetOrIllustration(),
      ),
    );
  }

  Widget _buildIllustration() {
    final palette = _palettes[variant % _palettes.length];
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: borderRadius ?? BorderRadius.zero,
        child: CustomPaint(painter: _SkylinePainter(palette, variant), child: const SizedBox.expand()),
      ),
    );
  }
}

class _SampleLabel extends StatelessWidget {
  const _SampleLabel();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(999)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      child: Text(
        context.t('samplePhoto'),
        style: context.type.chip.copyWith(color: Colors.white, fontSize: 11),
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
      ),
    ),
  );
}

class _Palette {
  final List<Color> sky;
  final Color glow;
  final List<Color> arches;
  const _Palette({required this.sky, required this.glow, required this.arches});
}

class _SkylinePainter extends CustomPainter {
  final _Palette palette;
  final int variant;
  _SkylinePainter(this.palette, this.variant);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    // Sky gradient backdrop.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.sky,
        ).createShader(rect),
    );

    // Soft sun/moon glow, offset per variant for variety.
    final glowCenter = Offset(size.width * (variant.isEven ? 0.78 : 0.22), size.height * 0.28);
    canvas.drawCircle(
      glowCenter,
      size.width * 0.3,
      Paint()
        ..shader = RadialGradient(
          colors: [palette.glow.withValues(alpha: 0.55), palette.glow.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: size.width * 0.3)),
    );

    // Layered gradient arches with real drop shadows for depth.
    const archCount = 3;
    final archWidth = size.width / 1.9;
    final spacing = (size.width - archWidth * 0.5) / archCount;

    for (var i = 0; i < archCount; i++) {
      final color = palette.arches[i % palette.arches.length];
      final left = i * spacing - archWidth * 0.2;
      final archHeight = size.height * (0.5 + 0.14 * ((i + variant) % 2));
      final archRect = Rect.fromLTWH(left, size.height - archHeight, archWidth, archHeight);
      final path = _archPath(archRect);

      canvas.drawShadow(path.shift(const Offset(0, 6)), Colors.black.withValues(alpha: 0.28), 10, true);

      final fill = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.92), color.withValues(alpha: 0.72)],
        ).createShader(archRect);
      canvas.drawPath(path, fill);
    }

    // Diagonal glass highlight sweep, matching the glass-surface language
    // used across the rest of the UI.
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0.10), Colors.transparent, Colors.transparent],
          stops: const [0.0, 0.35, 1.0],
        ).createShader(rect),
    );

    // Ground line of small diamonds echoing the brand's diamond strip.
    final groundY = size.height - 10;
    final diamondPaint = Paint()..color = Colors.white.withValues(alpha: 0.35);
    const step = 16.0;
    for (var x = step / 2; x < size.width; x += step) {
      final path = Path()
        ..moveTo(x, groundY - 3)
        ..lineTo(x + 3, groundY)
        ..lineTo(x, groundY + 3)
        ..lineTo(x - 3, groundY)
        ..close();
      canvas.drawPath(path, diamondPaint);
    }
  }

  Path _archPath(Rect rect) {
    final radius = rect.width / 2;
    return Path()
      ..moveTo(rect.left, rect.bottom)
      ..lineTo(rect.left, rect.top + radius)
      ..arcToPoint(Offset(rect.right, rect.top + radius), radius: Radius.circular(radius))
      ..lineTo(rect.right, rect.bottom)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _SkylinePainter oldDelegate) => oldDelegate.palette != palette;
}
