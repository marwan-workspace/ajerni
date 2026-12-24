import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import 'glass_surface.dart';

/// Shimmering placeholder shapes shown in place of listing cards while
/// [listingsProvider] is loading, so the feed never reads as a dead blank
/// screen — just content about to arrive (HIG: skeletons over spinners
/// for content loading).
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final dx = _controller.value * 2 - 1;
            return LinearGradient(
              begin: Alignment(-1 + dx, 0),
              end: Alignment(0 + dx, 0),
              colors: [
                AppColors.border.withValues(alpha: 0.55),
                Colors.white.withValues(alpha: 0.9),
                AppColors.border.withValues(alpha: 0.55),
              ],
              stops: const [0.35, 0.5, 0.65],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Public shimmering rectangle, reused by any screen building a custom
/// skeleton layout (not just the listing feed card below).
class SkeletonBlock extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBlock({super.key, this.width, required this.height, this.radius = 8});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: AppColors.border.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(radius)),
    );
  }
}

/// One skeleton card, matching the real `_ListingCard` layout (image,
/// price/rating row, title, location, spec chips).
class ListingCardSkeleton extends StatelessWidget {
  const ListingCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: AppColors.card,
        tintOpacity: 0.6,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBlock(height: 180, radius: 0),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SkeletonBlock(width: 110, height: 18),
                      const SkeletonBlock(width: 48, height: 14),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const SkeletonBlock(width: 160, height: 16),
                  const SizedBox(height: 8),
                  const SkeletonBlock(width: 120, height: 13),
                  const SizedBox(height: 14),
                  Row(
                    children: const [
                      SkeletonBlock(width: 70, height: 26, radius: 999),
                      SizedBox(width: 8),
                      SkeletonBlock(width: 90, height: 26, radius: 999),
                    ],
                  ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1)),
                  Row(
                    children: const [
                      SkeletonBlock(width: 50, height: 14),
                      SizedBox(width: 16),
                      SkeletonBlock(width: 50, height: 14),
                      SizedBox(width: 16),
                      SkeletonBlock(width: 50, height: 14),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A column of skeleton cards standing in for the whole feed.
class ListingListSkeleton extends StatelessWidget {
  final int count;
  const ListingListSkeleton({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(count, (i) {
        return Padding(
          padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : 16),
          child: const ListingCardSkeleton(),
        );
      }),
    );
  }
}

/// Full-page skeleton standing in for [ListingDetailsScreen] while its
/// listing loads — mirrors the real layout (hero image, title block, price
/// line, spec chips, description lines, amenity chips) instead of a bare
/// spinner.
class ListingDetailsSkeleton extends StatelessWidget {
  const ListingDetailsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 140),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Shimmer(child: SkeletonBlock(height: 320, radius: 0, width: double.infinity)),
            const SizedBox(height: 20),
            Shimmer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SkeletonBlock(width: 70, height: 14),
                  const SizedBox(height: 10),
                  const SkeletonBlock(width: 220, height: 24),
                  const SizedBox(height: 8),
                  const SkeletonBlock(width: 150, height: 16),
                  const SizedBox(height: 14),
                  const SkeletonBlock(width: 120, height: 22),
                  const SizedBox(height: 18),
                  Row(
                    children: const [
                      Expanded(child: SkeletonBlock(height: 60, radius: 14)),
                      SizedBox(width: 10),
                      Expanded(child: SkeletonBlock(height: 60, radius: 14)),
                      SizedBox(width: 10),
                      Expanded(child: SkeletonBlock(height: 60, radius: 14)),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const SkeletonBlock(width: 140, height: 18),
                  const SizedBox(height: 10),
                  const SkeletonBlock(width: double.infinity, height: 14),
                  const SizedBox(height: 6),
                  const SkeletonBlock(width: double.infinity, height: 14),
                  const SizedBox(height: 6),
                  const SkeletonBlock(width: 200, height: 14),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One skeleton row standing in for an admin list/report card (title +
/// trailing block, two body lines) while [AdminHomeScreen]'s lists load.
class AdminCardSkeleton extends StatelessWidget {
  const AdminCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: GlassSurface(
        radius: AppDimens.cardRadius,
        tint: AppColors.card,
        tintOpacity: 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                SkeletonBlock(width: 160, height: 16),
                SkeletonBlock(width: 50, height: 22, radius: 999),
              ],
            ),
            const SizedBox(height: 10),
            const SkeletonBlock(width: 120, height: 13),
            const SizedBox(height: 8),
            const SkeletonBlock(width: double.infinity, height: 13),
          ],
        ),
      ),
    );
  }
}

/// A column of [AdminCardSkeleton]s standing in for an admin tab's list.
class AdminListSkeleton extends StatelessWidget {
  final int count;
  const AdminListSkeleton({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(count, (i) {
        return Padding(
          padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : 12),
          child: const AdminCardSkeleton(),
        );
      }),
    );
  }
}
