// App-level flows that cross the profile, the saved game and the services:
// inventory while a classic game is running, the starting power-ups, the
// daily free power-ups, the rewarded extras and the store.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/progress/calendar.dart';
import 'package:harfblok/progress/missions.dart';
import 'package:harfblok/progress/profile.dart';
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

Future<_Rig> _rig({FakeAdsService? ads, ConsentService? consent, FakePurchaseService? purchases}) async {
  _now = _start;
  final store = JsonStore(MemoryBackend(), crash: const ConsoleCrashReporter());
  final a = ads ?? FakeAdsService();
  purchases ??= FakePurchaseService();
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('inventory while a classic game is in progress', () {
    test('powerups added from outside the game survive the next move and a replay', () async {
      final r = await _rig();
      final m = r.model;
      final start = m.profile.powerups[PowerupType.hammer]!;
      m.newClassicGame();
      expect(m.savedClassic!.powerup(PowerupType.hammer), start);

      // Store reward / gift while the game is paused on the home screen.
      m.addPowerup(PowerupType.hammer, 5);
      expect(m.profile.powerups[PowerupType.hammer], start + 5);
      expect(m.savedClassic!.powerup(PowerupType.hammer), start + 5, reason: 'usable in the running game');

      final next = await playOneMove(m);
      expect(m.profile.powerups[PowerupType.hammer], start + 5, reason: 'the save must not roll the inventory back');
      expect(next.actions.whereType<GrantAction>(), hasLength(1));

      // The saved game explains its own counts: replay and JSON agree.
      final replayed = m.engine!.replay(
        seed: next.seed,
        mode: next.mode,
        startedAt: next.startedAt,
        initialPowerups: next.initialPowerups,
        actions: next.actions,
      );
      expect(replayed.powerup(PowerupType.hammer), start + 5);
      final loaded = await r.store.read('game_classic', GameState.fromJson);
      expect(loaded!.powerup(PowerupType.hammer), start + 5);
      expect(m.summarize(next).moves, 1);
    });

    test('a purchased pack reaches the running game', () async {
      final r = await _rig();
      final m = r.model;
      final start = Map.of(m.profile.powerups);
      m.newClassicGame();
      expect(await m.buy(AppInfo.productPowerupsSmall, entry: 'store'), PurchaseOutcome.purchased);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], start[t]! + AppInfo.powerupsSmallAmount, reason: t.name);
        expect(m.savedClassic!.powerup(t), start[t]! + AppInfo.powerupsSmallAmount, reason: t.name);
      }
      await playOneMove(m);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], start[t]! + AppInfo.powerupsSmallAmount, reason: 'after a move: ${t.name}');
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
      await playOneMove(m);
      expect(m.profile.powerups[PowerupType.refresh], before + 1);
    });

    test('without a running game the inventory is simply added to', () async {
      final r = await _rig();
      final m = r.model;
      expect(m.savedClassic, isNull);
      final start = m.profile.powerups[PowerupType.joker]!;
      m.addPowerup(PowerupType.joker, 2);
      expect(m.profile.powerups[PowerupType.joker], start + 2);
      expect(m.newClassicGame().powerup(PowerupType.joker), start + 2);
    });
  });

  group('a new player starts with 3 of each', () {
    test('a fresh install has 3 of each, and so has its first game', () async {
      final r = await _rig();
      expect(PlayerProfile.starterPowerups, 3);
      expect(r.model.profile.powerups, {for (final t in PowerupType.values) t: 3});
      final s = r.model.newClassicGame();
      for (final t in PowerupType.values) {
        expect(s.powerup(t), 3, reason: t.name);
      }
    });

    test('saved profiles keep their counts: a missing count still reads as 1', () {
      expect(PlayerProfile().powerups, {for (final t in PowerupType.values) t: PlayerProfile.starterPowerups});
      expect(PlayerProfile.fromJson({'xp': 10}).powerups, {for (final t in PowerupType.values) t: 1});
      final saved = PlayerProfile.fromJson({
        'v': 1,
        'powerups': {'refresh': 0, 'joker': 2},
      });
      expect(saved.powerups, {PowerupType.refresh: 0, PowerupType.joker: 2, PowerupType.hammer: 1});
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

  group('free power-ups: 3 a day for everyone', () {
    /// The free_powerup events logged so far.
    List<Map<String, Object?>> grants(_Rig r) => [
      for (final (name, params) in r.analytics.events)
        if (name == AnalyticsEvent.freePowerup) params,
    ];

    test('a free player gets 3, each for one ad; then nothing is asked for', () async {
      final r = await _rig();
      final m = r.model;
      expect(AdConfig.freePowerupsPerDay, 3);
      expect(m.freePowerupsLeft, 3);
      for (var i = 0; i < 3; i++) {
        expect(m.freePowerupOffered(), isTrue, reason: 'claim ${i + 1}');
        final t = m.scarcestPowerup;
        final before = m.profile.powerups[t]!;
        expect(await m.claimFreePowerup(), RewardOutcome.rewarded);
        expect(m.profile.powerups[t], before + 1, reason: 'claim ${i + 1} gives the type named before it');
        expect(m.freePowerupsLeft, 2 - i);
      }
      final inventory = Map.of(m.profile.powerups);
      expect(m.freePowerupOffered(), isFalse);
      expect(await m.claimFreePowerup(), isNull);
      expect(await m.claimFreePowerup(type: PowerupType.hammer), isNull);
      expect(r.ads.rewardedShown, 3, reason: 'no fourth ad');
      expect(m.profile.powerups, inventory, reason: 'and no fourth power-up');
      expect(grants(r), hasLength(3));
      expect(grants(r).map((p) => p['inGame']), everyElement(isFalse));
    });

    test('a Premium owner gets the same 3, at once and with no ad, even with none ready', () async {
      final r = await _rig(ads: FakeAdsService(ready: false, maxWait: _shortWait));
      final m = r.model;
      m.profile.adsRemoved = true;
      final before = m.profile.powerups.values.fold(0, (a, b) => a + b);
      for (var i = 0; i < 3; i++) {
        expect(await m.claimFreePowerup(), RewardOutcome.rewarded, reason: 'claim ${i + 1}');
      }
      expect(m.freePowerupsLeft, 0);
      expect(await m.claimFreePowerup(), isNull, reason: 'the same cap as everyone');
      expect(m.profile.powerups.values.fold(0, (a, b) => a + b), before + 3);
      expect(r.ads.rewardedShown, 0);
      expect(r.adEvents, isEmpty);
    });

    test('the budget is whole again at Istanbul midnight, and a restart keeps it', () async {
      final r = await _rig();
      final m = r.model;
      _now = DateTime.utc(2026, 11, 24, 20, 59); // 23:59 in Istanbul
      await m.claimFreePowerup();
      await m.claimFreePowerup();
      expect(m.freePowerupsLeft, 1);

      final again = await buildTestApp(store: r.store, clock: () => _now);
      expect(again.freePowerupsLeft, 1, reason: 'saved with the profile');
      again.dispose();

      _now = DateTime.utc(2026, 11, 24, 21, 1); // 00:01 the next day in Istanbul, still the 24th in UTC
      expect(m.freePowerupsLeft, 3);
      expect(await m.claimFreePowerup(), RewardOutcome.rewarded);
      expect(m.freePowerupsLeft, 2);
      expect(m.profile.freePowerupDay, '2026-11-25');
    });

    test('closed early or no ad at all: nothing granted, nothing used', () async {
      final r = await _rig(ads: FakeAdsService(ready: false, maxWait: _shortWait));
      final m = r.model;
      final inventory = Map.of(m.profile.powerups);
      expect(await m.claimFreePowerup(), RewardOutcome.unavailable);
      r.ads
        ..readyNotifier.value = true
        ..earn = false;
      expect(await m.claimFreePowerup(), RewardOutcome.closedEarly);
      expect(m.profile.powerups, inventory);
      expect(m.freePowerupsLeft, 3);
      expect(grants(r), isEmpty);
      expect(r.adEvents, [AnalyticsEvent.adUnavailable, AnalyticsEvent.adShown]);
    });

    test('the type granted is the one named before the ad, even if the inventory changes meanwhile', () async {
      final r = await _rig(ads: FakeAdsService(ready: false));
      final m = r.model;
      m.profile.powerups
        ..[PowerupType.refresh] = 2
        ..[PowerupType.joker] = 0
        ..[PowerupType.hammer] = 0;
      final named = m.scarcestPowerup;
      expect(named, PowerupType.joker, reason: 'ties go in enum order');
      final pending = m.claimFreePowerup();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      m.addPowerup(PowerupType.joker, 2); // e.g. a mission reward while the ad loads
      expect(m.scarcestPowerup, PowerupType.hammer);
      r.ads.readyNotifier.value = true;
      expect(await pending, RewardOutcome.rewarded);
      expect(m.profile.powerups, {PowerupType.refresh: 2, PowerupType.joker: 3, PowerupType.hammer: 0});
      expect(grants(r).single, {'type': 'joker', 'inGame': false});

      expect(await m.claimFreePowerup(type: PowerupType.refresh), RewardOutcome.rewarded);
      expect(m.profile.powerups[PowerupType.refresh], 3, reason: 'an asked-for type wins');
    });

    test('two claims at once play one ad and use one of the day', () async {
      final r = await _rig(ads: FakeAdsService(ready: false));
      final m = r.model;
      final first = m.claimFreePowerup();
      expect(await m.claimFreePowerup(), isNull, reason: 'ignored while the first runs');
      r.ads.readyNotifier.value = true;
      expect(await first, RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 1);
      expect(m.freePowerupsLeft, 2);
      expect(await m.claimFreePowerup(), RewardOutcome.rewarded, reason: 'free again once it is done');
    });

    test('inside a running game a free player takes it with the same opt-in ad, from the same budget', () async {
      final r = await _rig();
      final m = r.model;
      expect(AdConfig.rewardedInGame, isTrue);
      m.newClassicGame();
      final before = m.savedClassic!.powerup(PowerupType.hammer);
      expect(m.freePowerupOffered(inGame: true), isTrue);
      expect(r.ads.rewardedShown, 0, reason: 'nothing before the tap');

      expect(await m.claimFreePowerup(type: PowerupType.hammer, inGame: true), RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 1);
      expect(m.savedClassic!.powerup(PowerupType.hammer), before + 1, reason: 'in the running game at once');
      await playOneMove(m);
      expect(m.profile.powerups[PowerupType.hammer], before + 1, reason: 'kept after the next move');
      expect(m.freePowerupsLeft, 2, reason: 'one budget with the Shop');
      expect(grants(r).single, {'type': 'hammer', 'inGame': true});
    });

    test('with AdConfig.rewardedInGame off only Premium owners take it inside a game', () async {
      final r = await _rig();
      final m = r.model..rewardedInGame = false;
      m.newClassicGame();
      expect(m.freePowerupOffered(inGame: true), isFalse);
      expect(await m.claimFreePowerup(inGame: true), isNull);
      expect(r.ads.rewardedShown, 0);
      expect(r.adEvents, isEmpty, reason: 'no ad inside a running game');
      expect(m.freePowerupOffered(), isTrue, reason: 'the Shop still offers it');

      m.profile.adsRemoved = true;
      expect(m.freePowerupOffered(inGame: true), isTrue);
      expect(await m.claimFreePowerup(inGame: true), RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 0);
      expect(m.freePowerupsLeft, 2);
    });

    test('without consent nothing is asked for; Premium owners still get theirs', () async {
      final r = await _rig(consent: _NoConsent());
      final m = r.model;
      expect(m.freePowerupOffered(), isFalse);
      expect(await m.claimFreePowerup(), isNull);
      expect(r.adEvents, isEmpty);
      expect(m.freePowerupsLeft, 3);
      m.profile.adsRemoved = true;
      expect(await m.claimFreePowerup(), RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 0);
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

  group('the store', () {
    List<Map<String, Object?>> purchaseEvents(_Rig r) => [
      for (final (name, params) in r.analytics.events)
        if (name == AnalyticsEvent.purchase) params,
    ];

    test('products and prices are fetched at launch, ready for any offer', () async {
      final r = await _rig();
      final m = r.model;
      expect(m.productsLoaded, isTrue);
      expect(m.productsLoading, isFalse);
      expect(m.products.map((p) => p.id), [
        AppInfo.productRemoveAds,
        AppInfo.productPowerupsSmall,
        AppInfo.productPowerupsLarge,
      ]);
      expect(m.priceOf(AppInfo.productPowerupsSmall), '₺19,99');
      expect(m.productFor(AppInfo.productPowerupsLarge)!.amount, 49.99);
      expect(m.productFor(AppInfo.productPowerupsLarge)!.currencyCode, 'TRY');
      expect(m.priceOf('not_sold'), isNull);
    });

    test('a refresh tells listeners; an empty answer keeps the prices found before', () async {
      final r = await _rig();
      final m = r.model;
      var heard = 0;
      m.addListener(() => heard++);
      r.purchases.catalog = const [];
      await m.refreshProducts();
      expect(heard, 1, reason: 'a screen hears that the fetch ended');
      expect(m.priceOf(AppInfo.productPowerupsSmall), '₺19,99', reason: 'a blip offline hides nothing');

      r.purchases.catalog = const [
        StoreProduct(AppInfo.productPowerupsSmall, '₺24,99', amount: 24.99, currencyCode: 'TRY'),
      ];
      await m.refreshProducts();
      expect(m.priceOf(AppInfo.productPowerupsSmall), '₺24,99', reason: 'fresh prices replace the old');
      expect(m.priceOf(AppInfo.productRemoveAds), isNull);
    });

    test('a store with nothing to sell is loaded, and empty', () async {
      final r = await _rig(purchases: FakePurchaseService(catalog: const []));
      expect(r.model.productsLoaded, isTrue);
      expect(r.model.products, isEmpty);
    });

    test('a refresh while one runs joins it', () async {
      final r = await _rig();
      final gate = Completer<void>();
      r.purchases.hold = gate.future;
      final first = r.model.refreshProducts();
      expect(r.model.refreshProducts(), same(first));
      expect(r.model.productsLoading, isTrue);
      gate.complete();
      await first;
      expect(r.model.productsLoading, isFalse);
    });

    test('each purchase is logged with its entry and outcome; only a purchase grants', () async {
      final r = await _rig();
      final m = r.model;
      final start = Map.of(m.profile.powerups);
      for (final outcome in [PurchaseOutcome.cancelled, PurchaseOutcome.pending, PurchaseOutcome.failed]) {
        r.purchases.nextOutcome = outcome;
        expect(await m.buy(AppInfo.productPowerupsSmall, entry: 'store'), outcome);
        await Future<void>.delayed(Duration.zero);
        expect(m.profile.powerups, start, reason: '${outcome.name} grants nothing');
      }
      r.purchases.nextOutcome = PurchaseOutcome.purchased;
      expect(await m.buy(AppInfo.productPowerupsLarge, entry: 'refill'), PurchaseOutcome.purchased);
      await Future<void>.delayed(Duration.zero);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], start[t]! + AppInfo.powerupsLargeAmount, reason: t.name);
      }
      expect(purchaseEvents(r), [
        {'product': AppInfo.productPowerupsSmall, 'entry': 'store', 'outcome': 'cancelled'},
        {'product': AppInfo.productPowerupsSmall, 'entry': 'store', 'outcome': 'pending'},
        {'product': AppInfo.productPowerupsSmall, 'entry': 'store', 'outcome': 'failed'},
        {'product': AppInfo.productPowerupsLarge, 'entry': 'refill', 'outcome': 'purchased'},
      ]);
    });

    test('one purchase at a time: a second tap asks the store nothing', () async {
      final r = await _rig();
      final m = r.model;
      final gate = Completer<void>();
      r.purchases.hold = gate.future;
      final first = m.buy(AppInfo.productPowerupsLarge, entry: 'store');
      expect(m.purchasing, AppInfo.productPowerupsLarge);
      expect(await m.buy(AppInfo.productPowerupsSmall, entry: 'store'), PurchaseOutcome.cancelled);
      expect(r.purchases.buyCalls, 1);
      gate.complete();
      expect(await first, PurchaseOutcome.purchased);
      expect(m.purchasing, isNull);
      expect(purchaseEvents(r), hasLength(1), reason: 'the ignored tap is not a purchase');
    });

    test('a store that throws is a failed purchase', () async {
      final r = await _rig(purchases: _ThrowingPurchases());
      expect(await r.model.buy(AppInfo.productRemoveAds, entry: 'store'), PurchaseOutcome.failed);
      expect(r.model.purchasing, isNull);
      expect(r.model.profile.adsRemoved, isFalse);
      expect(await r.model.restorePurchases(), RestoreOutcome.failed);
    });

    test('restore says whether Premium came back, or that the store was not reached', () async {
      final r = await _rig();
      final m = r.model;
      expect(await m.restorePurchases(), RestoreOutcome.none);
      expect(m.profile.adsRemoved, isFalse);

      r.purchases.owned.add(AppInfo.productRemoveAds); // bought on another device
      final gate = Completer<void>();
      r.purchases.hold = gate.future;
      final restoring = m.restorePurchases();
      expect(m.restorePurchases(), same(restoring), reason: 'a second tap joins the first');
      gate.complete();
      expect(await restoring, RestoreOutcome.premium);
      await Future<void>.delayed(Duration.zero);
      expect(m.profile.adsRemoved, isTrue);

      r.purchases.restoreFails = true;
      expect(await m.restorePurchases(), RestoreOutcome.failed);
    });
  });

  group('Harf Kombo Premium', () {
    List<Map<String, Object?>> events(_Rig r, String name) => [
      for (final (n, params) in r.analytics.events)
        if (n == name) params,
    ];

    /// [start] with [n] more of each power-up.
    Map<PowerupType, int> plusEach(Map<PowerupType, int> start, int n) => {
      for (final t in PowerupType.values) t: start[t]! + n,
    };

    /// A profile from 1.1 in a fresh store: Premium bought then, before its
    /// theme and welcome gift existed.
    Future<JsonStore> ownerFromBefore() async {
      final store = JsonStore(MemoryBackend(), crash: const ConsoleCrashReporter());
      await ProfileRepository(store).saveProfile(PlayerProfile()..adsRemoved = true);
      return store;
    }

    test('bought: no ads, the Royal theme and 5 of each, once however often the store says it again', () async {
      final r = await _rig();
      final m = r.model;
      final start = Map.of(m.profile.powerups);
      expect(m.profile.unlockedThemes, isNot(contains(PremiumPerks.themeId)));
      expect(m.premiumWelcomePending, isFalse);

      expect(await m.buy(AppInfo.productRemoveAds, entry: 'store'), PurchaseOutcome.purchased);
      // On as the purchase returns, whoever says how it went finds it.
      expect(m.profile.adsRemoved, isTrue);
      expect(m.profile.unlockedThemes, contains(PremiumPerks.themeId));
      expect(m.profile.premiumWelcomeGiven, isTrue);
      expect(m.profile.powerups, plusEach(start, PremiumPerks.welcomeEach));
      expect(m.premiumWelcomePending, isTrue);

      // The store says it again and again: three restores, its grants.
      for (var i = 0; i < 3; i++) {
        expect(await m.restorePurchases(), RestoreOutcome.premium);
        await Future<void>.delayed(Duration.zero);
      }
      expect(m.profile.powerups, plusEach(start, PremiumPerks.welcomeEach), reason: 'given once');
      expect(events(r, AnalyticsEvent.premiumWelcome), [
        {'each': PremiumPerks.welcomeEach},
      ]);
      expect(m.takePremiumWelcome(), isTrue);
      expect(m.takePremiumWelcome(), isFalse, reason: 'said once');

      // Saved: the next launch, with the store saying Premium, gives nothing more.
      final again = await buildTestApp(
        store: r.store,
        purchases: FakePurchaseService(grantOnInit: [AppInfo.productRemoveAds], clock: () => _now),
        clock: () => _now,
      );
      expect(again.profile.adsRemoved, isTrue);
      expect(again.profile.unlockedThemes, contains(PremiumPerks.themeId));
      expect(again.profile.powerups, plusEach(start, PremiumPerks.welcomeEach));
      expect(again.premiumWelcomePending, isFalse);
      again.dispose();
    });

    test('an owner from before 1.2 gets the theme and the gift on its first launch, offline too, once', () async {
      final store = await ownerFromBefore();
      final start = PlayerProfile().powerups;
      // The store answers nothing: offline.
      final first = await buildTestApp(
        store: store,
        purchases: FakePurchaseService(catalog: const []),
      );
      expect(first.profile.adsRemoved, isTrue);
      expect(first.profile.unlockedThemes, contains(PremiumPerks.themeId));
      expect(first.profile.powerups, plusEach(start, PremiumPerks.welcomeEach));
      expect(first.premiumWelcomePending, isTrue, reason: 'Home says it');
      first.dispose();

      final second = await buildTestApp(
        store: store,
        purchases: FakePurchaseService(grantOnInit: [AppInfo.productRemoveAds]),
      );
      expect(second.profile.powerups, plusEach(start, PremiumPerks.welcomeEach), reason: 'once per profile');
      expect(second.premiumWelcomePending, isFalse);
      second.dispose();
    });

    test('found by the store at launch: the welcome gift waits for the saved game and lands in it', () async {
      final r = await _rig();
      r.model.newClassicGame();
      final left = await playOneMove(r.model);
      expect(left.actions.whereType<GrantAction>(), isEmpty);
      r.model.dispose();

      final m = await buildTestApp(
        store: r.store,
        purchases: FakePurchaseService(grantOnInit: [AppInfo.productRemoveAds], clock: () => _now),
        clock: () => _now,
      );
      final s = m.savedClassic!;
      expect(s.seed, left.seed, reason: 'the saved game was restored');
      expect(s.actions.whereType<GrantAction>(), hasLength(1));
      for (final t in PowerupType.values) {
        expect(s.powerup(t), left.powerup(t) + PremiumPerks.welcomeEach, reason: t.name);
      }
      final next = await playOneMove(m);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], left.powerup(t) + PremiumPerks.welcomeEach, reason: 'after a move: ${t.name}');
      }
      expect(next.actions.whereType<GrantAction>(), hasLength(1));
      m.dispose();
    });

    test('a refund takes Premium and its theme away; the power-ups stay, the gift never comes twice', () async {
      final r = await _rig();
      final m = r.model;
      final start = Map.of(m.profile.powerups);
      expect(await m.buy(AppInfo.productRemoveAds, entry: 'store'), PurchaseOutcome.purchased);
      await Future<void>.delayed(Duration.zero);
      m.takePremiumWelcome();
      await m.updateSettings(m.settings.copyWith(themeId: PremiumPerks.themeId), key: 'themeId');

      r.purchases.refund(AppInfo.productRemoveAds);
      await Future<void>.delayed(Duration.zero);
      expect(m.profile.adsRemoved, isFalse);
      expect(m.profile.unlockedThemes, isNot(contains(PremiumPerks.themeId)));
      expect(m.settings.themeId, PremiumPerks.themeId, reason: 'kept for Premium coming back; the app shows classic');
      expect(m.profile.powerups, plusEach(start, PremiumPerks.welcomeEach), reason: 'what was given stays');
      expect(m.dailyGiftCount, 1);
      expect(events(r, AnalyticsEvent.premiumRevoked), hasLength(1));
      final saved = await ProfileRepository(r.store).loadProfile();
      expect((saved.adsRemoved, saved.unlockedThemes.contains(PremiumPerks.themeId)), (false, false));

      // Said again: nothing more happens.
      r.purchases.refund(AppInfo.productRemoveAds);
      await Future<void>.delayed(Duration.zero);
      expect(events(r, AnalyticsEvent.premiumRevoked), hasLength(1));

      // Bought again: Premium and the theme are back, the gift is not given again.
      expect(await m.buy(AppInfo.productRemoveAds, entry: 'store'), PurchaseOutcome.purchased);
      await Future<void>.delayed(Duration.zero);
      expect(m.profile.adsRemoved, isTrue);
      expect(m.profile.unlockedThemes, contains(PremiumPerks.themeId));
      expect(m.profile.powerups, plusEach(start, PremiumPerks.welcomeEach));
      expect(m.premiumWelcomePending, isFalse);
    });

    test('refunded before its welcome gift came: no gift, no theme', () async {
      final store = await ownerFromBefore();
      final start = PlayerProfile().powerups;
      final m = await buildTestApp(store: store, purchases: _RefundedAtLaunch());
      expect(m.profile.adsRemoved, isFalse);
      expect(m.profile.unlockedThemes, isNot(contains(PremiumPerks.themeId)));
      expect(m.profile.powerups, start);
      expect(m.profile.premiumWelcomeGiven, isFalse, reason: 'bought again, it comes then');
      expect(m.premiumWelcomePending, isFalse);
      m.dispose();
    });

    test("an owner's daily gift holds two, with no ad and no offer of a third", () async {
      final r = await _rig();
      final m = r.model;
      expect(m.dailyGiftCount, 1);
      await m.buy(AppInfo.productRemoveAds, entry: 'store');
      await Future<void>.delayed(Duration.zero);
      expect(m.dailyGiftCount, PremiumPerks.dailyGift);
      final t = m.dailyGiftType;
      final before = m.profile.powerups[t]!;
      expect(m.openDailyGift(), t);
      expect(m.profile.powerups[t], before + 2);
      expect(r.ads.rewardedShown, 0);
      expect(events(r, AnalyticsEvent.dailyGift), [
        {'type': t.name, 'count': 2},
      ]);
      expect(m.openDailyGift(), isNull, reason: 'still once a day');
      expect(m.profile.powerups[t], before + 2);
    });
  });

  group('consent and the tracking prompt wait for the tutorial; none for Premium', () {
    /// A model started the way the app starts it, over [store] (a fresh one
    /// by default: a first launch), without asking anything itself.
    Future<({AppModel m, FakeAdsService ads, _Consent consent})> launch({
      JsonStore? store,
      _Consent? consent,
      FakePurchaseService? purchases,
    }) async {
      _now = _start;
      final ads = FakeAdsService();
      final c = consent ?? _Consent();
      final m = newTestModel(ads: ads, consent: c, store: store, purchases: purchases, clock: () => _now);
      await m.init(rootBundle);
      await m.adsStarted;
      await m.purchasesStarted;
      return (m: m, ads: ads, consent: c);
    }

    /// A store holding a saved profile: [tutorialDone], [owner].
    Future<JsonStore> saved({bool tutorialDone = true, bool owner = false}) async {
      final store = JsonStore(MemoryBackend(), crash: const ConsoleCrashReporter());
      await ProfileRepository(store).saveProfile(
        PlayerProfile()
          ..tutorialDone = tutorialDone
          ..introSeen = true
          ..adsRemoved = owner,
      );
      return store;
    }

    test('a first launch asks nothing; ensureAds asks once, however often it is called', () async {
      final r = await launch();
      expect(r.consent.asked, 0, reason: 'nothing covers the intro and the tutorial');
      expect(r.ads.initCalls, 0, reason: 'no ad SDK before consent');
      expect(r.m.rewardOffersVisible, isFalse);

      await Future.wait([r.m.ensureAds(), r.m.ensureAds()]);
      await r.m.ensureAds();
      expect(r.consent.asked, 1);
      expect(r.ads.initCalls, 1);
      expect(r.m.rewardOffersVisible, isTrue);
      r.m.dispose();
    });

    test('a player past the tutorial is asked at launch, once', () async {
      final r = await launch(store: await saved());
      expect(r.consent.asked, 1);
      expect(r.ads.initCalls, 1);
      expect(r.m.rewardOffersVisible, isTrue);
      r.m.newClassicGame();
      await r.m.dailyGame();
      await r.m.ensureAds();
      expect(r.consent.asked, 1, reason: 'once per launch');
      r.m.dispose();
    });

    test('a game started before the tutorial asks, as a fallback', () async {
      final classic = await launch();
      classic.m.newClassicGame();
      await classic.m.adsStarted;
      expect(classic.consent.asked, 1);
      classic.m.dispose();

      final daily = await launch();
      await daily.m.dailyGame();
      await daily.m.adsStarted;
      expect(daily.consent.asked, 1);
      expect(daily.ads.initCalls, 1);
      daily.m.dispose();
    });

    test('a rewarded ad asked for before consent asks first; refused, no ad is requested', () async {
      final r = await launch();
      expect(await r.m.watchRewarded(RewardPlacement.dailyGift), RewardOutcome.rewarded);
      expect((r.consent.asked, r.ads.initCalls, r.ads.rewardedShown), (1, 1, 1));
      r.m.dispose();

      final refused = await launch(consent: _Consent(allow: false));
      expect(await refused.m.watchRewarded(RewardPlacement.dailyGift), RewardOutcome.unavailable);
      expect((refused.consent.asked, refused.ads.initCalls, refused.ads.rewardedShown), (1, 0, 0));
      refused.m.dispose();
    });

    test('a Premium owner is never asked and no ad SDK starts, whatever they play', () async {
      final r = await launch(store: await saved(owner: true));
      final m = r.m;
      await m.ensureAds();
      m.newClassicGame();
      await m.dailyGame();
      expect(await m.watchRewarded(RewardPlacement.continueGame), RewardOutcome.rewarded);
      expect(await m.claimFreePowerup(), RewardOutcome.rewarded);
      await m.adsStarted;
      expect(r.consent.asked, 0, reason: 'no consent form, no tracking prompt');
      expect(r.ads.initCalls, 0);
      expect(r.ads.rewardedShown, 0);
      expect(m.rewardOffersVisible, isTrue, reason: 'their rewards need no ad');
      m.dispose();
    });

    test('a refund brings consent and ads back, asked once Home is in front, never over a game', () async {
      final purchases = FakePurchaseService(grantOnInit: [AppInfo.productRemoveAds], clock: () => _now);
      final r = await launch(store: await saved(owner: true), purchases: purchases);
      final m = r.m;
      m.newClassicGame(); // refunded mid-game
      expect(r.consent.asked, 0);
      purchases.refund(AppInfo.productRemoveAds);
      await Future<void>.delayed(Duration.zero);
      expect(m.profile.adsRemoved, isFalse);

      // The game's own triggers ask nothing: no form over the board.
      m.newClassicGame();
      await m.dailyGame();
      expect(await m.watchRewarded(RewardPlacement.continueGame), RewardOutcome.unavailable);
      await m.ensureAds();
      await m.adsStarted;
      expect((r.consent.asked, r.ads.initCalls), (0, 0));

      // Back on Home.
      m.homeInFront();
      await m.adsStarted;
      expect((r.consent.asked, r.ads.initCalls), (1, 1));
      expect(m.rewardOffersVisible, isTrue);
      m.homeInFront();
      await m.ensureAds();
      expect(r.consent.asked, 1, reason: 'once');
      m.dispose();
    });

    test('refunded before the tutorial is done: asked when it ends, as for anyone', () async {
      final purchases = FakePurchaseService(grantOnInit: [AppInfo.productRemoveAds], clock: () => _now);
      final r = await launch(store: await saved(owner: true, tutorialDone: false), purchases: purchases);
      purchases.refund(AppInfo.productRemoveAds);
      await Future<void>.delayed(Duration.zero);
      r.m.homeInFront();
      await r.m.adsStarted;
      expect(r.consent.asked, 0, reason: 'nothing over the first-run tutorial');
      r.m.profile.tutorialDone = true;
      await r.m.ensureAds(); // the tutorial ends
      expect((r.consent.asked, r.ads.initCalls), (1, 1));
      r.m.dispose();
    });

    test('Premium bought after ads started stops them; a refund brings them back with no second form', () async {
      final r = await launch(store: await saved());
      final m = r.m;
      expect((r.consent.asked, r.ads.initCalls, r.ads.suspended), (1, 1, false));
      expect(await m.buy(AppInfo.productRemoveAds, entry: 'store'), PurchaseOutcome.purchased);
      expect(r.ads.suspended, isTrue, reason: 'nothing more is loaded or retried for an owner');

      (m.services.purchases as FakePurchaseService).refund(AppInfo.productRemoveAds);
      await Future<void>.delayed(Duration.zero);
      expect(r.ads.suspended, isFalse);
      m.homeInFront();
      await m.adsStarted;
      expect((r.consent.asked, r.ads.initCalls), (1, 1));
      expect(await m.watchRewarded(RewardPlacement.continueGame), RewardOutcome.rewarded);
      expect(r.ads.rewardedShown, 1);
      m.dispose();
    });

    test('Premium bought while the consent form is up: no ad SDK starts afterwards', () async {
      final form = Completer<bool>();
      final consent = _Consent(answer: form.future);
      final purchases = FakePurchaseService(clock: () => _now);
      final m = newTestModel(ads: FakeAdsService(), consent: consent, purchases: purchases, clock: () => _now);
      await m.init(rootBundle);
      await m.purchasesStarted;
      final ads = m.services.ads as FakeAdsService;
      m.profile.tutorialDone = true; // it ends; the form opens
      final asking = m.ensureAds();
      expect(consent.asked, 1);
      purchases.deliverLater(AppInfo.productRemoveAds); // e.g. a payment approved now
      await Future<void>.delayed(Duration.zero);
      expect(m.profile.adsRemoved, isTrue);
      form.complete(true);
      await asking;
      expect(ads.initCalls, 0);
      expect(m.rewardOffersVisible, isTrue, reason: 'their rewards need no ad');

      // Refunded later: asked again on Home, and the SDK starts then.
      purchases.refund(AppInfo.productRemoveAds);
      await Future<void>.delayed(Duration.zero);
      m.homeInFront();
      await m.adsStarted;
      expect((consent.asked, ads.initCalls), (2, 1));
      m.dispose();
    });
  });
}

/// The consent form, answered [allow] (or, the first time, by [answer]);
/// counts how often it was shown.
class _Consent implements ConsentService {
  _Consent({this.allow = true, this.answer});
  final bool allow;
  Future<bool>? answer;
  int asked = 0;
  @override
  Future<bool> gather() async {
    asked++;
    final first = answer;
    answer = null;
    return first != null ? await first : allow;
  }

  @override
  Future<bool> get privacyOptionsRequired async => false;
  @override
  Future<void> showPrivacyOptions() async {}
}

/// The store at launch says Premium was refunded (RevenueCat's customer info
/// with the entitlement no longer active).
class _RefundedAtLaunch extends FakePurchaseService {
  @override
  Future<void> init() async {
    await super.init();
    refund(AppInfo.productRemoveAds);
  }
}

/// A store whose every call throws, as a plugin error might.
class _ThrowingPurchases extends FakePurchaseService {
  @override
  Future<BuyResult> buy(String productId) async => throw StateError('store');
  @override
  Future<RestoreOutcome> restore() async => throw StateError('store');
}
