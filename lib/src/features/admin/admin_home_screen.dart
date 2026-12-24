import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/listing_skeleton.dart';
import 'connected_admin_tabs.dart';

/// Basic admin area: reports, remove listing, support (handoff section 4,
/// "screens without a design"). Built in the Ajerni visual language.
class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final connected = ref.isConnected;
    final listingsAsync = ref.watch(listingsProvider);
    final reportsAsync = ref.watch(reportsProvider);

    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(
        title: context.t('adminPanelTitle'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: context.t('logOut'),
            onPressed: () {
              ScaffoldMessenger.of(context).clearSnackBars();
              ref.read(authControllerProvider.notifier).logOut();
              context.go(ref.isConnected ? '/welcome' : '/login');
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppDimens.screenPadding),
              child: SegmentedToggle(
                labels: [
                  context.t('adminReports'),
                  context.t('adminListings'),
                  context.t(connected ? 'adminChecks' : 'adminSupport'),
                ],
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
            Expanded(
              child: connected
                  ? switch (_tab) {
                      0 => const ModerationQueueTab(),
                      1 => const FalseListingsTab(),
                      _ => const SafetyTab(),
                    }
                  : IndexedStack(
                      index: _tab,
                      children: [
                        reportsAsync.when(
                          data: (reports) => reports.isEmpty
                              ? EmptyState(icon: Icons.flag_outlined, title: context.t('noReports'))
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppDimens.screenPadding,
                                    0,
                                    AppDimens.screenPadding,
                                    20,
                                  ),
                                  itemCount: reports.length,
                                  separatorBuilder: (context, i) => const SizedBox(height: 12),
                                  itemBuilder: (context, i) {
                                    final r = reports[i];
                                    return InfoCard(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(r.listingTitle(isAr), style: context.type.cardTitleMedium),
                                              ),
                                              if (r.resolved)
                                                AppBadge(
                                                  label: context.t('done'),
                                                  background: AppColors.badgeGreenBg,
                                                  foreground: AppColors.badgeGreenText,
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            context.t('reportedBy', {'name': r.reporterName}),
                                            style: context.type.small,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(r.reason(isAr), style: context.type.body),
                                          if (!r.resolved) ...[
                                            const SizedBox(height: 10),
                                            Align(
                                              alignment: AlignmentDirectional.centerEnd,
                                              child: SecondaryButton(
                                                label: context.t('resolveReport'),
                                                expand: false,
                                                onPressed: () async {
                                                  await ref.read(adminRepositoryProvider).resolveReport(r.id);
                                                  ref.invalidate(reportsProvider);
                                                },
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    );
                                  },
                                ),
                          loading: () => const SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 20),
                            child: AdminListSkeleton(),
                          ),
                          error: (e, _) => ErrorState(message: '$e', onRetry: () => ref.invalidate(reportsProvider)),
                        ),
                        listingsAsync.when(
                          data: (listings) => ListView.separated(
                            padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 20),
                            itemCount: listings.length,
                            separatorBuilder: (context, i) => const SizedBox(height: 12),
                            itemBuilder: (context, i) {
                              final l = listings[i];
                              return InfoCard(
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(l.title(isAr), style: context.type.cardTitleMedium),
                                          Text('${l.priceJod} ${isAr ? 'دينار' : 'JOD'}', style: context.type.small),
                                        ],
                                      ),
                                    ),
                                    TextLinkButton(
                                      label: context.t('removeListing'),
                                      color: AppColors.error,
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
                                                child: Text(
                                                  context.t('removeListing'),
                                                  style: const TextStyle(color: AppColors.error),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirmed != true) return;
                                        await ref.read(adminRepositoryProvider).removeListing(l.id);
                                        ref.invalidate(listingsProvider);
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          loading: () => const SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 20),
                            child: AdminListSkeleton(),
                          ),
                          error: (e, _) => ErrorState(message: '$e', onRetry: () => ref.invalidate(listingsProvider)),
                        ),
                        EmptyState(icon: Icons.support_agent_outlined, title: context.t('noSupportTickets')),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
