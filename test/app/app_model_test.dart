// App-level flows that cross the profile, the saved game and the services:
// inventory while a classic game is running, and the rewarded extras.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/progress/calendar.dart';
import 'package:harfblok/progress/missions.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/progress/summaries.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/consent_service.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/game/game_controller.dart';

import '../helpers/app_rig.dart';

// Tuesday 24 November 2026, noon in Istanbul. Tests may move the clock.
final _start = DateTime.utc(2026, 11, 24, 9);
var _now = _start;

/// Long enough for a test, short enough not to sit through the real 4 s.
const _shortWait = Duration(milliseconds: 30);

class _Rig {
  _Rig(this.model, this.ads, this.purchases, this.store, this.analytics);
  final AppModel model;
  final FakeAdsService ads;
  final FakePurchaseService purchases;
  final JsonStore store;
  final MemoryAnalytics analytics;

  /// Names of the ad events logged so far.
  List<String> get adEvents => [
    for (final (name, _) in analytics.events)
      if (name.startsWith('ad_')) name,
  ];
}

Future<_Rig> _rig({FakeAdsService? ads, ConsentService? consent}) async {
  _now = _start;
  final store = JsonStore(MemoryBackend(), crash: const ConsoleCrashReporter());
  final a = ads ?? FakeAdsService();
  final purchases = FakePurchaseService();
  final analytics = MemoryAnalytics();
  final m = await buildTestApp(
    ads: a,
    purchases: purchases,
    store: store,
    analytics: analytics,
    consent: consent,
    clock: () => _now,
  );
  return _Rig(m, a, purchases, store, analytics);
}

/// The player says no in the consent form: ads may not be requested.
class _NoConsent implements ConsentService {
  int asked = 0;
  @override
  Future<bool> gather() async {
    asked++;
    return false;
  }

  @override
  Future<bool> get privacyOptionsRequired async => true;
  @override
  Future<void> showPrivacyOptions() async {}
}

/// A streak of 9 that broke three days ago, with this month's shield spent:
/// repairable today.
DailyStreak _brokenStreak(DayKey today) =>
    DailyStreak(current: 9, best: 9, lastPlayed: today.addDays(-3), shieldMonthUsed: today.monthKey);

/// Plays the first legal placement and saves, like the game screen does.
Future<GameState> _playOneMove(AppModel m) async {
  final s = m.savedClassic!;
  for (var p = 0; p < s.hand.length; p++) {
    final piece = s.hand[p];
    if (piece == null) continue;
    final pos = Placement.positions(s.grid, piece.shape);
    if (pos.isEmpty) continue;
    final next = m.engine!.apply(s, PlaceAction(p, pos.first.x, pos.first.y)).state;
    await m.saveGame(next, null);
    return next;
  }
  fail('no legal move');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('inventory while a classic game is in progress', () {
    test('powerups added from outside the game survive the next move and a replay', () async {
      final r = await _rig();
      final m = r.model;
      m.newClassicGame();
      expect(m.savedClassic!.powerup(PowerupType.hammer), 1);

      // Store reward / gift while the game is paused on the home screen.
      m.addPowerup(PowerupType.hammer, 5);
      expect(m.profile.powerups[PowerupType.hammer], 6);
      expect(m.savedClassic!.powerup(PowerupType.hammer), 6, reason: 'usable in the running game');

      final next = await _playOneMove(m);
      expect(m.profile.powerups[PowerupType.hammer], 6, reason: 'the save must not roll the inventory back');
      expect(next.actions.whereType<GrantAction>(), hasLength(1));

      // The saved game explains its own counts: replay and JSON agree.
      final replayed = m.engine!.replay(
        seed: next.seed,
        mode: next.mode,
        startedAt: next.startedAt,
        initialPowerups: next.initialPowerups,
        actions: next.actions,
      );
      expect(replayed.powerup(PowerupType.hammer), 6);
      final loaded = await r.store.read('game_classic', GameState.fromJson);
      expect(loaded!.powerup(PowerupType.hammer), 6);
      expect(m.summarize(next).moves, 1);
    });

    test('a purchased pack reaches the running game', () async {
      final r = await _rig();
      final m = r.model;
      m.newClassicGame();
      await r.purchases.buy(AppInfo.productPowerupsSmall);
      await Future<void>.delayed(Duration.zero);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], 1 + AppInfo.powerupsSmallAmount, reason: t.name);
        expect(m.savedClassic!.powerup(t), 1 + AppInfo.powerupsSmallAmount, reason: t.name);
      }
      await _playOneMove(m);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], 1 + AppInfo.powerupsSmallAmount, reason: 'after a move: ${t.name}');
      }
    });

    test('a mission reward earned mid-game is kept', () async {
      final r = await _rig();
      final m = r.model;
      m.newClassicGame();
      m.profile
        ..missionsDay = m.today.toString()
        ..missions = [const Mission(type: MissionType.wordsOfLength, tier: MissionTier.easy, target: 1, length: 3)];
      final before = m.profile.powerups[PowerupType.refresh]!;
      final rec = m.recordMove(
        const MoveSummary(words: [WordResult('KAR', 3)], placedCells: 3, streakAfter: 1, clearedBoard: false),
      );
      expect(rec.missions, hasLength(1));
      expect(m.profile.powerups[PowerupType.refresh], before + 1);
      expect(m.savedClassic!.powerup(PowerupType.refresh), before + 1);
      await _playOneMove(m);
      expect(m.profile.powerups[PowerupType.refresh], before + 1);
    });

    test('without a running game the inventory is simply added to', () async {
      final r = await _rig();
      final m = r.model;
      expect(m.savedClassic, isNull);
      m.addPowerup(PowerupType.joker, 2);
      expect(m.profile.powerups[PowerupType.joker], 3);
      expect(m.newClassicGame().powerup(PowerupType.joker), 3);
    });
  });

  group('rewarded extras', () {
    test('daily gift: free once a day, a second one for an ad', () async {
      final r = await _rig();
      final m = r.model;
      expect(m.dailyGiftAvailable, isTrue);
      final t = m.dailyGiftType;
      final before = m.profile.powerups[t]!;
      expect(m.openDailyGift(), t);
      expect(r.ads.rewardedShown, 0, reason: 'opening is free');
      expect(m.profile.powerups[t], before + 1);
      expect(m.dailyGiftAvailable, isFalse);
      expect(m.openDailyGift(), isNull);
      expect(await m.doubleDailyGift(t), RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 1);
      expect(m.profile.powerups[t], before + 2);
      expect(r.adEvents, [AnalyticsEvent.adShown, AnalyticsEvent.adRewarded]);
    });

    test('the gift comes back the next day and rotates through the powerups', () async {
      final r = await _rig();
      final seen = {for (var d = 0; d < 3; d++) PowerupType.values[DayKey.istanbul(_now).addDays(d).dayIndex % 3]};
      expect(seen, PowerupType.values.toSet());
      r.model.openDailyGift();
      expect(r.model.profile.giftDay, r.model.today.toString());
    });

    test('streak repair: one ad brings a just-lost streak back; today continues it', () async {
      final r = await _rig();
      final m = r.model;
      final today = m.today;
      // Played up to three days ago; this month's shield is already spent.
      m.profile.streak = DailyStreak(
        current: 9,
        best: 9,
        lastPlayed: today.addDays(-3),
        shieldMonthUsed: today.monthKey,
      );
      expect(m.profile.streak.displayed(today), 0);
      expect(m.repairableStreak, 9);
      expect(await m.repairStreak(), RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 1);
      expect(m.profile.streak.displayed(today), 9);
      expect(m.repairableStreak, 0);
      final done = m.profile.streak.complete(today);
      expect(done.streak.current, 10);
      // Once a week at most.
      final lostAgain = DailyStreak(
        current: 10,
        best: 10,
        lastPlayed: today.addDays(-3),
        shieldMonthUsed: today.monthKey,
        repairWeek: done.streak.repairWeek,
      );
      expect(lostAgain.repairable(today), 0);
      expect(lostAgain.repairable(today.addDays(7)), 0, reason: 'too old by then');
    });

    test('streak repair is not offered for short, intact or long-gone streaks', () {
      final today = DayKey.istanbul(_now);
      DailyStreak s(int current, int daysAgo) => DailyStreak(
        current: current,
        best: current,
        lastPlayed: today.addDays(-daysAgo),
        shieldMonthUsed: today.monthKey,
      );
      expect(s(2, 3).repairable(today), 0, reason: 'too short to be worth an ad');
      expect(s(9, 1).repairable(today), 0, reason: 'not broken');
      expect(s(9, 2).repairable(today), 9, reason: 'missed yesterday, shield spent');
      expect(s(9, DailyStreak.repairMaxGap).repairable(today), 9);
      expect(s(9, DailyStreak.repairMaxGap + 1).repairable(today), 0);
      // With the monthly shield still available a single missed day is covered for free.
      expect(DailyStreak(current: 9, best: 9, lastPlayed: today.addDays(-2)).repairable(today), 0);
    });

    test('bonus XP levels up and its powerup reaches the running game', () async {
      final r = await _rig();
      final m = r.model;
      m.newClassicGame();
      final before = Map.of(m.profile.powerups);
      final ups = m.grantBonusXp(400); // level 1 -> 2, whose reward is a powerup
      expect(ups.map((u) => u.level), [2]);
      final t = ups.single.reward.powerup!;
      expect(m.profile.powerups[t], before[t]! + 1);
      expect(m.savedClassic!.powerup(t), before[t]! + 1);
    });
  });

  group('rewarded ads never fail silently', () {
    test('no ad within the wait: the gift double and streak repair grant nothing', () async {
      final r = await _rig(ads: FakeAdsService(ready: false, maxWait: _shortWait));
      final m = r.model;
      final t = m.openDailyGift()!;
      final gifts = m.profile.powerups[t]!;
      expect(await m.doubleDailyGift(t), RewardOutcome.unavailable);
      expect(m.profile.powerups[t], gifts);

      m.profile.streak = _brokenStreak(m.today);
      expect(await m.repairStreak(), RewardOutcome.unavailable);
      expect(m.profile.streak.displayed(m.today), 0);
      expect(m.repairableStreak, 9, reason: 'still on offer');

      expect(r.ads.rewardedShown, 0);
      expect(r.adEvents, [AnalyticsEvent.adUnavailable, AnalyticsEvent.adUnavailable], reason: 'no ad_shown');
      expect(r.analytics.events.where((e) => e.$1 == AnalyticsEvent.adUnavailable).map((e) => e.$2['placement']), [
        RewardPlacement.dailyGift.name,
        RewardPlacement.streakRepair.name,
      ]);
    });

    test('an ad that finishes loading within the wait still opens', () async {
      final r = await _rig(ads: FakeAdsService(ready: false));
      final m = r.model;
      final t = m.openDailyGift()!;
      final gifts = m.profile.powerups[t]!;
      final pending = m.doubleDailyGift(t);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(r.ads.rewardedShown, 0, reason: 'still loading');
      r.ads.readyNotifier.value = true;
      expect(await pending, RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 1);
      expect(m.profile.powerups[t], gifts + 1);
    });

    test('an ad closed early grants nothing; ad_shown is still logged, ad_rewarded is not', () async {
      final r = await _rig();
      final m = r.model;
      r.ads.earn = false;
      final t = m.openDailyGift()!;
      final gifts = m.profile.powerups[t]!;
      expect(await m.doubleDailyGift(t), RewardOutcome.closedEarly);
      expect(m.profile.powerups[t], gifts);
      m.profile.streak = _brokenStreak(m.today);
      expect(await m.repairStreak(), RewardOutcome.closedEarly);
      expect(m.profile.streak.displayed(m.today), 0);
      expect(r.ads.rewardedShown, 2);
      expect(r.adEvents, [AnalyticsEvent.adShown, AnalyticsEvent.adShown]);
    });

    test('an ad that loads after the player left stays unshown', () async {
      final r = await _rig(ads: FakeAdsService(ready: false));
      final m = r.model;
      var onScreen = true;
      final pending = m.watchRewarded(RewardPlacement.earnPowerup, stillWanted: () => onScreen);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      onScreen = false; // e.g. back out of the Shop
      r.ads.readyNotifier.value = true;
      expect(await pending, RewardOutcome.unavailable);
      expect(r.ads.rewardedShown, 0);
    });

    test('Premium owners get every reward at once, with no ad, even when none is ready', () async {
      final r = await _rig(ads: FakeAdsService(ready: false, maxWait: _shortWait));
      final m = r.model;
      m.profile.adsRemoved = true;
      for (final p in RewardPlacement.values) {
        expect(await m.watchRewarded(p), RewardOutcome.rewarded, reason: p.name);
      }
      final t = m.openDailyGift()!;
      final gifts = m.profile.powerups[t]!;
      expect(await m.doubleDailyGift(t), RewardOutcome.rewarded);
      expect(m.profile.powerups[t], gifts + 1);
      m.profile.streak = _brokenStreak(m.today);
      expect(await m.repairStreak(), RewardOutcome.rewarded);
      expect(m.profile.streak.displayed(m.today), 9);
      expect(r.ads.rewardedShown, 0);
      expect(r.adEvents, isEmpty);
    });

    test('nothing to repair: no ad is asked for', () async {
      final r = await _rig();
      expect(r.model.repairableStreak, 0);
      expect(await r.model.repairStreak(), isNull);
      expect(r.ads.rewardedShown, 0);
      expect(r.adEvents, isEmpty);
    });
  });

  group('offers follow consent', () {
    test('with consent the ad SDK starts once and the offers show', () async {
      final r = await _rig();
      expect(r.ads.initCalls, 1);
      expect(r.model.rewardOffersVisible, isTrue);
      expect(r.model.rewardedReady.value, isTrue);
    });

    test('without consent no ad SDK starts and no offer shows, except for Premium owners', () async {
      final consent = _NoConsent();
      final r = await _rig(consent: consent);
      expect(consent.asked, 1);
      expect(r.ads.initCalls, 0, reason: 'nothing is requested before consent');
      expect(r.model.rewardOffersVisible, isFalse);
      r.model.profile.adsRemoved = true;
      expect(r.model.rewardOffersVisible, isTrue, reason: 'Premium rewards need no ad');
    });

    test('where there are no ads (web) only Premium owners see the offers', () async {
      final m = await buildTestApp(ads: NoAdsService(), clock: () => _start);
      expect(m.rewardOffersVisible, isFalse);
      expect(m.rewardedReady.value, isFalse);
      m.profile.adsRemoved = true;
      expect(m.rewardOffersVisible, isTrue);
    });
  });

  group('game over rewards', () {
    test('two quick taps on 2× XP play one ad and pay once', () async {
      final r = await _rig();
      final m = r.model;
      final c = GameController(app: m, state: finishedClassicGame(m));
      addTearDown(c.dispose);
      expect(c.canDoubleXp, isTrue);
      final xp = c.endResult!.xpGained;
      final total = m.profile.totalXp;

      final first = c.doubleXp();
      expect(c.rewardBusy, isTrue);
      final second = c.doubleXp();
      expect(await second, isNull, reason: 'ignored while the first runs');
      expect(await first, RewardOutcome.rewarded);

      expect(r.ads.rewardedShown, 1);
      expect(c.rewardBusy, isFalse);
      expect(c.xpBonus, xp);
      expect(m.profile.totalXp, total + xp);
      expect(c.canDoubleXp, isFalse, reason: 'once a game');
      expect(await c.doubleXp(), isNull);
      expect(r.ads.rewardedShown, 1);
    });

    test('no ad ready: Devam Et grants nothing, says so, and stays on offer', () async {
      final r = await _rig(ads: FakeAdsService(ready: false, maxWait: _shortWait));
      final c = GameController(app: r.model, state: finishedClassicGame(r.model));
      addTearDown(c.dispose);
      expect(c.canContinue, isTrue);

      expect(await c.continueGame(), RewardOutcome.unavailable);
      expect([for (final t in c.toasts.whereType<TextToast>()) t.kind], [TextToastKind.rewardNotReady]);
      expect(c.state.continueUsed, isFalse);
      expect(c.phase, UiPhase.over);
      expect(c.canContinue, isTrue, reason: 'the player may try again');
      expect(c.rewardBusy, isFalse);
      expect(r.ads.rewardedShown, 0);
    });

    test('closing the ad early is silent and keeps Devam Et on offer', () async {
      final r = await _rig();
      r.ads.earn = false;
      final c = GameController(app: r.model, state: finishedClassicGame(r.model));
      addTearDown(c.dispose);
      expect(await c.continueGame(), RewardOutcome.closedEarly);
      expect(c.toasts, isEmpty);
      expect(c.state.continueUsed, isFalse);
      expect(c.canContinue, isTrue);
    });

    test('an ad that loads after the player left the game over stays unshown', () async {
      final r = await _rig(ads: FakeAdsService(ready: false));
      final c = GameController(app: r.model, state: finishedClassicGame(r.model));
      final pending = c.continueGame();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await c.leaveFinishedGame(); // Ana menü
      c.dispose();
      r.ads.readyNotifier.value = true;
      expect(await pending, RewardOutcome.unavailable);
      expect(r.ads.rewardedShown, 0);
      expect(c.toasts, isEmpty, reason: 'nobody left to tell');
    });
  });
}
