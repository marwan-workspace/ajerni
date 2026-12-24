import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/connected_listing_repository.dart';
import '../../data/repositories/owner_listing_repository.dart';

/// Pick one of your listings to send for the simulated ownership review.
class OwnershipChecksScreen extends ConsumerWidget {
  const OwnershipChecksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: AppColors.sand,
    appBar: GlassAppBar(title: context.t('hubOwnershipVerification')),
    body: SafeArea(
      child: !ref.isConnected
          ? EmptyState(
              icon: Icons.apartment_outlined,
              title: context.t('hubOwnershipVerification'),
              body: context.t('needsConnection'),
            )
          : ref
                .watch(ownedListingsProvider)
                .when(
                  loading: () => const SingleChildScrollView(
                    padding: EdgeInsets.all(AppDimens.screenPadding),
                    child: AdminListSkeleton(),
                  ),
                  error: (_, _) => ErrorState(
                    message: context.t('connectedAccountError'),
                    onRetry: () => ref.invalidate(ownedListingsProvider),
                  ),
                  data: (listings) {
                    final open = listings.where((item) => item.status != OwnerListingStatus.archived);
                    return ListView(
                      padding: const EdgeInsets.all(AppDimens.screenPadding),
                      children: [
                        NoteRow(context.t('simulatedOwnershipDetails')),
                        const SizedBox(height: 16),
                        if (open.isEmpty)
                          EmptyState(icon: Icons.home_work_outlined, title: context.t('noListingsOwnerYet')),
                        for (final listing in open)
                          LinkCard(
                            icon: Icons.apartment_outlined,
                            title: bilingualTitle(listing.title, arabic: context.isAr),
                            subtitle: listing.city,
                            onTap: () => context.push('/ownership/${listing.id}'),
                          ),
                      ],
                    );
                  },
                ),
    ),
  );
}
