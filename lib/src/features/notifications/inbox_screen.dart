import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_inbox.dart';

const _knownKinds = {
  'offer_received', 'offer_countered', 'offer_accepted', 'offer_rejected', 'offer_withdrawn',
  'message_received', 'viewing_requested', 'viewing_confirmed', 'viewing_declined', 'viewing_cancelled',
  'viewing_reminder', 'contract_version_reviewed', 'maintenance_requested', 'maintenance_acknowledged',
  'maintenance_scheduled', 'maintenance_completed', 'saved_search_match', 'demo_tenancy_active',
  'demo_renewal_draft', 'renewal_proposed', 'renewal_responded', 'lease_expiry_reminder',
  'payment_due_reminder',
};

String _kindKey(String kind) => _knownKinds.contains(kind) ? 'inbox_$kind' : 'inboxUnknown';

/// The page a notification is about, or null when there is nothing to open.
String? noticeRoute(String kind, String resourceId) {
  if (!RegExp(r'^[A-Za-z0-9-]{1,64}$').hasMatch(resourceId)) return null;
  return switch (kind) {
    'message_received' => '/conversation/$resourceId',
    'saved_search_match' => '/details/$resourceId',
    'payment_due_reminder' => '/tenancy/rent/$resourceId',
    _ when kind.startsWith('viewing_') => '/viewings/$resourceId',
    _ when kind.startsWith('offer_') => '/offers/$resourceId',
    _ when kind.startsWith('maintenance_') => '/tenancy/maintenance/$resourceId',
    'contract_version_reviewed' ||
    'demo_tenancy_active' ||
    'tenancy_active' ||
    'demo_renewal_draft' ||
    'renewal_draft' ||
    'renewal_proposed' ||
    'renewal_responded' ||
    'lease_expiry_reminder' => '/contracts/$resourceId',
    _ => null,
  };
}

String _when(DateTime time) {
  final t = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)}  ${two(t.hour)}:${two(t.minute)}';
}

/// The real notification inbox from the backend, opened from Profile.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  final _items = <InboxNotice>[];
  String? _next;
  InboxPreferences? _prefs;
  bool _unreadOnly = false, _loading = true, _loadingMore = false;
  String? _errorKey;

  AuthController get _auth => ref.read(authControllerProvider.notifier);

  Future<T> _call<T>(Future<T> Function(PrivateInboxRepository inbox) action) =>
      _auth.authenticated((account) => action(PrivateInboxRepository(account)));

  @override
  void initState() {
    super.initState();
    if (_auth.isConnected) {
      Future.microtask(() {
        _load();
        _loadPrefs();
      });
    } else {
      _loading = false;
    }
  }

  Future<void> _load({bool more = false}) async {
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
      }
      _errorKey = null;
    });
    try {
      final page = await _call((inbox) => inbox.list(unreadOnly: _unreadOnly, cursor: more ? _next : null));
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _next = page.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'inboxLoadFailed');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await _call((inbox) => inbox.getPreferences());
      if (mounted) setState(() => _prefs = prefs);
    } catch (_) {
      // Preferences are optional; the list still works without them.
    }
  }

  Future<void> _savePrefs(InboxPreferences next) async {
    final previous = _prefs;
    setState(() => _prefs = next);
    try {
      final saved = await _call((inbox) => inbox.savePreferences(next));
      if (mounted) setState(() => _prefs = saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _prefs = previous);
      _toast('inboxPreferencesFailed');
    }
  }

  Future<void> _markRead(InboxNotice notice) async {
    if (notice.readAt != null) return;
    try {
      final readAt = await _call((inbox) => inbox.markRead(notice.id));
      if (!mounted) return;
      setState(() {
        final i = _items.indexWhere((n) => n.id == notice.id);
        if (i >= 0) {
          if (_unreadOnly) {
            _items.removeAt(i);
          } else {
            _items[i] = notice.withReadAt(readAt);
          }
        }
      });
    } catch (_) {
      if (mounted) _toast('inboxReadFailed');
    }
  }

  Future<void> _markAll() async {
    if (_items.isEmpty) return;
    try {
      await _call((inbox) => inbox.markAllRead(_items.first.id));
      if (mounted) await _load();
    } catch (_) {
      if (mounted) _toast('inboxReadAllFailed');
    }
  }

  void _toast(String key) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  Future<void> _openPreferences() async {
    if (_prefs == null) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.sand,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final prefs = _prefs!;
          Widget row(String key, bool value, ValueChanged<bool> onChanged) => Row(
            children: [
              Expanded(child: Text(context.t(key), style: context.type.cardTitleMedium)),
              Switch(
                value: value,
                activeTrackColor: AppColors.green,
                onChanged: (v) async {
                  onChanged(v);
                  setSheetState(() {});
                },
              ),
            ],
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.screenPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('inboxPreferencesTitle'), style: context.type.cardTitle),
                  const SizedBox(height: 2),
                  Text(context.t('inboxPreferencesHint'), style: context.type.small),
                  const SizedBox(height: 10),
                  row('inboxViewingReminders', prefs.viewingReminders, (v) => _savePrefs(prefs.copyWith(viewingReminders: v))),
                  row('inboxSavedSearchAlerts', prefs.savedSearchAlerts, (v) => _savePrefs(prefs.copyWith(savedSearchAlerts: v))),
                  row(
                    'inboxPaymentDueReminders',
                    prefs.paymentDueReminders,
                    (v) => _savePrefs(prefs.copyWith(paymentDueReminders: v)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tile(InboxNotice n) {
    final unread = n.readAt == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        onTap: () {
          _markRead(n);
          final route = noticeRoute(n.kind, n.resourceId);
          if (route != null) context.push(route);
        },
        child: InfoCard(
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: unread ? AppColors.green : Colors.transparent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t(_kindKey(n.kind)),
                      style: unread ? context.type.cardTitle : context.type.cardTitleMedium.copyWith(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 3),
                    LtrText(_when(n.createdAt), style: context.type.small),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connected = _auth.isConnected;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(
        title: context.t('hubNotifications'),
        actions: [
          if (connected)
            IconButton(
              tooltip: context.t('inboxPreferencesTitle'),
              onPressed: _prefs == null ? null : _openPreferences,
              icon: const Icon(Icons.tune),
            ),
          if (connected && _items.any((n) => n.readAt == null))
            IconButton(
              tooltip: context.t('markAllRead'),
              onPressed: _markAll,
              icon: const Icon(Icons.done_all),
            ),
        ],
      ),
      body: SafeArea(
        child: !connected
            ? EmptyState(icon: Icons.notifications_none, title: context.t('hubNotifications'), body: context.t('needsConnection'))
            : ListView(
                padding: const EdgeInsets.all(AppDimens.screenPadding),
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(context.t('inboxUnreadOnly'), style: context.type.cardTitleMedium)),
                      Switch(
                        value: _unreadOnly,
                        activeTrackColor: AppColors.green,
                        onChanged: _loading
                            ? null
                            : (v) {
                                _unreadOnly = v;
                                _load();
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator(color: AppColors.green)),
                    )
                  else if (_errorKey != null)
                    ErrorState(message: context.t(_errorKey!), onRetry: _load)
                  else if (_items.isEmpty)
                    EmptyState(icon: Icons.notifications_none, title: context.t('noNotifications'))
                  else ...[
                    for (final n in _items) _tile(n),
                    if (_next != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: SecondaryButton(
                          label: context.t('publicLoadMore'),
                          onPressed: _loadingMore ? null : () => _load(more: true),
                        ),
                      ),
                  ],
                ],
              ),
      ),
    );
  }
}
