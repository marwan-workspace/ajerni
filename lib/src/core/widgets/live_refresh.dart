import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/connected_api.dart';
import '../providers/connected_call.dart';

/// Keep older pages only when the new first page still joins the loaded
/// timeline. After a burst of new entries the new cursor closes the gap.
({List<T> items, String? nextCursor}) mergeLivePage<T>(
  List<T> loaded,
  String? cursor,
  ({List<T> items, String? nextCursor}) page,
  String Function(T) id,
) {
  if (page.nextCursor == null || page.items.isEmpty) return page;
  final boundary = id(page.items.last);
  final end = loaded.indexWhere((item) => id(item) == boundary);
  if (end < 0) return page;
  final newest = page.items.map(id).toSet();
  return (
    items: [
      ...page.items,
      for (final item in loaded.skip(end + 1))
        if (!newest.contains(id(item))) item,
    ],
    nextCursor: cursor,
  );
}

/// Quietly asks the backend again while [child] is on screen, so what the
/// other person does shows up without a manual refresh. It rests while the
/// page is covered, its tab is hidden or the app is in the background, and
/// catches up as soon as the page is back. Transient failures keep the page.
class LiveRefresh extends ConsumerStatefulWidget {
  static const pause = Duration(seconds: 5);

  final Future<void> Function() onCheck;
  final ValueChanged<ConnectedApiException>? onUnavailable;
  final Duration every;
  final Widget child;
  const LiveRefresh({super.key, required this.onCheck, this.onUnavailable, this.every = pause, required this.child});

  @override
  ConsumerState<LiveRefresh> createState() => _LiveRefreshState();
}

class _LiveRefreshState extends ConsumerState<LiveRefresh> with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = false;
  bool _seen = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled && (ModalRoute.isCurrentOf(context) ?? true);
    if (visible == _visible) return;
    _visible = visible;
    // The page loads itself the first time, so only a return checks at once.
    _schedule(now: _seen);
    _seen = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _schedule(now: state == AppLifecycleState.resumed);

  void _schedule({bool now = false}) {
    _timer?.cancel();
    _timer = null;
    final state = WidgetsBinding.instance.lifecycleState;
    if (!_visible || !ref.isConnected || (state != null && state != AppLifecycleState.resumed)) return;
    _timer = Timer.periodic(widget.every, (_) => _check());
    if (now) Future.microtask(_check);
  }

  Future<void> _check() async {
    if (_checking || !mounted || !_visible || _timer == null) return;
    _checking = true;
    try {
      await widget.onCheck();
    } on ConnectedApiException catch (error) {
      if (mounted && (error.status == 403 || error.status == 404)) widget.onUnavailable?.call(error);
    } catch (_) {
      // The page keeps what it shows; the next check may work.
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
