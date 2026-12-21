import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/favorites_provider.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../home/home_screen.dart' show ListingCard;

/// The homes the person saved with the heart, shown with the same cards as Home.
class SavedListingsScreen extends ConsumerWidget {
  const SavedListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final savedIds = ref.watch(favoritesProvider);
    final listingsAsync = ref.watch(listingsProvider);

    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('savedListings')),
      body: SafeArea(
        child: listingsAsync.when(
          data: (listings) {
            final saved = listings.where((l) => savedIds.contains(l.id)).toList();
            if (saved.isEmpty) {
              return EmptyState(
                icon: Icons.bookmark_border,
                title: context.t('savedListingsEmpty'),
                body: context.t('savedListingsEmptyBody'),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(AppDimens.screenPadding),
              itemCount: saved.length,
              separatorBuilder: (context, i) => const SizedBox(height: 16),
              itemBuilder: (context, i) => ListingCard(listing: saved[i], isAr: isAr),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.all(AppDimens.screenPadding),
            child: ListingListSkeleton(),
          ),
          error: (e, _) => ErrorState(message: '$e', onRetry: () => ref.invalidate(listingsProvider)),
        ),
      ),
    );
  }
}
