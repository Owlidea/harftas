import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'crash_reporter.dart';

/// Local reminders (spec 8): at most one pending at a time, only with
/// permission.
abstract interface class NotificationService {
  /// Starts the plugin. True when the player had blocked 1.1's reminders in
  /// the system settings (its old channel was set to none): the app then
  /// turns its own reminder setting off, so 1.2's new channel does not bring
  /// back what they turned off.
  Future<bool> init();
  Future<bool> requestPermission();

  /// Replaces any pending reminder with a single one at [atUtc]. On Android
  /// it goes to the reminders channel, shown in system settings as
  /// [channelName] with [channelDescription].
  Future<void> scheduleOnce({
    required DateTime atUtc,
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
  });
  Future<void> cancelAll();
}

class NoopNotifications implements NotificationService {
  @override
  Future<bool> init() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> scheduleOnce({
    required DateTime atUtc,
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
  }) async {}
  @override
  Future<void> cancelAll() async {}
}

class LocalNotifications implements NotificationService {
  LocalNotifications({required this.crash});
  final CrashReporter crash;
  final _plugin = FlutterLocalNotificationsPlugin();
  static const _id = 1;

  /// The reminders channel. 1.1's ([_oldChannelId]) was named in Turkish
  /// for everyone and kept that name, so 1.2 uses a new one, named in the
  /// player's language (and renamed with it), and removes the old one.
  static const _channelId = 'daily_v2';
  static const _oldChannelId = 'daily';

  /// The Android side of the plugin; null on iOS.
  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    final android = _android;
    if (android == null) return false;
    // Read before it goes: a player who blocked 1.1's reminders in the
    // system settings set its channel to none. Deleting it forgets that.
    var blocked = false;
    try {
      final channels = await android.getNotificationChannels() ?? const <AndroidNotificationChannel>[];
      blocked = channels.any((c) => c.id == _oldChannelId && c.importance == Importance.none);
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'notification channels');
    }
    try {
      await android.deleteNotificationChannel(channelId: _oldChannelId);
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'old notification channel');
    }
    return blocked;
  }

  @override
  Future<bool> requestPermission() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await _plugin
                .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
                ?.requestPermissions(alert: true, sound: true) ??
            false;
      }
      return await _android?.requestNotificationsPermission() ?? false;
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'notification permission');
      return false;
    }
  }

  @override
  Future<void> scheduleOnce({
    required DateTime atUtc,
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
  }) async {
    try {
      await _plugin.cancelAll();
      // Made (or renamed in the player's language) before anything is
      // planned in it: Android 8+ drops a notification whose channel does
      // not exist, and the plugin creates one only as a notification is
      // shown, never to update a missing one.
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(_channelId, channelName, description: channelDescription),
      );
      await _plugin.zonedSchedule(
        id: _id,
        scheduledDate: tz.TZDateTime.from(atUtc, tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
      );
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'schedule notification');
    }
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
