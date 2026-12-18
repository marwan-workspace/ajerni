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
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion) {
      return widget.child;
    }
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = colors.surfaceContainerHigh;
    final highlight = dark
        ? colors.surfaceContainerHighest
        : Colors.white.withValues(alpha: 0.85);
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
              colors: [base, highlight, base],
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
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(radius),
      ),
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
        blurSigma: 16,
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
                      SkeletonBlock(width: 90, height: 60, radius: 14),
                      SizedBox(width: 10),
                      SkeletonBlock(width: 90, height: 60, radius: 14),
                      SizedBox(width: 10),
                      SkeletonBlock(width: 90, height: 60, radius: 14),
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
        blurSigma: 16,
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

/// Theme-aware skeleton card matching [PublicListingCard] for connected
/// discovery loading states in light and dark modes.
class ConnectedListingCardSkeleton extends StatelessWidget {
  const ConnectedListingCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Shimmer(
        child: Material(
          color: colors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBlock(height: 124, radius: 0),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBlock(width: 140, height: 20),
                    SizedBox(height: 10),
                    SkeletonBlock(width: double.infinity, height: 16),
                    SizedBox(height: 6),
                    SkeletonBlock(width: 160, height: 14),
                    SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SkeletonBlock(width: 72, height: 24, radius: 999),
                        SkeletonBlock(width: 84, height: 24, radius: 999),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton list standing in for connected public listing feeds.
class ConnectedListingListSkeleton extends StatelessWidget {
  const ConnectedListingListSkeleton({super.key, this.count = 3});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : 14),
            child: const ConnectedListingCardSkeleton(),
          ),
      ],
    );
  }
}

/// Skeleton matching [PublicListingDetailScreen] while a listing loads.
class ConnectedListingDetailSkeleton extends StatelessWidget {
  const ConnectedListingDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Shimmer(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: const [
            SkeletonBlock(height: 210, radius: 20),
            SizedBox(height: 18),
            SkeletonBlock(width: 240, height: 24),
            SizedBox(height: 10),
            SkeletonBlock(width: 160, height: 16),
            SizedBox(height: 16),
            SkeletonBlock(height: 64, radius: 16),
            SizedBox(height: 18),
            SkeletonBlock(width: double.infinity, height: 14),
            SizedBox(height: 8),
            SkeletonBlock(width: 220, height: 14),
            SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SkeletonBlock(width: 86, height: 32, radius: 999),
                SkeletonBlock(width: 96, height: 32, radius: 999),
                SkeletonBlock(width: 76, height: 32, radius: 999),
              ],
            ),
            SizedBox(height: 22),
            SkeletonBlock(height: 200, radius: 16),
          ],
        ),
      ),
    );
  }
}

/// Compact theme-aware skeleton list for connected summary screens
/// (Messages, My Rentals / Contracts, and Offers).
class ConnectedCardListSkeleton extends StatelessWidget {
  const ConnectedCardListSkeleton({super.key, this.count = 3});
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Shimmer(
        child: Column(
          children: [
            for (var i = 0; i < count; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : 12),
                child: Material(
                  color: colors.surface,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: colors.outlineVariant),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            SkeletonBlock(width: 150, height: 16),
                            SkeletonBlock(width: 68, height: 22, radius: 999),
                          ],
                        ),
                        SizedBox(height: 10),
                        SkeletonBlock(width: 210, height: 14),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
