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
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/calendar.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/daily_screen.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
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

        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        Future<void> open(Widget w, String name) async {
          nav.push(MaterialPageRoute<void>(builder: (_) => w));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          expect(tester.takeException(), isNull, reason: name);
          nav.pop();
          await tester.pump(const Duration(milliseconds: 700));
        }

        // Daily gift sheet from the home chip.
        await tester.tap(find.text(lookupL10n(Locale(lang)).giftChip));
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
        // 3 of each: the free row names Yenile / Refresh / Neu mischen, with today's count.
        await open(const StoreScreen(), 'store');
        // Today's free power-ups used up: the quiet "back tomorrow" row.
        m.profile
          ..freePowerupDay = m.today.toString()
          ..freePowerupsUsed = AdConfig.freePowerupsPerDay;
        await open(const StoreScreen(), 'store, free power-ups used up');
        m.dispose();
      });
    }
  }

  // The game column on real short phones: the status bar takes its share of
  // the height, at the default text size and the largest. The HUD's record
  // chip keeps clear of the streak chip and the pause button beside it, and
  // the board stays where it is whether the chip shows or not. Each game
  // replaces the screen under it: this is about the game column alone.
  group('the game column', () {
    const phones = [(size: Size(375, 667), top: 20.0), (size: Size(360, 640), top: 24.0)];
    for (final lang in const ['tr', 'en', 'de']) {
      for (final phone in phones) {
        for (final scale in const [1.0, 1.35]) {
          final w = phone.size.width.round(), h = phone.size.height.round();
          testWidgets('$lang ${w}x$h, status bar ${phone.top.round()}, text ×$scale: it fits', (tester) async {
            tester.view.physicalSize = phone.size;
            tester.view.devicePixelRatio = 1;
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.view.reset);
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
            final l = lookupL10n(Locale(lang));

            final m = (await tester.runAsync(_model))!;
            await tester.pumpWidget(HarfBlokApp(model: m, locale: Locale(lang)));
            await tester.pump(const Duration(milliseconds: 1500));
            final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
            final screen = Offset.zero & phone.size;

            /// [s] on the game screen, in place of the screen before, under
            /// the status bar; the board's rect.
            Future<Rect> play(GameState s, String what, {DayKey? daily}) async {
              unawaited(nav.pushReplacement(GameScreen.route(s, dailyDay: daily)));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 700));
              tester.view
                ..padding = FakeViewPadding(top: phone.top)
                ..viewPadding = FakeViewPadding(top: phone.top);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 100));
              expect(tester.takeException(), isNull, reason: what);
              final board = tester.getRect(find.byType(BoardView));
              final tray = tester.getRect(find.byType(HandSlot).first);
              expect(board.top, greaterThanOrEqualTo(phone.top), reason: '$what: under the status bar');
              expect(tray.bottom, lessThanOrEqualTo(screen.bottom), reason: '$what: the tray is on screen');
              return board;
            }

            final e = m.engine!;
            final fresh = e.newGame(
              seed: 3,
              mode: GameMode.classic,
              startedAt: m.clock(),
              powerups: m.profile.powerups,
            );
            m.profile.setBestScore(fresh.language, 100);
            // On a streak, near the record: the streak chip and the bar.
            final near = await play(fresh.copyWith(score: 90, streak: 4), 'classic, near the record');
            // On a streak, past the record: the chip, at once.
            final past = await play(fresh.copyWith(score: 150, streak: 4), 'classic, past the record');
            expect(past, near, reason: 'the board keeps its place');
            final chip = tester.getRect(find.ancestor(of: find.text(l.newRecord), matching: find.byType(InfoChip)));
            final streak = tester.getRect(find.byWidgetPredicate((w) => w is InfoChip && w.icon == AppIconName.streak));
            final pause = tester.getRect(find.byWidgetPredicate((w) => w is IconBtn && w.icon == AppIconName.pause));
            expect(chip.overlaps(streak), isFalse, reason: 'the record chip $chip, the streak chip $streak');
            expect(chip.overlaps(pause), isFalse, reason: 'the record chip $chip, the pause button $pause');
            expect(screen.contains(chip.topLeft) && screen.contains(chip.bottomRight), isTrue);
            expect(chip.bottom, lessThanOrEqualTo(past.top), reason: 'clear of the board');

            final daily = e.newGame(seed: 5, mode: GameMode.daily, startedAt: m.clock(), powerups: const {});
            await play(daily, 'daily', daily: m.today);
            m.dispose();
          });
        }
      }
    }
  });
}
