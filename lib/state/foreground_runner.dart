import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'host_background.dart';

/// Android: a foreground service with an ongoing, silent notification. It runs
/// no task of its own; it keeps the app's process (and its Firestore
/// listeners) alive with the screen locked. Elsewhere it does nothing.
class ForegroundRunner implements BackgroundRunner {
  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool _ready = false;

  void _init() {
    if (_ready) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'duel_network_event',
        channelName: 'Running tournament',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        playSound: false,
        enableVibration: false,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    _ready = true;
  }

  @override
  Future<void> start(String title, String text) async {
    if (!_supported) return;
    _init();
    // Android 13+: without it the service still runs, just without a visible
    // notification; hosting works either way.
    if (await FlutterForegroundTask.checkNotificationPermission() != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    final r = await FlutterForegroundTask.startService(
      serviceTypes: [ForegroundServiceTypes.dataSync],
      notificationTitle: title,
      notificationText: text,
    );
    if (r is ServiceRequestFailure) debugPrint('background start: ${r.error}');
  }

  @override
  Future<void> update(String title, String text) async {
    if (!_supported || !_ready) return;
    await FlutterForegroundTask.updateService(notificationTitle: title, notificationText: text);
  }

  @override
  Future<void> stop() async {
    if (!_supported || !_ready) return;
    await FlutterForegroundTask.stopService();
  }
}
