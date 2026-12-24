import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/favorites_provider.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/favorite_collections_repository.dart';
import '../home/home_screen.dart' show ListingCard;

final _collectionsProvider = FutureProvider.autoDispose<List<FavoriteCollection>>((ref) async {
  final userId = ref.watch(authControllerProvider.select((user) => user.id));
  final auth = ref.read(authControllerProvider.notifier);
  if (userId.isEmpty || !auth.isConnected) return const [];
  return auth.authenticated((_) => ref.read(favoriteCollectionsProvider).list());
});

final _collectionHomesProvider = FutureProvider.autoDispose.family<Set<String>, String>((ref, id) {
  ref.watch(authControllerProvider.select((user) => user.id));
  return ref
      .read(authControllerProvider.notifier)
      .authenticated((_) => ref.read(favoriteCollectionsProvider).listingIds(id));
});

/// Saves a collection under [name], asking again when the name is refused.
Future<bool> _saveCollection(BuildContext context, WidgetRef ref, {FavoriteCollection? existing}) async {
  final name = await askForNote(
    context,
    title: context.t(existing == null ? 'collectionsCreate' : 'collectionsRename'),
    label: context.t('collectionsName'),
    required: true,
    maxLength: 60,
    confirm: context.t('save'),
  );
  if (name == null || !context.mounted) return false;
  try {
    await ref.connected(
      () => ref.read(favoriteCollectionsProvider).save(existing?.id ?? newConnectedCommandKey(), name),
    );
    ref.invalidate(_collectionsProvider);
    return true;
  } catch (error) {
    if (context.mounted) {
      showNotice(
        context,
        error is ConnectedApiException && error.status == 409 ? 'collectionsConflict' : 'connectedAccountError',
      );
    }
    return false;
  }
}

/// The homes the person saved with the heart, shown with the same cards as
/// Home and grouped into their own collections.
class SavedListingsScreen extends ConsumerStatefulWidget {
  const SavedListingsScreen({super.key});

  @override
  ConsumerState<SavedListingsScreen> createState() => _SavedListingsScreenState();
}

class _SavedListingsScreenState extends ConsumerState<SavedListingsScreen> {
  String? _collection;

  Future<void> _manage(FavoriteCollection collection) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinkCard(
                icon: Icons.edit_outlined,
                title: context.t('collectionsRename'),
                onTap: () => Navigator.pop(sheet, 'rename'),
              ),
              LinkCard(
                icon: Icons.delete_outline,
                title: context.t('collectionsDelete'),
                onTap: () => Navigator.pop(sheet, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'rename') {
      await _saveCollection(context, ref, existing: collection);
      return;
    }
    final ok = await confirmAction(
      context,
      title: context.t('collectionsDelete'),
      body: context.t('collectionsDeleteConfirm'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.connected(() => ref.read(favoriteCollectionsProvider).delete(collection.id));
      if (!mounted) return;
      setState(() => _collection = null);
      ref.invalidate(_collectionsProvider);
    } catch (_) {
      if (mounted) showNotice(context, 'connectedAccountError');
    }
  }

  Future<void> _organize(String listingId) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _OrganizeSheet(listingId: listingId),
    );
    if (!mounted) return;
    ref.invalidate(_collectionsProvider);
    ref.invalidate(_collectionHomesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final savedIds = ref.watch(favoritesProvider);
    final listingsAsync = ref.watch(listingsProvider);
    final connected = ref.isConnected;
    final collections = ref.watch(_collectionsProvider).valueOrNull ?? const <FavoriteCollection>[];
    final selected = _collection;
    final inCollection = selected == null ? null : ref.watch(_collectionHomesProvider(selected));

    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(
        title: context.t('savedListings'),
        actions: [
          if (savedIds.length > 1)
            IconButton(
              tooltip: context.t('listingCompareTitle'),
              icon: const Icon(Icons.compare_arrows),
              onPressed: () => context.push('/compare'),
            ),
        ],
      ),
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
            final ids = inCollection?.valueOrNull;
            final shown = selected == null ? saved : saved.where((l) => ids?.contains(l.id) ?? false).toList();
            return ListView(
              padding: const EdgeInsets.all(AppDimens.screenPadding),
              children: [
                if (connected) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      PillChip(
                        label: context.t('statusAll'),
                        selected: selected == null,
                        onTap: () => setState(() => _collection = null),
                      ),
                      for (final item in collections)
                        PillChip(
                          label: '${item.name} (${item.listingCount})',
                          selected: selected == item.id,
                          onTap: () => selected == item.id ? _manage(item) : setState(() => _collection = item.id),
                          onLongPress: () => _manage(item),
                          icon: selected == item.id ? Icons.more_horiz : null,
                        ),
                      PillChip(
                        label: context.t('collectionsCreate'),
                        icon: Icons.add,
                        onTap: () => _saveCollection(context, ref),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (inCollection?.hasError ?? false)
                  ErrorState(
                    message: context.t('connectedAccountError'),
                    onRetry: () => ref.invalidate(_collectionHomesProvider(selected!)),
                  )
                else if (inCollection != null && !inCollection.hasValue)
                  const BusyBar()
                else if (shown.isEmpty)
                  EmptyState(icon: Icons.bookmark_border, title: context.t('collectionEmpty')),
                for (final home in shown) ...[
                  ListingCard(listing: home, isAr: isAr),
                  if (connected)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextLinkButton(
                        label: context.t('collectionsOrganize'),
                        onPressed: () => _organize(home.id),
                      ),
                    )
                  else
                    const SizedBox(height: 16),
                ],
              ],
            );
          },
          loading: () => const SingleChildScrollView(
            padding: EdgeInsets.all(AppDimens.screenPadding),
            child: ListingListSkeleton(),
          ),
          error: (e, _) => ErrorState(
            message: context.t('connectedAccountError'),
            onRetry: () => ref.invalidate(listingsProvider),
          ),
        ),
      ),
    );
  }
}

/// Ticks the collections one saved home belongs to.
class _OrganizeSheet extends ConsumerStatefulWidget {
  final String listingId;
  const _OrganizeSheet({required this.listingId});

  @override
  ConsumerState<_OrganizeSheet> createState() => _OrganizeSheetState();
}

class _OrganizeSheetState extends ConsumerState<_OrganizeSheet> {
  List<FavoriteCollection>? _items;
  bool _busy = false;
  bool _failed = false;

  FavoriteCollectionsRepository get _repository => ref.read(favoriteCollectionsProvider);

  @override
  void initState() {
    super.initState();
    _run(() async {});
  }

  /// Runs a change, then shows what the backend now holds.
  Future<void> _run(Future<void> Function() change) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.connected(change);
      final items = await ref.connected(() => _repository.list(propertyId: widget.listingId));
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 22, AppDimens.screenPadding, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('collectionsOrganize'), style: context.type.sectionHeading),
          const SizedBox(height: 10),
          if (items != null && items.isEmpty) Text(context.t('collectionsEmpty'), style: context.type.small),
          for (final item in items ?? const <FavoriteCollection>[])
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.green,
                title: Text(item.name, style: context.type.cardTitleMedium),
                value: item.containsListing,
                onChanged: _busy
                    ? null
                    : (value) => _run(() => _repository.setListing(item.id, widget.listingId, value ?? false)),
              ),
            ),
          if (_busy) const BusyBar(),
          if (_failed) const ErrorNote('connectedAccountError'),
          const SizedBox(height: 14),
          SecondaryButton(
            label: context.t('collectionsCreate'),
            onPressed: _busy
                ? null
                : () async {
                    if (await _saveCollection(context, ref) && mounted) await _run(() async {});
                  },
          ),
        ],
      ),
    );
  }
}
