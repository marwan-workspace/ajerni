import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../../data/repositories/saved_searches_repository.dart';
import '../auth/connected_account_screen.dart';

final _savedSearchPageProvider = FutureProvider.autoDispose
    .family<SavedSearchPage, String?>((ref, cursor) {
      final account = ref.watch(connectedAccountProvider);
      if (account?.profile == null) {
        return const (items: <SavedSearch>[], nextCursor: null);
      }
      final searches = ref.watch(savedSearchesRepositoryProvider);
      return ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => searches.list(cursor));
    });

Future<bool?> showSavedSearchForm(
  BuildContext context,
  WidgetRef ref,
  PublicListingQuery filters, {
  SavedSearch? saved,
}) async {
  final owner = ref.read(connectedAccountProvider)?.profile?.id;
  if (owner == null) return null;
  final id = saved?.id ?? newConnectedCommandKey();
  return showDialog<bool>(
    context: context,
    builder: (_) => _SavedSearchForm(
      owner: owner,
      filters: filters,
      id: id,
      name: saved?.name,
    ),
  );
}

class _SavedSearchForm extends ConsumerStatefulWidget {
  const _SavedSearchForm({
    required this.owner,
    required this.filters,
    required this.id,
    this.name,
  });

  final String owner;
  final PublicListingQuery filters;
  final String id;
  final String? name;

  @override
  ConsumerState<_SavedSearchForm> createState() => _SavedSearchFormState();
}

class _SavedSearchFormState extends ConsumerState<_SavedSearchForm> {
  late final _name = TextEditingController(text: widget.name);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.owner) {
      return;
    }
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'savedSearchNameRequired');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(savedSearchesRepositoryProvider);
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.save(widget.id, name, widget.filters),
          );
      if (!mounted ||
          ref.read(connectedAccountProvider)?.profile?.id != widget.owner) {
        return;
      }
      ref.invalidate(_savedSearchPageProvider);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'connectedAccountError';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(connectedAccountProvider)?.profile?.id;
    return AlertDialog(
      title: Text(
        context.t(
          widget.name == null ? 'savedSearchSave' : 'savedSearchRename',
        ),
      ),
      content: current != widget.owner
          ? Text(context.t('connectedSignIn'))
          : TextField(
              controller: _name,
              enabled: !_busy,
              maxLength: 70,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: context.t('savedSearchName'),
                errorText: _error == null ? null : context.t(_error!),
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        if (current == widget.owner)
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(context.t('savedSearchConfirmSave')),
          ),
      ],
    );
  }
}

class ConnectedSavedSearchesScreen extends ConsumerWidget {
  const ConnectedSavedSearchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(connectedAccountProvider)?.profile?.id;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('savedSearchesTitle')),
      body: owner == null
          ? Center(child: Text(context.t('connectedSignIn')))
          : _SearchPages(key: ValueKey(owner), owner: owner),
    );
  }
}

class _SearchPages extends ConsumerStatefulWidget {
  const _SearchPages({super.key, required this.owner});

  final String owner;

  @override
  ConsumerState<_SearchPages> createState() => _SearchPagesState();
}

class _SearchPagesState extends ConsumerState<_SearchPages> {
  final _cursors = <String?>[null];
  bool _busy = false;

  Future<void> _remove(SavedSearch search) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('savedSearchDelete')),
        content: Text(search.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.t('savedSearchDelete')),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _change((repository) => repository.remove(search.id));
    }
  }

  Future<void> _change(
    Future<void> Function(SavedSearchesRepository) operation,
  ) async {
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.owner) {
      return;
    }
    setState(() => _busy = true);
    try {
      final repository = ref.read(savedSearchesRepositoryProvider);
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => operation(repository));
      if (mounted) ref.invalidate(_savedSearchPageProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('connectedAccountError'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _savedSearchPageProvider(_cursors.last);
    return ref
        .watch(page)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ErrorState(
            message: context.t('connectedAccountError'),
            onRetry: () => ref.invalidate(page),
          ),
          data: (data) {
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    if (data.items.isEmpty)
                      EmptyState(
                        icon: Icons.manage_search,
                        title: context.t('savedSearchesEmpty'),
                      ),
                    for (final search in data.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: colors.surface,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            side: BorderSide(color: colors.outlineVariant),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ListTile(
                            contentPadding:
                                const EdgeInsetsDirectional.fromSTEB(
                                  16,
                                  8,
                                  8,
                                  8,
                                ),
                            leading: Icon(
                              search.alertsEnabled
                                  ? Icons.notifications_active_outlined
                                  : Icons.manage_search,
                              color: colors.primary,
                            ),
                            title: Text(
                              search.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              [
                                if (search.filters.city.isNotEmpty)
                                  search.filters.city,
                                context.t(
                                  search.alertsEnabled
                                      ? 'savedSearchAlertsOn'
                                      : 'savedSearchAlertsOff',
                                ),
                              ].join(' · '),
                            ),
                            onTap: _busy
                                ? null
                                : () => context.go(
                                    '/browse',
                                    extra: (
                                      owner: widget.owner,
                                      filters: search.filters,
                                    ),
                                  ),
                            trailing: PopupMenuButton<String>(
                              enabled: !_busy,
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'alerts',
                                  child: Text(
                                    context.t(
                                      search.alertsEnabled
                                          ? 'savedSearchDisableAlerts'
                                          : 'savedSearchEnableAlerts',
                                    ),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text(context.t('savedSearchRename')),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(context.t('savedSearchDelete')),
                                ),
                              ],
                              onSelected: (action) {
                                if (action == 'rename') {
                                  showSavedSearchForm(
                                    context,
                                    ref,
                                    search.filters,
                                    saved: search,
                                  );
                                } else if (action == 'alerts') {
                                  _change(
                                    (repository) => repository.setAlerts(
                                      search.id,
                                      enabled: !search.alertsEnabled,
                                    ),
                                  );
                                } else {
                                  _remove(search);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    if (_cursors.length > 1 || data.nextCursor != null)
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          if (_cursors.length > 1)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () =>
                                  setState(() => _cursors.removeLast()),
                              child: Text(context.t('savedSearchPrevious')),
                            ),
                          if (data.nextCursor case final String cursor)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: () =>
                                  setState(() => _cursors.add(cursor)),
                              child: Text(context.t('savedSearchNext')),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        );
  }
}
