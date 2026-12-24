import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/connected_api.dart';
import '../l10n/app_localizations.dart';
import '../providers/connected_call.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import 'buttons.dart';
import 'common_widgets.dart';
import 'listing_skeleton.dart';

/// A pull-to-refresh list read page by page from the backend. Give it a new
/// key to start over with a different filter.
class PagedList<T> extends ConsumerStatefulWidget {
  final Future<({List<T> items, String? nextCursor})> Function(String? cursor) load;
  final Widget Function(BuildContext context, T item, Future<void> Function() refresh) itemBuilder;
  final IconData emptyIcon;
  final String emptyKey;
  final String deniedKey;
  final Widget? header;
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    required this.emptyIcon,
    required this.emptyKey,
    this.deniedKey = 'moderationDenied',
    this.header,
  });

  @override
  ConsumerState<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends ConsumerState<PagedList<T>> {
  final _items = <T>[];
  String? _next;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await ref.connected(() => widget.load(more ? _next : null));
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _next = page.nextCursor;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        if (error is ConnectedApiException && error.status == 403) {
          _items.clear();
          _next = null;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final denied = switch (_error) {
      ConnectedApiException(status: 403) => true,
      _ => false,
    };
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.green,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 40),
        children: [
          ?widget.header,
          if (denied)
            EmptyState(icon: Icons.lock_outline, title: context.t(widget.deniedKey))
          else ...[
            for (final item in _items) widget.itemBuilder(context, item, _load),
            if (_error != null)
              ErrorState(message: context.t('connectedAccountError'), onRetry: _load)
            else if (_items.isEmpty)
              _busy
                  ? const AdminListSkeleton()
                  : EmptyState(icon: widget.emptyIcon, title: context.t(widget.emptyKey)),
            if (_next != null)
              SecondaryButton(label: context.t('loadMore'), onPressed: _busy ? null : () => _load(more: true)),
          ],
        ],
      ),
    );
  }
}
