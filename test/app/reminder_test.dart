// Reminders that tell the truth (spec 8): at most one pending, on the
// player's own clock, planned again whenever what it would say changes, so
// a puzzle solved in the morning never gets the evening "streak at risk".
// The day itself still turns at Istanbul midnight (karar 5).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/calendar.dart';
import 'package:harfblok/progress/profile.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/notification_service.dart';

import '../helpers/app_rig.dart';

/// A reminder as the system was asked to plan it.
typedef _Planned = ({DateTime atUtc, String title, String body, String channel, String channelDesc});

/// Keeps the one pending reminder the way the system does: a new one
/// replaces it, cancelAll clears it. Permission is granted.
class _Notifications implements NotificationService {
  final planned = <_Planned>[];
  _Planned? pending;
  int cancels = 0;

  /// What [init] answers: the player had blocked 1.1's reminders.
  bool blockedBefore = false;

  @override
  Future<bool> init() async => blockedBefore;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> scheduleOnce({
    required DateTime atUtc,
    required String title,
    required String body,
    required String channelName,
    required String channelDescription,
  }) async {
    final p = (atUtc: atUtc, title: title, body: body, channel: channelName, channelDesc: channelDescription);
    planned.add(p);
    pending = p;
  }

  @override
  Future<void> cancelAll() async {
    cancels++;
    pending = null;
  }
}

final _texts = ReminderTexts(
  dailyTitle: 'New puzzle',
  dailyBody: 'ready',
  streakTitle: 'Streak at risk',
  streakBody: (n) => '$n days',
  channelName: 'Daily puzzle',
  channelDescription: 'Daily puzzle and streak reminders',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The tests run on the machine's own time zone. They start at 08:00 on
  // the device, Tuesday 24 November 2026, or the first full hour after it
  // with an evening reminder still ahead (10:00 at UTC+12 and UTC+13,
  // where Istanbul's day ends in the morning).
  final morningOnDevice = () {
    for (var h = 8; h < 32; h++) {
      final t = DateTime(2026, 11, 24, h).toUtc();
      final e = ReminderTimes.evening(t, DayKey.istanbul(t));
      if (e != null && e.isAfter(t)) return t;
    }
    throw StateError('no evening ahead in this time zone');
  }();
  var now = morningOnDevice;

  // Late on the evening of 24 November on the device: the first half hour
  // from 20:00 on at which Istanbul's day has already turned. Only west of
  // Turkey (20:00 in New York, 21:00 in London, 22:00 in Berlin); null in
  // Turkey and east of it.
  final lateWest = () {
    for (var minutes = 20 * 60; minutes < 24 * 60; minutes += 30) {
      final t = DateTime(2026, 11, 24, minutes ~/ 60, minutes % 60).toUtc();
      if (DayKey.istanbul(t) == const DayKey(2026, 11, 25)) return t;
    }
    return null;
  }();

  Future<(AppModel, _Notifications)> rig() async {
    now = morningOnDevice;
    final n = _Notifications();
    final m = await buildTestApp(notifications: n, clock: () => now);
    // A live streak: played yesterday, today's daily not done yet.
    m.profile.streak = DailyStreak(current: 4, best: 4, lastPlayed: m.today.addDays(-1));
    return (m, n);
  }

  /// Today's daily in [m]'s word language, played to its end by the greedy
  /// bot.
  Future<GameState> playDaily(AppModel m) async {
    final e = m.engine!;
    var s = await m.dailyGame();
    while (!s.isOver) {
      s = e.apply(s, greedyPlacement(e, s) ?? const EndAction()).state;
    }
    return s;
  }

  void expectEvening(_Planned p, DayKey today) {
    final local = now.toLocal();
    final at20 = DateTime(local.year, local.month, local.day, 20).toUtc();
    final cap = today.nextMidnightUtc.subtract(const Duration(hours: 2));
    expect(p.title, 'Streak at risk');
    expect(p.atUtc, at20.isBefore(cap) ? at20 : cap, reason: '20:00 on the device, 2 h before the reset at the latest');
    expect(p.atUtc.isAfter(now), isTrue);
    expect(p.atUtc.toLocal().hour, greaterThanOrEqualTo(8), reason: 'never in the night');
    // From Central Europe to UTC+11, 08:00 is still on Istanbul's same day.
    final offset = local.timeZoneOffset;
    if (offset >= const Duration(hours: 1) && offset <= const Duration(hours: 11)) {
      expect(p.atUtc.toLocal().hour, 20, reason: '20:00 sharp');
    }
  }

  void expectMorning(_Planned p, DayKey today) {
    expect(p.title, 'New puzzle');
    final local = p.atUtc.toLocal();
    expect((local.hour, local.minute), (9, 0), reason: '09:00 on the device');
    expect(p.atUtc.isBefore(today.nextMidnightUtc), isFalse, reason: 'never before the new puzzle is out');
    expect(
      p.atUtc.difference(today.nextMidnightUtc),
      lessThan(const Duration(hours: 24)),
      reason: 'the first 09:00 after it',
    );
  }

  group('the reminder', () {
    test('a live streak with today\'s daily not done: one evening reminder, at 20:00 on the device', () async {
      final (m, n) = await rig();
      expect(await m.enableNotifications(_texts), isTrue);
      expect(n.planned, hasLength(1));
      expectEvening(n.pending!, m.today);
      expect(n.pending!.body, '4 days');
      expect((n.pending!.channel, n.pending!.channelDesc), ('Daily puzzle', 'Daily puzzle and streak reminders'));
      m.dispose();
    });

    test('solving today\'s daily replaces it with tomorrow morning\'s "new puzzle"', () async {
      final (m, n) = await rig();
      await m.enableNotifications(_texts);
      final today = m.today;
      final r = await m.recordGameEnd(await playDaily(m));
      expect(r.dailyResult, isNotNull);
      await pumpEventQueue();
      expect(n.planned, hasLength(2), reason: 'planned again by the model itself');
      expectMorning(n.pending!, today);
      // A classic game changes nothing the reminder says.
      await m.recordGameEnd(finishedClassicGame(m));
      await pumpEventQueue();
      expect(n.planned, hasLength(2));
      m.dispose();
    });

    test('after the evening has passed, the next one is tomorrow morning', () async {
      final (m, n) = await rig();
      final today = m.today;
      now = today.nextMidnightUtc.subtract(const Duration(hours: 1)); // 23:00 in Istanbul
      await m.enableNotifications(_texts);
      expect(n.planned, hasLength(1));
      expectMorning(n.pending!, today);
      m.dispose();
    });

    test(
      "late in the evening west of Turkey, once Istanbul's day has turned: the device's next evening",
      () async {
        final (m, n) = await rig();
        now = lateWest!;
        final today = m.today;
        expect(today, const DayKey(2026, 11, 25), reason: "the 25th's puzzle is out; the device is still on the 24th");
        m.profile.streak = DailyStreak(current: 4, best: 4, lastPlayed: today.addDays(-1));
        await m.enableNotifications(_texts);
        final at20 = DateTime(2026, 11, 25, 20).toUtc();
        final cap = today.nextMidnightUtc.subtract(const Duration(hours: 2));
        final want = at20.isBefore(cap) ? at20 : cap;
        if (want.toLocal().hour < 8) {
          expectMorning(n.pending!, today); // UTC-12: two hours before the reset is 07:00 there
        } else {
          final p = n.pending!;
          expect(p.title, 'Streak at risk', reason: 'not the morning after the puzzle has gone');
          expect(p.atUtc, want, reason: '20:00 tomorrow on the device, 2 h before the reset at the latest');
          expect(p.atUtc.isAfter(now), isTrue);
          final local = p.atUtc.toLocal();
          expect((local.year, local.month, local.day), (2026, 11, 25));
        }
        m.dispose();
      },
      skip: lateWest == null ? "Istanbul's day never turns before midnight on this device" : false,
    );

    test("the streak is every word language's: today's puzzle in another language keeps it safe", () async {
      final (m, n) = await rig();
      final today = m.today;
      await m.enableNotifications(_texts);
      expectEvening(n.pending!, today);
      await m.setWordLanguage(WordLanguage.english);
      await m.recordGameEnd(await playDaily(m));
      await pumpEventQueue();
      expectMorning(n.pending!, today);
      // Back to Turkish, whose puzzle is still open; Home plans it again.
      await m.setWordLanguage(WordLanguage.turkish);
      expect(m.dailyDoneToday, isFalse);
      await m.rescheduleReminder(_texts);
      expectMorning(n.pending!, today);
      expect(n.pending!.title, 'New puzzle', reason: 'no false "streak at risk"');
      m.dispose();
    });

    test("reminders blocked in 1.1's system settings stay off: 1.2's new channel does not bring them back", () async {
      Future<(AppModel, _Notifications)> launch({required bool blocked}) async {
        final store = JsonStore(MemoryBackend(), crash: const ConsoleCrashReporter());
        await ProfileRepository(store).saveSettings(const AppSettings(notifications: true));
        final n = _Notifications()..blockedBefore = blocked;
        final m = await buildTestApp(store: store, notifications: n, clock: () => now);
        await pumpEventQueue();
        m.profile.streak = DailyStreak(current: 4, best: 4, lastPlayed: m.today.addDays(-1));
        return (m, n);
      }

      final (m, n) = await launch(blocked: true);
      expect(m.settings.notifications, isFalse, reason: 'off, as the player had them');
      expect((await m.services.profiles.loadSettings()).notifications, isFalse, reason: 'and saved so');
      await m.rescheduleReminder(_texts);
      expect(n.planned, isEmpty);
      expect(n.pending, isNull);
      m.dispose();

      final (on, n2) = await launch(blocked: false);
      expect(on.settings.notifications, isTrue);
      await on.rescheduleReminder(_texts);
      expect(n2.planned, hasLength(1));
      on.dispose();
    });

    test('no streak to lose: "new puzzle" in the morning; a repaired streak brings the evening back', () async {
      final (m, n) = await rig();
      final today = m.today;
      m.profile.streak = DailyStreak(
        current: 9,
        best: 9,
        lastPlayed: today.addDays(-3),
        shieldMonthUsed: today.monthKey,
      );
      await m.enableNotifications(_texts);
      expectMorning(n.pending!, today);
      expect(m.repairableStreak, 9);
      await m.repairStreak();
      await pumpEventQueue();
      expectEvening(n.pending!, today);
      expect(n.pending!.body, '9 days');
      m.dispose();
    });

    test('the gift plans it again too; nothing is planned before the app has planned one', () async {
      final (m, n) = await rig();
      m.openDailyGift();
      await m.recordGameEnd(await playDaily(m));
      await pumpEventQueue();
      expect((n.planned.length, n.cancels), (0, 0), reason: 'the model has no texts yet');
      m.dispose();

      final (m2, n2) = await rig();
      await m2.enableNotifications(_texts);
      expect(m2.openDailyGift(), isNotNull);
      await pumpEventQueue();
      expect(n2.planned, hasLength(2));
      m2.dispose();
    });

    test('with reminders off, it is cancelled and stays so', () async {
      final (m, n) = await rig();
      await m.enableNotifications(_texts);
      await m.updateSettings(m.settings.copyWith(notifications: false), key: 'notifications');
      await m.rescheduleReminder(_texts);
      expect(n.cancels, 1);
      expect(n.pending, isNull);
      await m.recordGameEnd(await playDaily(m));
      await pumpEventQueue();
      expect(n.pending, isNull);
      expect(n.planned, hasLength(1), reason: 'only the one from before');
      expect(n.cancels, 2);
      m.dispose();
    });
  });

  group('times on the player\'s clock', () {
    // Tuesday 24 November 2026; the puzzle changes at 21:00 UTC.
    const today = DayKey(2026, 11, 24);
    final noonIstanbul = DateTime.utc(2026, 11, 24, 9);
    const istanbul = Duration(hours: 3), berlin = Duration(hours: 1), newYork = Duration(hours: -5);
    const tokyo = Duration(hours: 9), london = Duration.zero;

    test('evening: 20:00 there, but no later than two hours before the reset', () {
      expect(ReminderTimes.evening(noonIstanbul, today, utcOffset: istanbul), DateTime.utc(2026, 11, 24, 17));
      expect(ReminderTimes.evening(noonIstanbul, today, utcOffset: berlin), DateTime.utc(2026, 11, 24, 19));
      expect(ReminderTimes.evening(noonIstanbul, today, utcOffset: tokyo), DateTime.utc(2026, 11, 24, 11));
      // 20:00 in New York is after the reset: 14:00 there, 22:00 in Istanbul.
      expect(ReminderTimes.evening(noonIstanbul, today, utcOffset: newYork), DateTime.utc(2026, 11, 24, 19));
      // 01:00 in Tokyo, still Istanbul's 24th: no "streak at risk" at 04:00 there.
      final tokyoNight = DateTime.utc(2026, 11, 24, 16);
      expect(DayKey.istanbul(tokyoNight), today);
      expect(ReminderTimes.evening(tokyoNight, today, utcOffset: tokyo), isNull);
      expect(ReminderTimes.evening(tokyoNight, today, utcOffset: istanbul), DateTime.utc(2026, 11, 24, 17));
    });

    test("evening, late west of Turkey once Istanbul's day has turned: 20:00 on the device's next day", () {
      // The 25th's puzzle is out (21:00 UTC on the 24th) and runs until 21:00
      // UTC on the 25th; the devices are still on the 24th.
      const tomorrow = DayKey(2026, 11, 25);
      final nyLate = DateTime.utc(2026, 11, 25, 2); // 21:00 in New York
      expect(DayKey.istanbul(nyLate), tomorrow);
      expect(
        ReminderTimes.evening(nyLate, tomorrow, utcOffset: newYork),
        DateTime.utc(2026, 11, 25, 19),
        reason: '14:00 on the 25th there: two hours before the reset',
      );
      final londonLate = DateTime.utc(2026, 11, 24, 22); // 22:00 in London
      expect(ReminderTimes.evening(londonLate, tomorrow, utcOffset: london), DateTime.utc(2026, 11, 25, 19));
      final berlinLate = DateTime.utc(2026, 11, 24, 22, 30); // 23:30 in Berlin
      expect(
        ReminderTimes.evening(berlinLate, tomorrow, utcOffset: berlin),
        DateTime.utc(2026, 11, 25, 19),
        reason: '20:00 there, the cap itself',
      );
      // Before 20:00 there, this evening's still comes first: 17:00 in New York.
      expect(
        ReminderTimes.evening(DateTime.utc(2026, 11, 24, 22), tomorrow, utcOffset: newYork),
        DateTime.utc(2026, 11, 25, 1),
      );
      // Turkey keeps its 20:00: past it, nothing more this evening (the
      // model plans the morning).
      final istanbulLate = DateTime.utc(2026, 11, 24, 18); // 21:00 there
      expect(ReminderTimes.evening(istanbulLate, today, utcOffset: istanbul), DateTime.utc(2026, 11, 24, 17));
    });

    test('morning: the first 09:00 there once the new puzzle is out', () {
      expect(ReminderTimes.morning(today, utcOffset: istanbul), DateTime.utc(2026, 11, 25, 6));
      expect(ReminderTimes.morning(today, utcOffset: berlin), DateTime.utc(2026, 11, 25, 8));
      expect(
        ReminderTimes.morning(today, utcOffset: tokyo),
        DateTime.utc(2026, 11, 25, 0),
        reason: '06:00 there at the reset',
      );
      // 1.1 sent this at 01:00 in New York; now 09:00 the next morning.
      expect(ReminderTimes.morning(today, utcOffset: newYork), DateTime.utc(2026, 11, 25, 14));
    });

    test('a device on the reset\'s own 09:00 gets it then', () {
      // UTC+12: the 21:00 UTC reset is 09:00 there.
      expect(ReminderTimes.morning(today, utcOffset: const Duration(hours: 12)), DateTime.utc(2026, 11, 24, 21));
    });
  });

  testWidgets(
    'Home plans it at launch, again on every return to the app, in the channel named in the player\'s language',
    (tester) async {
      final n = _Notifications();
      final m = (await tester.runAsync(() async {
        final m = await buildTestApp(notifications: n, clock: () => DateTime.utc(2026, 11, 24, 9));
        await m.updateSettings(m.settings.copyWith(notifications: true), key: 'notifications');
        return m;
      }))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true;
      await tester.pumpWidget(HarfBlokApp(model: m, locale: const Locale('tr')));
      await tester.pump(const Duration(milliseconds: 1500));
      final tr = lookupL10n(const Locale('tr'));
      expect(n.planned, hasLength(1));
      expect((n.pending!.channel, n.pending!.channelDesc), ('Günlük bulmaca', 'Günlük bulmaca ve seri hatırlatmaları'));
      expect(n.pending!.title, tr.notifDailyTitle, reason: 'no streak yet');

      // To the background and back.
      for (final s in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
      expect(n.planned, hasLength(2));

      await tester.pumpWidget(HarfBlokApp(model: m, locale: const Locale('de')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(n.planned, hasLength(3), reason: 'planned again in the new language');
      expect((n.pending!.channel, n.pending!.channelDesc), ('Tagesrätsel', 'Erinnerungen an Tagesrätsel und Serie'));
      expect(lookupL10n(const Locale('en')).notifChannelName, 'Daily puzzle');
      expect(tester.takeException(), isNull);
      m.dispose();
    },
  );
}
