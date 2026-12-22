import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/favorite_collections_repository.dart';
import 'connected_account_screen.dart';

class FavoriteCollectionsScreen extends ConsumerWidget {
  const FavoriteCollectionsScreen({
    super.key,
    required this.actorId,
    this.listingId,
  });
  final String actorId;
  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(
        title: context.t(
          listingId == null ? 'collectionsTitle' : 'collectionsOrganize',
        ),
      ),
      body: ref.watch(connectedAccountProvider)?.profile?.id == actorId
          ? _Collections(actorId: actorId, listingId: listingId)
          : Center(child: Text(context.t('connectedSignIn'))),
    );
  }
}

class _Collections extends ConsumerStatefulWidget {
  const _Collections({required this.actorId, this.listingId});
  final String actorId;
  final String? listingId;

  @override
  ConsumerState<_Collections> createState() => _CollectionsState();
}

enum _Action { rename, delete }

class _CollectionsState extends ConsumerState<_Collections> {
  late Future<List<FavoriteCollection>> _items;
  bool _busy = false;

  FavoriteCollectionsRepository get _repository =>
      ref.read(favoriteCollectionsProvider);
  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actorId;

  @override
  void initState() {
    super.initState();
    _items = _load();
  }

  Future<List<FavoriteCollection>> _load() => ref
      .read(connectedAccountProvider.notifier)
      .runAuthenticated(() => _repository.list(propertyId: widget.listingId));

  void _refresh() {
    final items = _load();
    setState(() {
      _items = items;
    });
  }

  Future<void> _change(Future<void> Function() operation) async {
    if (_busy || !_sameActor) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(operation);
    } catch (error) {
      if (mounted && _sameActor) {
        final key = error is ConnectedApiException && error.status == 409
            ? 'collectionsConflict'
            : 'connectedAccountError';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.t(key))));
      }
    } finally {
      if (mounted && _sameActor) {
        setState(() {
          _busy = false;
          _items = _load();
        });
      }
    }
  }

  Future<void> _edit(FavoriteCollection? collection) async {
    var name = collection?.name ?? '';
    final form = GlobalKey<FormState>();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final allowed =
              ref.watch(connectedAccountProvider)?.profile?.id ==
              widget.actorId;
          return AlertDialog(
            title: Text(
              context.t(
                collection == null ? 'collectionsCreate' : 'collectionsRename',
              ),
            ),
            content: allowed
                ? Form(
                    key: form,
                    child: TextFormField(
                      initialValue: name,
                      maxLength: 60,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: context.t('collectionsName'),
                      ),
                      onChanged: (value) => name = value,
                      validator: (_) =>
                          name.trim().isEmpty || name.trim().runes.length > 60
                          ? context.t('collectionsNameRequired')
                          : null,
                    ),
                  )
                : Text(context.t('connectedSignIn')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.t('cancel')),
              ),
              if (allowed)
                FilledButton(
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(context, name.trim());
                    }
                  },
                  child: Text(context.t('save')),
                ),
            ],
          );
        },
      ),
    );
    if (!mounted || value == null) return;
    final id = collection?.id ?? newConnectedCommandKey();
    await _change(() => _repository.save(id, value));
  }

  Future<void> _delete(FavoriteCollection collection) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('collectionsDelete')),
        content: Text(context.t('collectionsDeleteConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('collectionsDelete')),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _change(() => _repository.delete(collection.id));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<FavoriteCollection>>(
    future: _items,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ErrorState(
          message: context.t('connectedAccountError'),
          onRetry: _refresh,
        );
      }
      final items = snapshot.requireData;
      final listing = widget.listingId;
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _busy || items.length >= 24
                    ? null
                    : () => _edit(null),
                icon: const Icon(Icons.create_new_folder_outlined),
                label: Text(context.t('collectionsCreate')),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                EmptyState(
                  icon: Icons.folder_outlined,
                  title: context.t('collectionsEmpty'),
                ),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: colors.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: colors.outlineVariant),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: listing == null
                        ? ListTile(
                            leading: Icon(
                              Icons.folder_outlined,
                              color: colors.primary,
                            ),
                            title: Text(
                              item.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              context.t('collectionsListingCount', {
                                'count': item.listingCount,
                              }),
                            ),
                            onTap: _busy
                                ? null
                                : () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            ConnectedFavoritesScreen(
                                              collection: item,
                                              collectionActorId: widget.actorId,
                                            ),
                                      ),
                                    );
                                    if (mounted && _sameActor) _refresh();
                                  },
                            trailing: PopupMenuButton<_Action>(
                              enabled: !_busy,
                              onSelected: (action) => action == _Action.rename
                                  ? _edit(item)
                                  : _delete(item),
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: _Action.rename,
                                  child: Text(context.t('collectionsRename')),
                                ),
                                PopupMenuItem(
                                  value: _Action.delete,
                                  child: Text(context.t('collectionsDelete')),
                                ),
                              ],
                            ),
                          )
                        : CheckboxListTile(
                            title: Text(item.name),
                            value: item.containsListing,
                            onChanged: _busy
                                ? null
                                : (saved) {
                                    if (saved != null) {
                                      _change(
                                        () => _repository.setListing(
                                          item.id,
                                          listing,
                                          saved,
                                        ),
                                      );
                                    }
                                  },
                          ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
