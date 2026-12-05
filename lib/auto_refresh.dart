import 'dart:async';
import 'package:flutter/widgets.dart';

class AutoRefresher {
  final Duration every;
  final Future<void> Function() refresh;
  final bool Function() isVisible;
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _busy = false;

  AutoRefresher({required this.every, required this.refresh, required this.isVisible}) {
    _timer = Timer.periodic(every, (_) => run());
    _lifecycle = AppLifecycleListener(onResume: run);
  }

  Future<void> run() async {
    if (_busy || !isVisible()) return;
    _busy = true;
    try {
      await refresh();
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
  }
}

bool isOnTop(State s) => s.mounted && (ModalRoute.of(s.context)?.isCurrent ?? true);
