import 'dart:async';
import 'package:flutter/widgets.dart';

/// Quietly re-loads a screen's data so changes (new photos, posts, ratings…)
/// show up without the student having to refresh:
///  - every [every] while the screen is visible
///  - right away when the app / browser tab comes back to the front
///
/// [isVisible] should return false when another page is on top, so hidden
/// screens don't keep calling the server.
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
      // no internet for a moment: keep showing what we have, try again next time
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
  }
}

/// True when this screen's page is the one on top (not covered by another page).
bool isOnTop(State s) => s.mounted && (ModalRoute.of(s.context)?.isCurrent ?? true);
