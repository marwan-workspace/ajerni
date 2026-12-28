import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../core/widgets/listing_skeleton.dart';

/// No design PNG exists for this screen (handoff section 18, Q4); built in
/// the Ajerni visual language. Lists the listings this account owns
/// ([Listing.ownerId] == the signed-in user's id) with a remove action.
class MyListingsScreen extends ConsumerWidget {
  const MyListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final user = ref.watch(authControllerProvider);
    final listingsAsync = ref.watch(myListingsProvider(user.id));

    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('myListings')),
      body: SafeArea(
        child: listingsAsync.when(
          loading: () => const SingleChildScrollView(
            padding: EdgeInsets.all(AppDimens.screenPadding),
            child: ListingListSkeleton(),
          ),
          error: (e, _) => ErrorState(
            onRetry: () => ref.invalidate(myListingsProvider(user.id)),
          ),
          data: (listings) {
            if (listings.isEmpty) {
              return EmptyState(
                icon: Icons.home_work_outlined,
                title: context.t('noListingsOwnerYet'),
                action: SecondaryButton(
                  label: context.t('addAListing'),
                  expand: false,
                  onPressed: () => context.push('/create-listing'),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 20),
              itemCount: listings.length,
              separatorBuilder: (context, i) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final l = listings[i];
                return InkWell(
                  onTap: () => context.push('/details/${l.id}'),
                  borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
                  child: GlassSurface(
                    radius: AppDimens.cardRadiusLarge,
                    tint: AppColors.card,
                    tintOpacity: 0.6,
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppDimens.cardRadiusLarge)),
                          child: ListingImagePlaceholder(
                            variant: l.archVariant,
                            height: 120,
                            photoAsset: l.photoAsset,
                            photoUrl: l.photoUrl,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(l.title(isAr), style: context.type.cardTitleMedium),
                                        const SizedBox(height: 4),
                                        Text(l.locationLineFor(isAr), style: context.type.small),
                                        const SizedBox(height: 4),
                                        Text('${l.priceJod} ${isAr ? 'دينار' : 'JOD'} ${context.t('perMonth')}', style: context.type.small.copyWith(color: AppColors.rustText)),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: context.t('editListing'),
                                    icon: const Icon(Icons.edit_outlined, color: AppColors.green),
                                    onPressed: () => context.push('/edit-listing/${l.id}'),
                                  ),
                                  IconButton(
                                    tooltip: context.t('removeListing'),
                                    icon: const Icon(Icons.delete_outline, color: AppColors.error),
                                    onPressed: () async {
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (dialogContext) => AlertDialog(
                                          title: Text(context.t('removeListing')),
                                          content: Text(l.title(isAr)),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(dialogContext).pop(false),
                                              child: Text(context.t('cancel')),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.of(dialogContext).pop(true),
                                              child: Text(context.t('removeListing'), style: const TextStyle(color: AppColors.error)),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed != true) return;
                                      await ref.read(listingRepositoryProvider).removeListing(l.id);
                                      ref.invalidate(myListingsProvider(user.id));
                                      ref.invalidate(listingsProvider);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('listingRemoved'))));
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton.icon(
                                  onPressed: () => context.push('/create-contract/${l.id}'),
                                  icon: const Icon(Icons.description_outlined, size: 18, color: AppColors.green),
                                  label: Text(context.t('createAContract'), style: context.type.body.copyWith(color: AppColors.green, fontWeight: FontWeight.w600)),
                                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 0), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
