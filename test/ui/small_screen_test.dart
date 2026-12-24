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
import 'package:harfblok/ui/screens/missions_screen.dart';
import 'package:harfblok/ui/screens/settings_screen.dart';
import 'package:harfblok/ui/screens/store_screen.dart';
import 'package:harfblok/ui/screens/wordbook_stats_screens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);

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

        // A broken streak: the rewarded repair banner on the daily screen.
        m.profile.streak = DailyStreak(
          current: 9,
          best: 9,
          lastPlayed: m.today.addDays(-3),
          shieldMonthUsed: m.today.monthKey,
        );
        await open(const DailyScreen(), 'daily with streak repair');
        await open(const MissionsScreen(), 'missions');
        await open(const StatsScreen(), 'stats');
        await open(const SettingsScreen(), 'settings');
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
        m.dispose();
      });
    }
  }
}
