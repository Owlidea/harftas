// Records and the daily puzzle follow the word language (karar 30). An
// English player's Home chip, game HUD and pause sheet show the English
// record, not the Turkish one; a near miss counts the points to the English
// record; the Daily screen shows the English puzzle in progress. A German
// player without a record sees none at all. The same screens in Turkish are
// unchanged.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/hero.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/daily_screen.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);

/// The records every test starts from: Turkish (the field kept from before
/// karar 29) far above English; no German record.
const _trBest = 2000;
const _enBest = 640;

/// Hands reached by today's half-played daily puzzles.
const _trHand = 3;
const _enHand = 5;

typedef _Rig = ({AppModel m, GameState trDaily, GameState enDaily});

/// Today's daily puzzle in [language], played by the greedy bot up to hand
/// [hand] and saved the way the game screen saves it.
Future<GameState> _saveDaily(AppModel m, String language, int hand) async {
  final e = m.engineFor(language)!;
  final d = m.today;
  var s = e.newGame(
    seed: Rng.dailySeedFor(d.year, d.month, d.day, language),
    mode: GameMode.daily,
    startedAt: m.clock(),
  );
  while (s.handCounter < hand && !s.isOver) {
    s = e.apply(s, greedyPlacement(e, s)!).state;
  }
  expect(s.handCounter, hand, reason: 'the $language puzzle reaches hand $hand');
  await m.saveGame(s, d);
  return s;
}

void main() {
  setUpAll(() async {
    await loadAppFonts(); // the test font's square glyphs would overflow
    await AssetIndex.load();
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  /// The app on its home screen with the UI in [ui] and [words] as the word
  /// language. The profile has the records above, and today's daily puzzle is
  /// half played in Turkish and in English.
  Future<_Rig> home(WidgetTester tester, {required Locale ui, required WordLanguage words}) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rig = (await tester.runAsync(() async {
      final m = await buildTestApp(clock: () => _now);
      await m.setWordLanguage(WordLanguage.english); // loads the English engine
      final trDaily = await _saveDaily(m, 'tr', _trHand);
      final enDaily = await _saveDaily(m, 'en', _enHand);
      await m.setWordLanguage(words);
      return (m: m, trDaily: trDaily, enDaily: enDaily);
    }))!;
    rig.m.profile
      ..tutorialDone = true
      ..introSeen = true
      ..bestScore = _trBest
      ..bestScores['en'] = _enBest;
    await tester.pumpWidget(HarfBlokApp(model: rig.m, locale: ui));
    await tester.pump(const Duration(milliseconds: 1500));
    return rig;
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

  Finder onDaily(Finder f) => find.descendant(of: find.byType(DailyScreen), matching: f);

  for (final c in [
    (words: WordLanguage.english, ui: const Locale('en'), best: _enBest, other: _trBest, hand: _enHand),
    (words: WordLanguage.turkish, ui: const Locale('tr'), best: _trBest, other: _enBest, hand: _trHand),
  ]) {
    testWidgets(
      '${c.words.code}: Home, Daily, the HUD and the pause sheet show the record and puzzle of this language',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final rig = await home(tester, ui: c.ui, words: c.words);
        final m = rig.m;
        final l = lookupL10n(c.ui);
        final limit = m.data!.config.dailyHandLimit;
        final (saved, otherSaved) = c.words == WordLanguage.english
            ? (rig.enDaily, rig.trDaily)
            : (rig.trDaily, rig.enDaily);

        expect(find.text(l.bestChip(c.best)), findsOneWidget, reason: 'Home chip');
        expect(find.text(l.bestChip(c.other)), findsNothing);

        await push(tester, MaterialPageRoute<void>(builder: (_) => const DailyScreen()));
        expect(onDaily(find.text(l.dailyProgress(c.hand, limit, saved.score))), findsOneWidget);
        expect(onDaily(find.text(l.dailyProgress(otherSaved.handCounter, limit, otherSaved.score))), findsNothing);
        expect(
          onDaily(find.descendant(of: find.byType(HeroButton), matching: find.text(l.continueGame))),
          findsOneWidget,
          reason: 'the puzzle in this language is half played',
        );
        nav(tester).pop();
        await settle(tester);

        await push(tester, GameScreen.route(m.newClassicGame()));
        expect(m.savedClassic!.language, c.words.code);
        expect(find.text('${l.best} ${c.best}'), findsOneWidget, reason: 'HUD of a new game');
        expect(find.text('${l.best} ${c.other}'), findsNothing);

        await tester.tap(find.byWidgetPredicate((w) => w is IconBtn && w.label == l.pause));
        await settle(tester);
        expect(find.text(l.paused), findsOneWidget);
        expect(find.bySemanticsLabel('${l.best}: ${c.best}'), findsOneWidget, reason: 'pause sheet');
        expect(find.bySemanticsLabel('${l.best}: ${c.other}'), findsNothing);

        expect(tester.takeException(), isNull);
        semantics.dispose();
        m.dispose();
      },
    );
  }

  for (final c in [
    (words: WordLanguage.english, ui: const Locale('en'), line: '140 points to your best score', other: _trBest),
    (words: WordLanguage.turkish, ui: const Locale('tr'), line: 'Rekora 140 puan kaldı', other: _enBest),
  ]) {
    testWidgets('${c.words.code}: a near miss counts the points to the record of its language', (tester) async {
      final rig = await home(tester, ui: c.ui, words: c.words);
      final m = rig.m;
      final l = lookupL10n(c.ui);
      final game = finishedClassicGame(m);
      expect(game.language, c.words.code);
      final record = game.score + 140;
      expect(game.score * 10, greaterThanOrEqualTo(record * 6), reason: 'close enough for the record nudge');
      m.profile.setBestScore(c.words.code, record);

      await push(tester, GameScreen.route(game));
      expect(find.text(l.playAgain), findsOneWidget, reason: 'game over sheet');
      expect(find.text(c.line), findsOneWidget, reason: 'next goal');
      // The HUD and the sheet both show the record still to beat.
      expect(find.text(l.bestChip(record)), findsNWidgets(2));
      expect(find.text(l.bestChip(c.other)), findsNothing);

      expect(tester.takeException(), isNull);
      m.dispose();
    });
  }

  testWidgets('de: no German record yet, so Home shows none and a new game starts from 0', (tester) async {
    const ui = Locale('de');
    final rig = await home(tester, ui: ui, words: WordLanguage.german);
    final m = rig.m;
    final l = lookupL10n(ui);

    expect(find.byWidgetPredicate((w) => w is InfoChip && w.icon == AppIconName.stats), findsNothing, reason: 'Home');

    await push(tester, MaterialPageRoute<void>(builder: (_) => const DailyScreen()));
    expect(
      onDaily(find.descendant(of: find.byType(HeroButton), matching: find.text(l.startDaily))),
      findsOneWidget,
      reason: 'no German puzzle in progress; the Turkish and English ones stay out',
    );
    nav(tester).pop();
    await settle(tester);

    await push(tester, GameScreen.route(m.newClassicGame()));
    expect(find.text('${l.best} 0'), findsOneWidget, reason: 'HUD');

    expect(tester.takeException(), isNull);
    m.dispose();
  });
}
