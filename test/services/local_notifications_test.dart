// The reminders on Android (spec 8). 1.2 moved them to a new channel,
// 'daily_v2', named in the player's language. Android 8+ drops a
// notification whose channel does not exist, and the plugin makes one only
// as a notification is shown (never when asked to update a missing one), so
// the channel is created, or renamed, before every reminder is planned. 1.1's
// Turkish 'daily' channel is removed, but read first: a player who blocked
// it in the system settings is told apart, so the app can keep their
// reminders off.
//
// The plugin's method channel is scripted; no device is reached.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/notification_service.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

/// A channel as Android lists it ([importance] 0 is blocked, 3 the default).
Map<String, Object?> _listed(String id, {required int importance}) => {
  'id': id,
  'name': 'Günlük bulmaca',
  'description': null,
  'groupId': null,
  'showBadge': true,
  'importance': importance,
  'bypassDnd': false,
  'playSound': true,
  'enableLights': false,
  'enableVibration': true,
  'vibrationPattern': null,
  'ledColor': 0,
  'audioAttributesUsage': 5,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late List<Map<String, Object?>> channels;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance = AndroidFlutterLocalNotificationsPlugin();
    calls = [];
    channels = [];
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'getNotificationChannels' => channels,
        _ => null,
      };
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  List<String> methods() => [for (final c in calls) c.method];

  Future<void> plan(LocalNotifications n, {String name = 'Daily puzzle', String desc = 'Daily puzzle and streak reminders'}) =>
      n.scheduleOnce(
        atUtc: DateTime.now().toUtc().add(const Duration(hours: 3)),
        title: 'Streak at risk',
        body: '4 days',
        channelName: name,
        channelDescription: desc,
      );

  test('every reminder is planned in a channel made, or renamed, just before', () async {
    final n = LocalNotifications(crash: const ConsoleCrashReporter());
    await n.init();
    calls.clear();
    await plan(n);
    expect(methods(), ['cancelAll', 'createNotificationChannel', 'zonedSchedule']);
    final made = calls[1].arguments as Map;
    expect((made['id'], made['name'], made['description']), (
      'daily_v2',
      'Daily puzzle',
      'Daily puzzle and streak reminders',
    ));
    final details = (calls[2].arguments as Map)['platformSpecifics'] as Map;
    expect(details['channelId'], 'daily_v2');
    expect(
      details['channelAction'],
      AndroidNotificationChannelAction.createIfNotExists.index,
      reason: "'update' on a channel that does not exist yet makes none, and the reminder is dropped",
    );

    // In German now: the same channel, renamed.
    calls.clear();
    await plan(n, name: 'Tagesrätsel', desc: 'Erinnerungen an Tagesrätsel und Serie');
    final renamed = calls[1].arguments as Map;
    expect((renamed['id'], renamed['name']), ('daily_v2', 'Tagesrätsel'));
  });

  test("1.1's channel is removed; blocked there, init says so", () async {
    final n = LocalNotifications(crash: const ConsoleCrashReporter());
    channels = [_listed('daily', importance: 3)];
    expect(await n.init(), isFalse, reason: 'on in 1.1');
    expect(methods(), containsAllInOrder(['initialize', 'getNotificationChannels', 'deleteNotificationChannel']));
    expect(calls.last.arguments, 'daily');

    calls.clear();
    channels = [_listed('daily', importance: 0), _listed('daily_v2', importance: 3)];
    expect(await n.init(), isTrue, reason: 'blocked in the system settings');
    expect(calls.last.method, 'deleteNotificationChannel');

    channels = [_listed('daily_v2', importance: 0)];
    expect(await n.init(), isFalse, reason: "1.2's own channel blocked is the system's business: nothing planned shows");

    channels = [];
    expect(await n.init(), isFalse, reason: 'a later launch: the old channel is gone');
  });
}
