import 'package:flutter/foundation.dart';

import '../engine/online.dart';
import '../l10n.dart';
import 'app_state.dart';

/// Keeps the app alive in the background (Android: a foreground service with
/// an ongoing notification). Swappable for tests and for platforms without one.
abstract class BackgroundRunner {
  Future<void> start(String title, String text);
  Future<void> update(String title, String text);
  Future<void> stop();
}

/// While the host has an event running, keep the app (and so [HostSync]) alive
/// with the screen locked, so results and joins are recorded as they come in.
class HostBackground {
  final AppState app;
  final BackgroundRunner runner;

  /// Name of the event the service is running for; null = not running.
  String? _running;

  HostBackground(this.app, this.runner) {
    app.addListener(_check);
    _check();
  }

  void _check() {
    final name = runningEvent(app.tournaments)?.name;
    if (name == _running) return;
    final was = _running;
    _running = name;
    if (name == null) {
      _run(runner.stop());
    } else if (was == null) {
      _run(runner.start(S.t.bgTitle(name), S.t.bgText));
    } else {
      _run(runner.update(S.t.bgTitle(name), S.t.bgText));
    }
  }

  /// The service is a nicety: a platform refusal must never break hosting.
  void _run(Future<void> f) => f.catchError((Object e) => debugPrint('background: $e'));

  void dispose() {
    app.removeListener(_check);
    if (_running != null) {
      _running = null;
      _run(runner.stop());
    }
  }
}
