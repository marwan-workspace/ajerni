import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/listing_filter.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/connected_saved_searches.dart';
import '../../data/repositories/jod.dart';

final _price = RegExp(r'^\d{1,7}(\.\d{1,3})?$');

/// Saved searches and their new-listing alerts, stored on the backend.
class SavedSearchesScreen extends ConsumerStatefulWidget {
  const SavedSearchesScreen({super.key});

  @override
  ConsumerState<SavedSearchesScreen> createState() => _SavedSearchesScreenState();
}

class _SavedSearchesScreenState extends ConsumerState<SavedSearchesScreen> {
  late final String _owner = ref.read(authControllerProvider).id;
  bool get _sameAccount => mounted && _owner.isNotEmpty && _owner == ref.read(authControllerProvider).id;
  final _items = <SavedSearch>[];
  String? _next;
  bool _loading = true, _loadingMore = false, _error = false;

  AuthController get _auth => ref.read(authControllerProvider.notifier);

  Future<T> _call<T>(Future<T> Function(SavedSearchesRepository repo) action) async {
    if (!_sameAccount) throw const ConnectedApiException(401);
    return _auth.authenticated((account) => action(SavedSearchesRepository(account)));
  }

  @override
  void initState() {
    super.initState();
    if (_auth.isConnected && _sameAccount) {
      Future.microtask(_load);
    } else {
      _loading = false;
    }
  }

  Future<void> _load({bool more = false}) async {
    if (!_sameAccount) return;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
      }
      _error = false;
    });
    try {
      final page = await _call((repo) => repo.list(more ? _next : null));
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _next = page.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _toast(String key) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  Future<void> _toggleAlerts(SavedSearch s, bool enabled) async {
    try {
      await _call((repo) => repo.setAlerts(s.id, enabled: enabled));
      if (mounted) await _load();
    } catch (_) {
      if (mounted) _toast('connectedAccountError');
    }
  }

  Future<void> _delete(SavedSearch s) async {
    try {
      await _call((repo) => repo.remove(s.id));
      if (mounted) setState(() => _items.removeWhere((i) => i.id == s.id));
    } catch (_) {
      if (mounted) _toast('connectedAccountError');
    }
  }

  Future<void> _create([SavedSearch? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => Consumer(builder: (context, ref, _) {
        if (ref.watch(authControllerProvider.select((user) => user.id)) != _owner) {
          return AlertDialog(
            content: Text(context.t('needsConnection')),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel')))],
          );
        }
        return _SavedSearchDialog(call: _call, existing: existing);
      }),
    );
    if (saved == true && mounted) {
      _toast('savedSearchRecorded');
      await _load();
    }
  }

  void _apply(SavedSearch search) {
    if (!_sameAccount) return;
    final low = search.minPriceJod.isEmpty ? 0.0 : parseJod(search.minPriceJod)?.toDouble();
    final high = search.maxPriceJod.isEmpty ? double.infinity : parseJod(search.maxPriceJod)?.toDouble();
    if (low == null || high == null || low > high) {
      _toast('ssInvalidPrice');
      return;
    }
    ref.read(listingFilterProvider.notifier).state = ListingFilter(
      query: search.city,
      price: search.minPriceJod.isEmpty && search.maxPriceJod.isEmpty ? null : RangeValues(low, high),
    );
    context.go('/home');
  }

  String _summary(SavedSearch s) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final parts = <String>[
      if (s.city.isNotEmpty) s.city,
      if (s.minPriceJod.isNotEmpty || s.maxPriceJod.isNotEmpty)
        '${ltr('${s.minPriceJod.isEmpty ? '0' : s.minPriceJod} – ${s.maxPriceJod.isEmpty ? '∞' : s.maxPriceJod}')} ${isAr ? 'دينار' : 'JOD'}',
    ];
    return parts.join('  ·  ');
  }

  Widget _tile(SavedSearch s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        onTap: () => _create(s),
        child: InfoCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.name, style: context.type.cardTitle),
                  const SizedBox(height: 3),
                  if (_summary(s).isNotEmpty) Text(_summary(s), style: context.type.small),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(s.alertsEnabled ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
                          size: 18, color: AppColors.green),
                      const SizedBox(width: 6),
                      Expanded(child: Text(context.t(s.alertsEnabled ? 'savedSearchAlertsOn' : 'savedSearchAlertsOff'), style: context.type.small)),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => _apply(s),
                    icon: const Icon(Icons.search),
                    label: Text(context.t('applyFilters')),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Switch(
                  value: s.alertsEnabled,
                  activeTrackColor: AppColors.green,
                  onChanged: (v) => _toggleAlerts(s, v),
                ),
                IconButton(
                  tooltip: context.t('savedSearchDelete'),
                  icon: const Icon(Icons.delete_outline, color: AppColors.error),
                  onPressed: () => _delete(s),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    final connected = _auth.isConnected && actor.isNotEmpty && actor == _owner;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('savedSearchesTitle')),
      floatingActionButton: connected
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: Text(context.t('ssNewTitle')),
            )
          : null,
      body: SafeArea(
        child: !connected
            ? EmptyState(icon: Icons.saved_search, title: context.t('savedSearchesTitle'), body: context.t('needsConnection'))
            : ListView(
                padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, AppDimens.screenPadding, AppDimens.screenPadding, 100),
                children: [
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator(color: AppColors.green)),
                    )
                  else if (_error)
                    ErrorState(message: context.t('connectedAccountError'), onRetry: _load)
                  else if (_items.isEmpty)
                    EmptyState(icon: Icons.saved_search, title: context.t('savedSearchesEmpty'))
                  else ...[
                    for (final s in _items) _tile(s),
                    if (_next != null)
                      SecondaryButton(label: context.t('publicLoadMore'), onPressed: _loadingMore ? null : () => _load(more: true)),
                  ],
                ],
              ),
      ),
    );
  }
}

class _SavedSearchDialog extends StatefulWidget {
  const _SavedSearchDialog({required this.call, this.existing});
  final Future<T> Function<T>(Future<T> Function(SavedSearchesRepository repo) action) call;
  final SavedSearch? existing;

  @override
  State<_SavedSearchDialog> createState() => _SavedSearchDialogState();
}

class _SavedSearchDialogState extends State<_SavedSearchDialog> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _city = TextEditingController(text: widget.existing?.city);
  late final _min = TextEditingController(text: widget.existing?.minPriceJod);
  late final _max = TextEditingController(text: widget.existing?.maxPriceJod);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  bool _validPrice(String v) => v.isEmpty || _price.hasMatch(v);

  Future<void> _save() async {
    final name = _name.text.trim();
    final min = _min.text.trim(), max = _max.text.trim();
    if (name.isEmpty) return setState(() => _error = 'savedSearchNameRequired');
    if (!_validPrice(min) || !_validPrice(max)) return setState(() => _error = 'ssInvalidPrice');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.call(
        (repo) => repo.save(
          widget.existing?.id ?? newConnectedCommandKey(),
          name,
          city: _city.text.trim(),
          minPriceJod: min,
          maxPriceJod: max,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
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
    return AlertDialog(
      title: Text(context.t(widget.existing == null ? 'ssNewTitle' : 'savedSearchRename')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              enabled: !_busy,
              maxLength: 70,
              decoration: InputDecoration(labelText: context.t('savedSearchName'), counterText: ''),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _city,
              enabled: !_busy,
              decoration: InputDecoration(labelText: context.t('ssCity')),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _min,
                    enabled: !_busy,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: context.t('ssMinPrice')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _max,
                    enabled: !_busy,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: context.t('ssMaxPrice')),
                  ),
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(context.t(_error!), style: context.type.small.copyWith(color: AppColors.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.green),
          onPressed: _busy ? null : _save,
          child: Text(context.t('savedSearchConfirmSave')),
        ),
      ],
    );
  }
}
