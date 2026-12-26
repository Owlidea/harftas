// Rescue offers that name the moment (karar 34). Devam Et says what it is
// worth right now: the points to the record, or the mission it could still
// finish. A near-record loss with no Devam Et to offer and at most one
// power-up left gets one quiet link to the packs for the next run, at most
// once an Istanbul day, opened only by its tap. A streak that can still be
// repaired is offered right above the Daily screen's Start, and Home says
// so on its Daily card.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/missions.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/consent_service.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/ui/components/hero.dart';
import 'package:harfblok/ui/components/packs.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/daily_screen.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

const _tr = Locale('tr');

/// The consent form said no: ads may not be requested, so no Devam Et.
class _NoConsent implements ConsentService {
  @override
  Future<bool> gather() async => false;
  @override
  Future<bool> get privacyOptionsRequired async => true;
  @override
  Future<void> showPrivacyOptions() async {}
}

/// A classic game in [m]'s word language played to its end by the greedy
/// bot, starting with the profile's power-ups (left unused). [continued]:
/// Devam Et was used once and the game played to its end again, so it is
/// not offered any more.
GameState _finished(AppModel m, {int seed = 3, bool continued = false}) {
  final e = m.engine!;
  var s = e.newGame(seed: seed, mode: GameMode.classic, startedAt: m.clock(), powerups: Map.of(m.profile.powerups));
  void playOut() {
    while (!s.isOver) {
      s = e.apply(s, greedyPlacement(e, s) ?? const EndAction()).state;
    }
  }

  playOut();
  if (continued) {
    s = e.apply(s, const ContinueAction()).state;
    playOut();
  }
  expect(s.overReason, GameOverReason.noFit);
  return s;
}

/// [m]'s record set [left] points above [s]'s score, close enough for the
/// record nudge.
void _recordAbove(AppModel m, GameState s, int left) {
  final best = s.score + left;
  expect(s.score * 10, greaterThanOrEqualTo(best * 6), reason: 'close enough for the record nudge');
  m.profile.setBestScore(s.language, best);
}

void main() {
  setUpAll(() async {
    await loadAppFonts(); // the test font's square glyphs would overflow
    await AssetIndex.load();
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  var now = DateTime.utc(2026, 11, 24, 9);

  /// The app on its home screen with the UI in [ui]. One power-up left
  /// (a Yenile) unless [powerups] says otherwise.
  Future<AppModel> home(
    WidgetTester tester, {
    Locale ui = _tr,
    FakeAdsService? ads,
    MemoryAnalytics? analytics,
    ConsentService? consent,
    JsonStore? store,
    Map<PowerupType, int> powerups = const {PowerupType.refresh: 1, PowerupType.joker: 0, PowerupType.hammer: 0},
  }) async {
    now = DateTime.utc(2026, 11, 24, 9);
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = (await tester.runAsync(
      () => buildTestApp(ads: ads, analytics: analytics, consent: consent, store: store, clock: () => now),
    ))!;
    m.profile
      ..tutorialDone = true
      ..introSeen = true
      ..giftDay = m.today.toString()
      ..powerups.addAll(powerups);
    await tester.pumpWidget(HarfBlokApp(model: m, locale: ui));
    await tester.pump(const Duration(milliseconds: 1500));
    return m;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  NavigatorState nav(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first);

  Future<void> push(WidgetTester tester, Route<void> route) async {
    nav(tester).push(route);
    await settle(tester);
  }

  /// Leaves the game-over sheet through Ana menü, which records the game.
  Future<void> leave(WidgetTester tester, L10n l) async {
    await tester.ensureVisible(find.text(l.mainMenu));
    await tester.pump();
    await tester.tap(find.text(l.mainMenu));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
  }

  group('Devam Et names the moment', () {
    for (final ui in const [Locale('tr'), Locale('en'), Locale('de')]) {
      testWidgets('${ui.languageCode}: 42 points short of the record, said under Devam Et', (tester) async {
        final semantics = tester.ensureSemantics();
        final m = await home(tester, ui: ui);
        final l = lookupL10n(ui);
        final game = _finished(m);
        _recordAbove(m, game, 42);

        await push(tester, GameScreen.route(game));
        final line = l.continueNearRecord(42);
        expect(line, switch (ui.languageCode) {
          'tr' => 'Rekora 42 puan kaldı · en dolu 2 satır temizlenir',
          'en' => '42 points from your best · clears the 2 fullest rows',
          _ => 'Noch 42 Punkte bis zum Rekord · leert die 2 vollsten Reihen',
        });
        expect(find.text(line), findsOneWidget);
        expect(find.text(l.continueHint), findsNothing);
        // Under the title, which keeps its badge; read as one control.
        expect(tester.getCenter(find.text(l.continueFree)).dy, lessThan(tester.getCenter(find.text(line)).dy));
        // The rescue leads (1.3): Devam Et above Tekrar Oyna.
        expect(tester.getCenter(find.text(l.continueFree)).dy, lessThan(tester.getCenter(find.text(l.playAgain)).dy));
        expect(find.bySemanticsLabel('${l.continueFree}, ${l.adA11y}. $line'), findsOneWidget);
        // Devam Et is offered, so no link to the packs, even with one power-up.
        expect(find.text(l.nextRunPacks), findsNothing);
        expect(m.profile.packOfferDay, isNull);
        // Leaving takes Devam Et away; the link does not show on the way out.
        await leave(tester, l);
        expect(find.byType(GameScreen), findsNothing);
        expect(m.profile.packOfferDay, isNull);

        expect(tester.takeException(), isNull);
        semantics.dispose();
        m.dispose();
      });
    }

    testWidgets('en: a single point short reads in the singular', (tester) async {
      final m = await home(tester, ui: const Locale('en'));
      final game = _finished(m);
      _recordAbove(m, game, 1);
      await push(tester, GameScreen.route(game));
      expect(find.text('1 point from your best · clears the 2 fullest rows'), findsOneWidget);
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('tr: a mission within reach is named with what Devam Et does', (tester) async {
      final m = await home(tester);
      final l = lookupL10n(_tr);
      m.profile
        ..missionsDay = m.today.toString()
        ..missions = [const Mission(type: MissionType.comboTwo, tier: MissionTier.easy, target: 10, progress: 8)];
      final game = _finished(m); // no record yet: the mission is closest

      await push(tester, GameScreen.route(game));
      final line = '${l.nextGoalMission(l.missionCombo(10))} · ${l.continueClears}';
      expect(line, 'Görev: ${l.missionCombo(10)} · en dolu 2 satır temizlenir');
      expect(find.text(line), findsOneWidget);
      expect(find.text(l.nextGoalMission(l.missionCombo(10))), findsOneWidget, reason: 'the next-goal line');

      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('tr: with no record or mission close, the plain hint', (tester) async {
      final m = await home(tester);
      final l = lookupL10n(_tr);
      m.profile
        ..missionsDay = m.today.toString()
        ..missions = [const Mission(type: MissionType.comboTwo, tier: MissionTier.easy, target: 10)];
      await push(tester, GameScreen.route(_finished(m)));
      expect(find.text(l.continueHint), findsOneWidget);
      expect(find.text(l.nextRunPacks), findsNothing, reason: 'no record within reach');
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });

  group('the near-record link to the packs', () {
    testWidgets('Devam Et used, one power-up left: the link shows once a day and opens the packs on its tap', (
      tester,
    ) async {
      final ads = FakeAdsService();
      final analytics = MemoryAnalytics();
      final store = JsonStore(MemoryBackend(), crash: const ConsoleCrashReporter());
      final m = await home(tester, ads: ads, analytics: analytics, store: store);
      final l = lookupL10n(_tr);
      final link = find.text(l.nextRunPacks);

      var game = _finished(m, continued: true);
      expect(game.continueUsed, isTrue);
      _recordAbove(m, game, 42);
      await push(tester, GameScreen.route(game));
      expect(find.text(l.continueFree), findsNothing, reason: 'Devam Et was used');
      expect(find.text(l.nextGoalRecord(42)), findsOneWidget);
      expect(link, findsOneWidget);
      // Under Ana menü and Paylaş.
      expect(tester.getCenter(find.text(l.mainMenu)).dy, lessThan(tester.getCenter(link).dy));
      expect(m.profile.packOfferDay, m.today.toString());
      final saved = await tester.runAsync(() => ProfileRepository(store).loadProfile());
      expect(saved!.packOfferDay, m.today.toString(), reason: 'saved once shown');
      expect(find.text(l.packsTitle), findsNothing, reason: 'nothing opens by itself');

      // Its tap opens the packs for the next run; no ad.
      await tester.ensureVisible(link);
      await tester.pump();
      await tester.tap(link);
      await settle(tester);
      expect(find.text(l.packsTitle), findsOneWidget);
      expect(find.byType(PackRow), findsOneWidget);
      expect(
        [
          for (final (name, params) in analytics.events)
            if (name == AnalyticsEvent.offerOpened) params,
        ],
        [
          {'entry': 'near_record'},
        ],
      );
      expect(ads.rewardedShown, 0);
      await tester.tap(find.text(l.close));
      await settle(tester);
      expect(find.text(l.packsTitle), findsNothing);
      expect(link, findsOneWidget, reason: 'it stays for this game-over sheet');
      await leave(tester, l);

      // A second near miss the same day: no link.
      m.profile.powerups.addAll({PowerupType.refresh: 1, PowerupType.joker: 0, PowerupType.hammer: 0});
      game = _finished(m, seed: 4, continued: true);
      _recordAbove(m, game, 30);
      await push(tester, GameScreen.route(game));
      expect(find.text(l.nextGoalRecord(30)), findsOneWidget);
      expect(link, findsNothing, reason: 'once an Istanbul day');
      await leave(tester, l);

      // After Istanbul midnight (21:00 UTC) it may show again.
      now = DateTime.utc(2026, 11, 24, 21, 5);
      m.profile.powerups.addAll({PowerupType.refresh: 1, PowerupType.joker: 0, PowerupType.hammer: 0});
      game = _finished(m, seed: 5, continued: true);
      _recordAbove(m, game, 30);
      await push(tester, GameScreen.route(game));
      expect(link, findsOneWidget, reason: 'a new Istanbul day');
      expect(m.profile.packOfferDay, '2026-11-25');

      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('two power-ups left: no link', (tester) async {
      final m = await home(
        tester,
        powerups: const {PowerupType.refresh: 1, PowerupType.joker: 1, PowerupType.hammer: 0},
      );
      final l = lookupL10n(_tr);
      final game = _finished(m, continued: true);
      expect(PowerupType.values.fold(0, (n, t) => n + game.powerup(t)), 2);
      _recordAbove(m, game, 42);
      await push(tester, GameScreen.route(game));
      expect(find.text(l.nextGoalRecord(42)), findsOneWidget);
      expect(find.text(l.nextRunPacks), findsNothing);
      expect(m.profile.packOfferDay, isNull);
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('no Devam Et because consent keeps ads off: the link shows', (tester) async {
      final m = await home(tester, consent: _NoConsent());
      final l = lookupL10n(_tr);
      expect(m.rewardOffersVisible, isFalse);
      final game = _finished(m);
      expect(game.continueUsed, isFalse);
      _recordAbove(m, game, 42);
      await push(tester, GameScreen.route(game));
      expect(find.text(l.continueFree), findsNothing);
      expect(find.text(l.nextRunPacks), findsOneWidget);
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('no record within reach: no link', (tester) async {
      final m = await home(tester);
      final l = lookupL10n(_tr);
      final game = _finished(m, continued: true);
      m.profile.bestScore = game.score * 3; // far away
      await push(tester, GameScreen.route(game));
      expect(find.text(l.nextRunPacks), findsNothing);
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });

  group('a streak that can still be saved', () {
    /// A 9-day streak broken by missing the last two days.
    DailyStreak broken(AppModel m) =>
        DailyStreak(current: 9, best: 9, lastPlayed: m.today.addDays(-3), shieldMonthUsed: m.today.monthKey);

    testWidgets('the Daily screen offers the repair right above Başla', (tester) async {
      final m = await home(tester);
      final l = lookupL10n(_tr);
      m.profile.streak = broken(m);
      expect(m.repairableStreak, 9);
      await push(tester, MaterialPageRoute<void>(builder: (_) => const DailyScreen()));

      final card = find.text(l.streakLostTitle(9));
      final start = find.descendant(of: find.byType(HeroButton), matching: find.text(l.startDaily));
      expect(card, findsOneWidget);
      expect(start, findsOneWidget);
      final repair = find.text(l.streakRepairFree);
      expect(tester.getCenter(card).dy, lessThan(tester.getCenter(start).dy));
      expect(tester.getCenter(repair).dy, lessThan(tester.getCenter(start).dy));
      // Inside today's panel, not down in the streak panel.
      final streakPanel = find.text(l.lastSevenDays);
      await tester.ensureVisible(streakPanel);
      await tester.pump();
      expect(card, findsOneWidget, reason: 'only once on the screen');
      expect(tester.getCenter(repair).dy, lessThan(tester.getCenter(streakPanel).dy));

      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets("Home's Daily card says the streak can still be saved", (tester) async {
      final semantics = tester.ensureSemantics();
      final m = await home(tester);
      final l = lookupL10n(_tr);
      expect(find.text(l.dailyReadySub), findsOneWidget);

      m.profile.streak = broken(m);
      await tester.runAsync(m.saveProfile);
      await tester.pump();
      expect(find.text(l.streakRepairHome(9)), findsOneWidget);
      expect(l.streakRepairHome(9), '9 günlük serini hâlâ kurtarabilirsin');
      expect(find.text(l.dailyReadySub), findsNothing);
      expect(find.bySemanticsLabel('${l.daily}. ${l.streakRepairHome(9)}'), findsOneWidget);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('where consent keeps ads off, Home stays as it was', (tester) async {
      final m = await home(tester, consent: _NoConsent());
      final l = lookupL10n(_tr);
      m.profile.streak = broken(m);
      await tester.runAsync(m.saveProfile);
      await tester.pump();
      expect(find.text(l.dailyReadySub), findsOneWidget);
      expect(find.text(l.streakRepairHome(9)), findsNothing);
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });
}
