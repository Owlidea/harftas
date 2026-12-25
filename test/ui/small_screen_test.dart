// Layout guard: the busiest screens must fit a small phone with the largest
// text size the app allows (elle_test_listesi: 360 dp wide, scale 1.35).
// A RenderFlex overflow is an exception in tests, so pumping is the check.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/premium.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/daily_gift_sheet.dart';
import 'package:harfblok/ui/screens/daily_screen.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/screens/home_screen.dart';
import 'package:harfblok/ui/screens/info_screens.dart';
import 'package:harfblok/ui/screens/missions_screen.dart';
import 'package:harfblok/ui/screens/settings_screen.dart';
import 'package:harfblok/ui/screens/store_screen.dart';
import 'package:harfblok/ui/screens/wordbook_stats_screens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);

/// A classic game where nothing fits, with 1 Joker left and no Çekiç or
/// Yenile: the stuck panel with both kinds of row.
GameState _stuckGame(AppModel m) {
  final e = m.engine!;
  Piece piece(ShapeFamily f) {
    final shape = ShapeCatalog.byFamily[f]!.first;
    return Piece(shape, List.filled(shape.size, 'E'));
  }

  final s = e.newGame(
    seed: 5,
    mode: GameMode.classic,
    startedAt: m.clock(),
    powerups: {PowerupType.refresh: 0, PowerupType.joker: 1, PowerupType.hammer: 0},
  );
  return e.revalidate(
    s.copyWith(
      grid: Grid.fromRows([
        '.EEE.EEE',
        'EEEEEEEE',
        'EE.EEE.E',
        'EEEEEEEE',
        '.EEE.EEE',
        'EEEEEEEE',
        'EE.EEE.E',
        'EEEEEEEE',
      ]),
      hand: <Piece?>[piece(ShapeFamily.i4), piece(ShapeFamily.o4), piece(ShapeFamily.i4)],
    ),
  );
}

Future<AppModel> _model() async {
  final m = await buildTestApp(clock: () => _now);
  m.profile
    ..tutorialDone = true
    ..introSeen = true
    // A best score so the game-over sheet shows its record / next-goal lines.
    ..bestScore = 120;
  return m;
}

void main() {
  setUpAll(() async {
    // The shipped typeface: the test font's square glyphs would overflow on their own.
    final loader = FontLoader('AppFont');
    for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.endsWith('.ttf'))) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await loader.load();
    await AssetIndex.load();
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  for (final lang in const ['tr', 'en', 'de']) {
    for (final size in const [Size(360, 640), Size(375, 667)]) {
      testWidgets('$lang: no overflow at ${size.width.round()}x${size.height.round()} with the largest text', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2; // the app clamps this to 1.35
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final m = (await tester.runAsync(_model))!;
        await tester.pumpWidget(HarfBlokApp(model: m, locale: Locale(lang)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500));
        expect(tester.takeException(), isNull, reason: 'home');

        final l = lookupL10n(Locale(lang));
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        Future<void> open(Widget w, String name, {void Function()? check}) async {
          nav.push(MaterialPageRoute<void>(builder: (_) => w));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          expect(tester.takeException(), isNull, reason: name);
          check?.call();
          nav.pop();
          await tester.pump(const Duration(milliseconds: 700));
        }

        /// Opens [sheet] over Home, checks it, closes it.
        Future<void> sheet(Future<void> Function(BuildContext) sheet, String name) async {
          unawaited(sheet(tester.element(find.byType(HomeScreen))));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1500));
          expect(tester.takeException(), isNull, reason: name);
          nav.pop();
          await tester.pump(const Duration(milliseconds: 700));
        }

        /// Opens [s] on the game screen.
        Future<void> play(GameState s) async {
          nav.push(GameScreen.route(s));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
        }

        /// Taps [finder] (scrolled into view) and lets what it opens settle.
        Future<void> tapAndSettle(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pump();
          await tester.tap(finder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
        }

        /// Harf Kombo Premium's four perks, all on the screen.
        void premiumPerks() {
          for (final line in PremiumBenefits.lines(l)) {
            expect(find.text(line), findsOneWidget, reason: line);
          }
        }

        // Daily gift sheet from the home chip.
        await tester.tap(find.text(l.giftChip));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500));
        expect(tester.takeException(), isNull, reason: 'gift sheet');
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));

        // Game over with a record, rewards, the 2x XP pill, next goal and "Devam Et".
        nav.push(GameScreen.route(finishedClassicGame(m)));
        await tester.pump();
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(find.text('2× XP'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'game over');
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));
        // Leaving records the result and opens nothing (no forced ads, karar 34).
        expect(tester.takeException(), isNull, reason: 'leaving the finished game');

        // A near miss: Devam Et names the points to the record. Then, with
        // Devam Et used and one power-up left, the quiet link to the packs.
        final bestBefore = m.profile.bestScore;
        final powerupsBefore = Map.of(m.profile.powerups);
        m.profile.powerups.addAll({PowerupType.refresh: 1, PowerupType.joker: 0, PowerupType.hammer: 0});
        final near = finishedClassicGame(m, seed: 3);
        m.profile.bestScore = near.score + 42;
        await play(near);
        expect(find.text(l.continueNearRecord(42)), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'game over near the record');
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));
        expect(m.profile.packOfferDay, isNull, reason: 'Devam Et was offered, and leaving shows no link');
        m.profile.powerups.addAll({PowerupType.refresh: 1, PowerupType.joker: 0, PowerupType.hammer: 0});
        final e = m.engine!;
        var continued = e.apply(finishedClassicGame(m, seed: 4), const ContinueAction()).state;
        while (!continued.isOver) {
          continued = e.apply(continued, greedyPlacement(e, continued) ?? const EndAction()).state;
        }
        m.profile.bestScore = continued.score + 42;
        await play(continued);
        expect(find.text(l.nextRunPacks), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'game over with the link to the packs');
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));
        m.profile
          ..bestScore = bestBefore
          ..powerups.addAll(powerupsBefore);

        // The refill sheet from an empty slot, as tall as it gets: today's
        // gift, the free '+1', both packs and Premium.
        final hammer = l.powerupHammer;
        final refillTitle = find.text(l.refillTitle(hammer));
        m.profile
          ..giftDay = null
          ..powerups[PowerupType.hammer] = 0;
        await play(m.newClassicGame());
        await tapAndSettle(find.text(hammer));
        expect(refillTitle, findsOneWidget);
        expect(find.text(l.refillPremium(AdConfig.freePowerupsPerDay)), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'refill sheet');
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));

        // Stuck: a row per power-up with what it does; an empty one opens
        // the same sheet over the panel.
        await m.saveGame(_stuckGame(m), null);
        await play(m.savedClassic!);
        expect(find.text(l.stuckTitle), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'stuck panel');
        await tapAndSettle(find.text('+ $hammer'));
        expect(refillTitle, findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'refill sheet over the stuck panel');
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));
        m.profile.giftDay = m.today.toString();

        // A broken streak: the rewarded repair banner on the daily screen.
        m.profile.streak = DailyStreak(
          current: 9,
          best: 9,
          lastPlayed: m.today.addDays(-3),
          shieldMonthUsed: m.today.monthKey,
        );
        unawaited(m.saveProfile());
        await tester.pump();
        expect(find.text(l.streakRepairHome(9)), findsOneWidget, reason: "Home's Daily card");
        expect(tester.takeException(), isNull, reason: 'home with a streak to save');
        await open(const DailyScreen(), 'daily with streak repair');
        await open(const MissionsScreen(), 'missions');
        await open(const StatsScreen(), 'stats');
        await open(const SettingsScreen(), 'settings');
        // Gizlilik with the report-an-ad row, its subtitle wrapping.
        await open(const PrivacyScreen(), 'privacy', check: () => expect(find.text(l.reportAdSub), findsOneWidget));
        // 3 of each: the free row names Yenile / Refresh / Neu mischen, with
        // today's count. The Premium card names its four perks.
        await open(const StoreScreen(), 'store', check: premiumPerks);
        // Today's free power-ups used up: the quiet "back tomorrow" row.
        m.profile
          ..freePowerupDay = m.today.toString()
          ..freePowerupsUsed = AdConfig.freePowerupsPerDay;
        await open(const StoreScreen(), 'store, free power-ups used up');

        // Premium bought: its sheet, the Shop's owned card, an owner's gift
        // box of two with its badge, and the Royal theme in Settings.
        expect(await tester.runAsync(() => m.buy(AppInfo.productRemoveAds, entry: 'store')), PurchaseOutcome.purchased);
        m.takePremiumWelcome();
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.takeException(), isNull, reason: 'home with the crown chip');
        await sheet(showPremiumSheet, 'Premium sheet');
        await open(const StoreScreen(), 'store, Premium owned', check: premiumPerks);
        m.profile.giftDay = null;
        await sheet(showDailyGiftSheet, "an owner's daily gift");
        await open(const SettingsScreen(), 'settings, Royal unlocked');

        // An owner stuck with free power-ups left: '+1' rows with the crown.
        m.profile.freePowerupsUsed = 0;
        await m.saveGame(_stuckGame(m), null);
        await play(m.savedClassic!);
        expect(find.text(l.earnedPowerup(l.powerupHammer)), findsOneWidget);
        expect(tester.takeException(), isNull, reason: "an owner's stuck panel");
        nav.pop();
        await tester.pump(const Duration(milliseconds: 700));
        m.dispose();
      });
    }
  }
}
