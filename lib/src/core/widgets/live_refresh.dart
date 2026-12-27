import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/connected_call.dart';

/// Quietly asks the backend again while [child] is on screen, so what the
/// other person does shows up without a manual refresh. It rests while the
/// page is covered, its tab is hidden or the app is in the background, and
/// catches up as soon as the page is back. A failed check changes nothing.
class LiveRefresh extends ConsumerStatefulWidget {
  static const pause = Duration(seconds: 5);

  final Future<void> Function() onCheck;
  final Duration every;
  final Widget child;
  const LiveRefresh({super.key, required this.onCheck, this.every = pause, required this.child});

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
    if (_checking || !mounted || !_visible) return;
    _checking = true;
    try {
      await widget.onCheck();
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
