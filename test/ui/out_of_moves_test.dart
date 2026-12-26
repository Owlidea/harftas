// The 'Yer kalmadı' beat (1.2). A move that leaves nothing that fits no
// longer jumps straight to the stuck panel or the result, which used to cover
// the hand before the player could see why the run ended. For a moment the
// hand that does not fit stays in view and shakes, the filled tiles dim, a
// banner says 'Yer kalmadı', and a low thud plays with a warning tap; with
// reduce motion only the banner shows, for a shorter time. Input is locked
// meanwhile, and the result is worked out while the board is still. Leaving
// during the beat (back) brings up nothing on the screen sliding away. Playing
// the daily's last hand is a success: it goes straight to the result with the
// mission chime instead of the falling game-over sound.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/levels.dart';
import 'package:harfblok/progress/missions.dart';
import 'package:harfblok/progress/progression.dart';
import 'package:harfblok/services/audio_service.dart';
import 'package:harfblok/services/haptics_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/stuck_panel.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:harfblok/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 12, 24, 9);

/// The haptics the game asked for, in order.
class _Haptics implements HapticsService {
  final kinds = <HapticKind>[];

  @override
  set enabled(bool v) {}
  @override
  void play(HapticKind kind) => kinds.add(kind);
}

/// The sounds the game asked for, with volume and pitch.
class _Audio implements AudioService {
  final played = <({SoundId id, double volume, double pitch})>[];

  List<SoundId> get ids => [for (final p in played) p.id];

  @override
  Future<void> init() async {}
  @override
  void play(SoundId id, {double volume = 1, double pitch = 1}) => played.add((id: id, volume: volume, pitch: pitch));
  @override
  set soundEnabled(bool v) {}
  @override
  set musicEnabled(bool v) {}
  @override
  void dispose() {}
}

/// The beat's thud: the invalid sound, lower and quieter.
const _thud = (id: SoundId.invalid, volume: 0.6, pitch: 0.7);

/// Full but for the top left corner.
const _oneHole = ['.EEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE'];

/// Full but for single holes: no 2×2 piece fits, and a hammer blow makes
/// only one hole more.
const _holes = ['.EEE.EEE', 'EEEEEEEE', 'EE.EEE.E', 'EEEEEEEE', '.EEE.EEE', 'EEEEEEEE', 'EE.EEE.E', 'EEEEEEEE'];

const _empty = ['........', '........', '........', '........', '........', '........', '........', '........'];

/// K A _ on a crowded board: once KAR has popped, no 2×2 piece fits; a
/// hammer blow on the tile under the third column would make room for one.
const _kaLast = ['KA.....E', 'EE.EEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE'];

Piece _piece(ShapeFamily family) {
  final shape = ShapeCatalog.byFamily[family]!.first;
  return Piece(shape, List.filled(shape.size, 'E'));
}

final _mono = _piece(ShapeFamily.mono);
final _square = _piece(ShapeFamily.o4);

/// A game of [m] on [rows] ('.' is empty). The move each test makes, a mono
/// in the top left corner, is also legal on the fresh board the result
/// replays the game from.
GameState _game(
  AppModel m,
  List<String> rows,
  List<Piece?> hand, {
  GameMode mode = GameMode.classic,
  Map<PowerupType, int> powerups = const {},
  int? handCounter,
  int score = 0,
}) {
  final e = m.engine!;
  final s = e.newGame(
    seed: 3,
    mode: mode,
    startedAt: m.clock(),
    powerups: {for (final t in PowerupType.values) t: powerups[t] ?? 0},
  );
  return e.revalidate(s.copyWith(grid: Grid.fromRows(rows), hand: hand, handCounter: handCounter, score: score));
}

/// A daily mission KAR finishes, and XP just short of level 2: the move pays
/// a level-up mid-game. KAR is in the Kelime Defteri, so it is no news.
void _levelAtHand(AppModel m) {
  m.profile
    ..missionsDay = m.today.toString()
    ..missions = [const Mission(type: MissionType.wordsOfLength, tier: MissionTier.easy, target: 1, length: 3)]
    ..totalXp = Levels.xpToNext(1) - 10;
  m.wordbookFor('tr').add('KAR', 4, m.today);
}

/// The banner's scale-in around [banner].
Finder _scaling(Finder banner) =>
    find.ancestor(of: banner, matching: find.byWidgetPredicate((w) => w is TweenAnimationBuilder<double>));

/// Plays hand slot 0 into the top left corner with the player's two taps.
void _playCorner(GameController c) {
  c.tapPiece(0);
  c.tapCell(Grid.indexOf(0, 0));
  expect(c.state.actions.last, isA<PlaceAction>(), reason: 'the piece was placed');
}

/// A real classic game the rig's bot played until nothing fitted and it
/// pressed Bitir, as it was one move before that: replayable from its seed,
/// so Bitir works in the result's replay too.
({GameState before, PlaceAction last}) _realLastMove(AppModel m) {
  final over = finishedClassicGame(m);
  expect(over.actions.last, isA<EndAction>(), reason: 'fixture: the bot got stuck');
  final e = m.engine!;
  var s = e.newGame(seed: over.seed, mode: over.mode, startedAt: over.startedAt, powerups: over.initialPowerups);
  final moves = over.actions.length - 2;
  for (var i = 0; i < moves; i++) {
    s = e.apply(s, over.actions[i]).state;
  }
  return (before: s, last: over.actions[moves] as PlaceAction);
}

/// Plays [a] with the player's two taps: the piece, then the cell under its
/// first square.
void _play(GameController c, PlaceAction a) {
  final first = c.state.hand[a.pieceIndex]!.shape.cells.first;
  c.tapPiece(a.pieceIndex);
  c.tapCell(Grid.indexOf(a.x + first.dx, a.y + first.dy));
  expect(c.state.actions.last, isA<PlaceAction>(), reason: 'the piece was placed');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The controller's clock and the test's fake timers move together.
  var fakeMs = 0.0;
  setUp(() {
    fakeMs = 0;
    GameController.debugNow = () => fakeMs;
  });
  tearDown(() => GameController.debugNow = null);

  /// Lets [ms] pass, in [step] ms steps (the controller's timers fire up to
  /// a step late on its clock).
  Future<void> wait(WidgetTester tester, double ms, {double step = 10}) async {
    final until = fakeMs + ms;
    while (fakeMs < until) {
      final dt = math.min(step, until - fakeMs);
      fakeMs += dt;
      await tester.pump(Duration(microseconds: (dt * 1000).round()));
    }
  }

  Future<void> waitUntil(WidgetTester tester, double ms, {double step = 10}) => wait(tester, ms - fakeMs, step: step);

  group('the beat', () {
    late _Haptics haptics;
    late _Audio audio;

    Future<AppModel> model(WidgetTester tester) async {
      haptics = _Haptics();
      audio = _Audio();
      final m = (await tester.runAsync(() => buildTestApp(haptics: haptics, audio: audio, clock: () => _now)))!;
      addTearDown(m.dispose);
      return m;
    }

    /// The phases [c] goes through, from the one it is in now.
    List<UiPhase> phases(GameController c) {
      final seen = [c.phase];
      c.addListener(() {
        if (seen.lastOrNull != c.phase) seen.add(c.phase);
      });
      return seen;
    }

    testWidgets('nothing fits after the move: the hand stays in view for a beat, then the result', (tester) async {
      final m = await model(tester);
      final c = GameController(app: m, state: _game(m, _oneHole, [_mono, _square, _square]));
      final seen = phases(c);

      _playCorner(c);
      expect(c.phase, UiPhase.resolving);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.state.overReason, GameOverReason.noFit, reason: 'fixture: the squares fit nowhere');
      expect(c.phase, UiPhase.outOfMoves, reason: 'not the result yet');
      expect(c.showOutOfMoves, isTrue, reason: 'no hand was dealt: the banner is up at once');
      expect(c.outOfMovesDim, isTrue);
      expect(c.inputLocked, isTrue);
      final start = c.outOfMovesAt;
      expect(start, Motion.settle.inMilliseconds);
      expect(audio.played.where((p) => p.id == SoundId.invalid), [_thud]);
      expect(haptics.kinds.last, HapticKind.warning);
      expect(audio.ids, isNot(contains(SoundId.gameOver)));
      expect(c.endResult, isNull);

      // Locked: the pieces cannot be picked up, tapped or helped.
      expect(c.startDrag(1, Offset.zero), isFalse);
      c.tapPiece(1);
      expect(c.selectedPiece, isNull);
      c.tapPowerup(PowerupType.hammer);
      expect(c.phase, UiPhase.outOfMoves);

      // The shake and the sweep run on the board's frames, then it is still.
      await waitUntil(tester, start + 200);
      expect(c.animating, isTrue, reason: 'the pieces shake');
      await waitUntil(tester, start + OutOfMovesBeat.fxMs + 60);
      expect(c.animating, isFalse, reason: 'no frames while nothing moves');
      // The result is worked out now, while the board is still.
      final result = c.endResult;
      expect(result, isNotNull);
      expect(c.phase, UiPhase.outOfMoves);

      await waitUntil(tester, start + OutOfMovesBeat.holdMs - 10);
      expect(c.phase, UiPhase.outOfMoves, reason: 'about 1.1 s');
      await waitUntil(tester, start + OutOfMovesBeat.holdMs + 10);
      expect(c.phase, UiPhase.over);
      expect(seen, [UiPhase.idle, UiPhase.resolving, UiPhase.outOfMoves, UiPhase.over]);
      expect(audio.ids, contains(SoundId.gameOver));
      expect(identical(c.endResult, result), isTrue, reason: 'kept, not worked out again in this frame');
      expect(c.showOutOfMoves, isFalse, reason: 'the banner gives way to the result');
      expect(c.outOfMovesDim, isTrue, reason: 'the board stays dim under the result');
      expect(c.canDoubleXp || c.canContinue, isTrue, reason: 'the result offers its rewards as before');
      c.dispose();
    });

    testWidgets('a stuck ending: the beat, then the stuck panel; ending it by choice skips the beat', (tester) async {
      final m = await model(tester);
      final real = _realLastMove(m);
      final c = GameController(app: m, state: real.before);
      expect(c.phase, UiPhase.idle);
      final seen = phases(c);

      _play(c, real.last);
      for (var i = 0; i < 200 && c.phase == UiPhase.resolving; i++) {
        await wait(tester, 10);
      }
      expect(c.state.status, GameStatus.stuck, reason: 'fixture: the bot got stuck here');
      expect(c.phase, UiPhase.outOfMoves);
      // After the hand this move may have dealt has landed.
      final landed = c.handDealtAt + Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds;
      await waitUntil(tester, math.max(fakeMs, landed) + 10);
      expect(c.showOutOfMoves, isTrue);
      expect(audio.played.where((p) => p.id == SoundId.invalid), [_thud]);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 10);
      expect(c.phase, UiPhase.stuck);
      expect(seen, [UiPhase.idle, UiPhase.resolving, UiPhase.outOfMoves, UiPhase.stuck]);
      expect(c.endResult, isNull, reason: 'a stuck game has no result');
      expect(audio.ids, isNot(contains(SoundId.gameOver)));

      // Bitir: the player has seen 'Yer kalmadı' already.
      c.endGame();
      await wait(tester, 20);
      expect(c.phase, UiPhase.over);
      expect(seen.sublist(4), [UiPhase.resolving, UiPhase.over]);
      expect(audio.played.where((p) => p.id == SoundId.invalid), hasLength(1));
      expect(audio.ids, contains(SoundId.gameOver));
      expect(c.endResult, isNotNull);
      c.dispose();
    });

    testWidgets('a hand the last move dealt lands before the beat starts', (tester) async {
      final m = await model(tester);
      final c = GameController(app: m, state: _game(m, _oneHole, [_mono, null, null]));

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.state.handCounter, greaterThan(1), reason: 'fixture: a new hand was dealt');
      expect(c.state.overReason, GameOverReason.noFit, reason: 'fixture: nothing fits the full board');
      final landed = c.handDealtAt + Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds;
      expect(c.phase, UiPhase.outOfMoves, reason: 'locked while the hand slides in');
      expect(c.showOutOfMoves, isFalse);
      expect(audio.ids, isNot(contains(SoundId.invalid)));

      await waitUntil(tester, landed + 10);
      expect(c.showOutOfMoves, isTrue);
      expect(c.outOfMovesAt, closeTo(landed, 10));
      expect(audio.played.where((p) => p.id == SoundId.invalid), [_thud]);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs - 10);
      expect(c.phase, UiPhase.outOfMoves);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 10);
      expect(c.phase, UiPhase.over);
      c.dispose();
    });

    testWidgets('reduce motion: only the banner, for 600 ms', (tester) async {
      final m = await model(tester);
      final c = GameController(app: m, state: _game(m, _oneHole, [_mono, _square, _square]))..reduceMotion = true;

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.showOutOfMoves, isTrue);
      final start = c.outOfMovesAt;
      expect(audio.played.where((p) => p.id == SoundId.invalid), [_thud], reason: 'sound and touch stay');
      // The HUD counts the move's point up first.
      await waitUntil(tester, math.max(start + 200, c.scoreAt + Motion.counter.inMilliseconds + 10));
      expect(c.animating, isFalse, reason: 'no shake, no sweep: nothing to paint');
      await waitUntil(tester, start + OutOfMovesBeat.holdReducedMs - 10);
      expect(c.phase, UiPhase.outOfMoves);
      expect(c.endResult, isNotNull, reason: 'worked out halfway');
      await waitUntil(tester, start + OutOfMovesBeat.holdReducedMs + 10);
      expect(c.phase, UiPhase.over);
      c.dispose();
    });

    testWidgets("playing the daily's last hand goes straight to the result, with the mission chime", (tester) async {
      final m = await model(tester);
      final limit = m.dataFor('tr')!.config.dailyHandLimit;
      final c = GameController(
        app: m,
        state: _game(m, _empty, [_mono, null, null], mode: GameMode.daily, handCounter: limit),
        dailyDay: m.today,
      );
      final seen = phases(c);

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.state.overReason, GameOverReason.handLimit);
      expect(c.phase, UiPhase.over);
      expect(seen, [UiPhase.idle, UiPhase.resolving, UiPhase.over], reason: 'no beat for a success');
      expect(audio.ids, contains(SoundId.missionDone));
      expect(audio.ids, isNot(contains(SoundId.gameOver)));
      expect(audio.ids, isNot(contains(SoundId.invalid)));
      await wait(tester, 50);
      expect(c.endResult?.dailyResult, isNotNull, reason: 'recorded as before');
      c.dispose();
    });

    testWidgets('a daily that runs out of room gets the beat and the game-over sound', (tester) async {
      final m = await model(tester);
      final c = GameController(
        app: m,
        state: _game(m, _oneHole, [_mono, _square, null], mode: GameMode.daily, handCounter: 5),
        dailyDay: m.today,
      );

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.state.overReason, GameOverReason.noFit);
      expect(c.phase, UiPhase.outOfMoves);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 10);
      expect(c.phase, UiPhase.over);
      expect(audio.ids, contains(SoundId.gameOver));
      expect(audio.ids, isNot(contains(SoundId.missionDone)));
      await wait(tester, 50);
      expect(c.endResult?.dailyResult, isNotNull);
      c.dispose();
    });

    testWidgets('leaving during the beat records the result once, and nothing plays after', (tester) async {
      final m = await model(tester);
      final games = m.profile.totalGames;
      final c = GameController(app: m, state: _game(m, _oneHole, [_mono, _square, _square]));

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.phase, UiPhase.outOfMoves);
      await c.leaveFinishedGame(); // back or Ana menü
      expect(c.endRecorded, isTrue);
      expect(m.profile.totalGames, games + 1);
      final recorded = c.endResult;
      expect(recorded, isNotNull);

      final heard = audio.played.length;
      var notified = 0;
      c.addListener(() => notified++);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 1000);
      expect(c.phase, UiPhase.outOfMoves, reason: 'the screen slides away as the player last saw it');
      expect(c.inputLocked, isTrue);
      expect(notified, 0, reason: 'no result comes up on the way out');
      expect(audio.played, hasLength(heard), reason: 'no game-over sound over the next screen');
      expect(identical(c.endResult, recorded), isTrue, reason: 'not replaced by a preview');
      await c.leaveFinishedGame();
      expect(m.profile.totalGames, games + 1, reason: 'recorded once');
      c.dispose();
    });

    testWidgets('back while the dealt hand slides in: no beat, no sound, nothing comes up', (tester) async {
      final m = await model(tester);
      var here = true;
      final c = GameController(app: m, state: _game(m, _oneHole, [_mono, null, null]))..onScreen = () => here;
      var notified = 0;

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.phase, UiPhase.outOfMoves);
      expect(c.showOutOfMoves, isFalse, reason: 'fixture: the new hand is still sliding in');
      // Back: the route is popped (not current) and the result recorded.
      here = false;
      await c.leaveFinishedGame();
      final recorded = c.endResult;
      c.addListener(() => notified++);
      final heard = audio.played.length;

      await wait(tester, 2000);
      expect(c.phase, UiPhase.outOfMoves);
      expect(c.outOfMovesAt, lessThan(GameController.never), reason: 'the beat never started');
      expect(audio.played, hasLength(heard), reason: 'no thud, no game-over sound');
      expect(notified, 0, reason: 'nothing comes up on the screen sliding away');
      expect(identical(c.endResult, recorded), isTrue);
      c.dispose();
    });

    testWidgets('back during a stuck beat: the panel does not come up on the screen sliding away', (tester) async {
      final m = await model(tester);
      var here = true;
      final c = GameController(
        app: m,
        state: _game(m, _holes, [_mono, _square, _square], powerups: {PowerupType.hammer: 1}),
      )..onScreen = () => here;
      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.showOutOfMoves, isTrue);
      expect(c.state.status, GameStatus.stuck);

      // Back: the route is popped (not current); a stuck game has no result.
      here = false;
      await c.leaveFinishedGame();
      expect(c.endRecorded, isFalse);
      var notified = 0;
      c.addListener(() => notified++);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 10);
      expect(c.phase, UiPhase.outOfMoves);
      expect(notified, 0);
      expect(m.savedClassic?.status, GameStatus.stuck, reason: 'saved, to come back to');
      c.dispose();
    });

    testWidgets('a sheet over the game as the beat ends: the result is ready under it, in silence', (tester) async {
      final m = await model(tester);
      // A result with a record and a level-up: each would cheer.
      m.profile
        ..setBestScore('tr', 40)
        ..totalXp = Levels.xpToNext(1) - 1;
      var here = true;
      final c = GameController(app: m, state: _game(m, _oneHole, [_mono, _square, _square], score: 50))
        ..onScreen = () => here;
      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.showOutOfMoves, isTrue);
      final heard = audio.played.length;
      expect(haptics.kinds.last, HapticKind.warning, reason: "the beat's own touch");
      final felt = haptics.kinds.length;

      here = false;
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 10);
      expect(c.phase, UiPhase.over);
      expect(c.endResult, isNotNull, reason: 'shown as soon as the sheet goes');
      expect(c.endResult!.newRecord, isTrue, reason: 'fixture: a record');
      expect(c.endResult!.rewards.whereType<LevelUpReward>(), isNotEmpty, reason: 'fixture: a level-up');
      expect(c.endRecorded, isFalse, reason: 'a classic result is recorded when the player leaves it');
      expect(c.canContinue, isTrue);
      await wait(tester, 1500, step: 50);
      here = true; // the sheet goes: the result is there, and stays quiet
      await wait(tester, 1500, step: 50);
      expect(audio.played, hasLength(heard), reason: 'no game-over, record or level-up sound under a sheet');
      expect(haptics.kinds, hasLength(felt), reason: 'and no touch');
      c.dispose();
    });

    testWidgets('a move past the record that leaves the game stuck: no cheer inside the beat, only the HUD turns', (
      tester,
    ) async {
      final m = await model(tester);
      _levelAtHand(m);
      m.profile.setBestScore('tr', 10);
      // The R of KAR, and two squares that will not fit once it has popped.
      final r = Piece(ShapeCatalog.byFamily[ShapeFamily.mono]!.first, const ['R']);
      final c = GameController(
        app: m,
        state: _game(m, _kaLast, [r, _square, _square], score: 10, powerups: {PowerupType.hammer: 1}),
      );
      final seen = phases(c);
      expect(c.runBest, 10);

      c.tapPiece(0);
      c.tapCell(Grid.indexOf(2, 0));
      expect(c.moveWordsA11y, startsWith('kar,'), reason: 'fixture: KAR');
      expect(c.state.score, greaterThan(10), reason: 'fixture: past the record');
      expect(c.state.status, GameStatus.stuck, reason: 'fixture: only a hammer blow helps');
      expect(c.toasts.whereType<LevelToast>(), isNotEmpty, reason: 'fixture: the mission pays a level-up');
      for (var i = 0; i < 300 && c.phase != UiPhase.stuck; i++) {
        await wait(tester, 10);
      }
      expect(seen, [UiPhase.idle, UiPhase.resolving, UiPhase.outOfMoves, UiPhase.stuck]);
      expect(c.pastRecord, isTrue, reason: "the HUD's chip turns");
      await wait(tester, 2000, step: 50);
      expect(c.effects.where((e) => e.asset == AssetPaths.fxNewRecord), isEmpty, reason: 'no crown');
      expect(audio.ids, isNot(contains(SoundId.newRecord)), reason: 'no record chime, not even after the beat');
      expect(audio.ids, isNot(contains(SoundId.levelUp)), reason: 'no level-up chime');
      expect(audio.played.where((p) => p.id == SoundId.missionDone), isEmpty, reason: 'no mission chime');
      expect(haptics.kinds, isNot(contains(HapticKind.success)), reason: 'no win buzz');
      expect(haptics.kinds.last, HapticKind.warning, reason: "the beat's warning is the last touch");
      expect(audio.played.where((p) => p.id == SoundId.invalid), [_thud]);
      c.dispose();
    });

    testWidgets('leaving a daily during the beat records it once, as the result would', (tester) async {
      final m = await model(tester);
      final games = m.profile.totalGames;
      final c = GameController(
        app: m,
        state: _game(m, _oneHole, [_mono, _square, null], mode: GameMode.daily, handCounter: 5),
        dailyDay: m.today,
      );
      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.phase, UiPhase.outOfMoves);
      expect(m.dailyDoneToday, isFalse);

      await c.leaveFinishedGame(); // back
      expect(c.endRecorded, isTrue);
      expect(c.endResult?.dailyResult, isNotNull, reason: "today's puzzle is done");
      expect(m.dailyDoneToday, isTrue);
      expect(m.profile.totalGames, games + 1);
      final heard = audio.played.length;
      var notified = 0;
      c.addListener(() => notified++);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 1000);
      expect(c.phase, UiPhase.outOfMoves, reason: 'the screen slides away as the player last saw it');
      expect(notified, 0);
      expect(audio.played, hasLength(heard));
      await c.leaveFinishedGame();
      expect(m.profile.totalGames, games + 1, reason: 'recorded once');
      c.dispose();
    });

    testWidgets('leaving, during the beat, a daily already done today pays nothing again', (tester) async {
      final m = await model(tester);
      GameState daily() => _game(m, _oneHole, [_mono, _square, null], mode: GameMode.daily, handCounter: 5);
      // Today's puzzle, finished and recorded already.
      final done = m.engine!.apply(daily(), const PlaceAction(0, 0, 0)).state;
      expect(done.isOver, isTrue);
      await tester.runAsync(() => m.recordGameEnd(done));
      expect(m.dailyDoneToday, isTrue);
      final games = m.profile.totalGames, xp = m.profile.totalXp;

      final c = GameController(app: m, state: daily(), dailyDay: m.today);
      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.phase, UiPhase.outOfMoves);
      await c.leaveFinishedGame();
      expect(c.endRecorded, isTrue, reason: 'nothing left to record');
      expect(c.endResult, isNull, reason: 'no result, as the result sheet would have none');
      expect(m.profile.totalGames, games);
      expect(m.profile.totalXp, xp);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 500);
      c.dispose();
    });

    testWidgets('a game opened stuck or over has no beat', (tester) async {
      final m = await model(tester);
      final stuck = _game(m, _holes, [_square, _square, _square], powerups: {PowerupType.hammer: 1});
      expect(stuck.status, GameStatus.stuck, reason: 'fixture');
      final c = GameController(app: m, state: stuck);
      expect(c.phase, UiPhase.stuck);
      expect(c.outOfMovesDim, isFalse);
      c.dispose();

      final over = GameController(app: m, state: finishedClassicGame(m));
      expect(over.phase, UiPhase.over);
      await wait(tester, 20);
      expect(over.phase, UiPhase.over);
      expect(over.showOutOfMoves, isFalse);
      expect(audio.ids, isNot(contains(SoundId.invalid)));
      over.dispose();
    });

    testWidgets('a power-up that does not help a stuck game says nothing new, and the board is lit to pick', (
      tester,
    ) async {
      final m = await model(tester);
      final c = GameController(
        app: m,
        state: _game(m, _holes, [_mono, _square, _square], powerups: {PowerupType.hammer: 2}),
      );
      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.phase, UiPhase.outOfMoves);
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 10);
      expect(c.phase, UiPhase.stuck);
      expect(c.outOfMovesDim, isTrue, reason: 'dim under the stuck panel');
      final seen = phases(c);

      // A hammer blow that leaves only single holes: still stuck, said already.
      c.tapPowerup(PowerupType.hammer);
      expect(c.outOfMovesDim, isFalse, reason: 'the tiles to pick are lit');
      c.tapCell(Grid.indexOf(1, 0));
      expect(c.state.actions.last, isA<HammerAction>());
      await wait(tester, 600);
      expect(c.state.status, GameStatus.stuck);
      expect(c.phase, UiPhase.stuck);
      expect(seen, [UiPhase.stuck, UiPhase.pickHammerCell, UiPhase.resolving, UiPhase.stuck]);
      expect(audio.played.where((p) => p.id == SoundId.invalid), hasLength(1), reason: 'only the first beat');
      expect(c.outOfMovesDim, isFalse, reason: 'no sweep came before this stuck panel');
      c.dispose();
    });
  });

  group('the beat on the board', () {
    test('each piece shakes 3 times, a little, one after the other, and is still by the end', () {
      double peak(int rank) {
        var p = 0.0;
        for (var ms = 0.0; ms <= OutOfMovesBeat.fxMs; ms += 1) {
          p = math.max(p, OutOfMovesBeat.shake(ms, rank).abs());
        }
        return p;
      }

      int swings(int rank) {
        var n = 0;
        var last = 0.0;
        for (var ms = 0.0; ms <= OutOfMovesBeat.fxMs; ms += 1) {
          final v = OutOfMovesBeat.shake(ms, rank);
          if (v != 0 && last != 0 && v.sign != last.sign) n++;
          if (v != 0) last = v;
        }
        return n;
      }

      for (var rank = 0; rank < 3; rank++) {
        expect(peak(rank), lessThanOrEqualTo(OutOfMovesBeat.shakeAmp));
        expect(peak(rank), greaterThan(OutOfMovesBeat.shakeAmp * 0.8), reason: 'visible');
        expect(swings(rank), 5, reason: '3 cycles');
        final from = rank * OutOfMovesBeat.shakeStaggerMs;
        expect(OutOfMovesBeat.shake(from, rank), 0, reason: 'piece $rank starts after the one before');
        expect(OutOfMovesBeat.shake(from + OutOfMovesBeat.shakeMs, rank), 0);
        for (var ms = OutOfMovesBeat.fxMs; ms < OutOfMovesBeat.holdMs; ms += 7) {
          expect(OutOfMovesBeat.shake(ms, rank), 0, reason: 'still from fxMs on');
        }
      }
      expect(OutOfMovesBeat.shake(40, 1), 0, reason: 'the second waits its turn');
      expect(OutOfMovesBeat.shake(40, 0), isNot(0));
    });

    test('the tiles dim in a diagonal sweep from the top left, done by the end', () {
      expect(OutOfMovesBeat.dim(0, 0, 0), 0);
      expect(OutOfMovesBeat.dim(OutOfMovesBeat.dimFadeMs, 0, 0), 1);
      expect(OutOfMovesBeat.dim(100, 7, 7), 0, reason: 'the far corner has not started');
      final mid = OutOfMovesBeat.dim(200, 2, 3);
      expect(mid, greaterThan(0));
      expect(mid, lessThan(1));
      expect(OutOfMovesBeat.dim(200, 3, 2), mid, reason: 'one diagonal dims together');
      expect(OutOfMovesBeat.dim(200, 0, 0), greaterThanOrEqualTo(mid));
      expect(OutOfMovesBeat.dim(200, 4, 4), lessThanOrEqualTo(mid));
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          expect(OutOfMovesBeat.dim(OutOfMovesBeat.fxMs, x, y), 1, reason: 'all dimmed by fxMs');
        }
      }
      expect(OutOfMovesBeat.dimAlpha, 0.35);
    });
  });

  group('on the game screen', () {
    setUpAll(() async {
      await loadAppFonts(); // the test font's square glyphs would overflow
      await AssetIndex.load();
    });

    Future<GameController> open(WidgetTester tester, AppModel m, Locale locale, GameState s) async {
      m.profile
        ..tutorialDone = true
        ..introSeen = true;
      await tester.pumpWidget(HarfBlokApp(model: m, locale: locale));
      await wait(tester, 1500, step: 100);
      tester.state<NavigatorState>(find.byType(Navigator).first).push(GameScreen.route(s));
      await wait(tester, 1200, step: 100);
      return tester.widget<BoardView>(find.byType(BoardView)).controller;
    }

    testWidgets('the banner sits on the board during the beat, then the stuck panel comes up', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      const locale = Locale('tr');
      final l = lookupL10n(locale);
      final m = (await tester.runAsync(() => buildTestApp(clock: () => _now)))!;
      final c = await open(
        tester,
        m,
        locale,
        _game(m, _oneHole, [_mono, _square, _square], powerups: {PowerupType.joker: 1}),
      );

      final pauseBtn = find.byWidgetPredicate((w) => w is IconBtn && w.icon == AppIconName.pause);
      Color pauseInk() => tester.widget<AppIcon>(find.descendant(of: pauseBtn, matching: find.byType(AppIcon))).color!;
      expect(tester.widget<IconBtn>(pauseBtn).onPressed, isNotNull);
      expect(pauseInk().a, 1);
      expect(tester.getSemantics(find.bySemanticsLabel(l.pause)), isSemantics(isButton: true, hasEnabledState: false));

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0 + OutOfMovesBeat.bannerIn.inMilliseconds);
      expect(c.phase, UiPhase.outOfMoves);
      final banner = find.text(l.stuckTitle);
      expect(banner, findsOneWidget);
      // The pause button rests through the beat, and looks and reads so.
      expect(tester.widget<IconBtn>(pauseBtn).onPressed, isNull);
      expect(pauseInk().a, lessThan(0.5), reason: 'dimmed');
      expect(
        tester.getSemantics(find.bySemanticsLabel(l.pause)),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      expect(find.byType(StuckPanel), findsNothing, reason: 'the panel waits');
      expect(tester.getRect(find.byType(BoardView)).contains(tester.getCenter(banner)), isTrue);
      expect(find.ancestor(of: banner, matching: find.byType(IgnorePointer)), findsWidgets);
      expect(tester.getSemantics(banner), isSemantics(label: l.stuckTitle, isLiveRegion: true));
      expect(_scaling(banner), findsOneWidget, reason: 'it scales in');

      // The pause button opens nothing now: the panel is a moment away.
      await tester.tap(find.bySemanticsLabel(l.pause));
      await wait(tester, 400, step: 50);
      expect(find.text(l.paused), findsNothing);

      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs + 500, step: 50);
      expect(c.phase, UiPhase.stuck);
      expect(find.byType(StuckPanel), findsOneWidget);
      expect(find.text(l.stuckTitle), findsOneWidget, reason: "the panel's title; the banner is gone");
      expect(find.text(l.paused), findsNothing, reason: 'the tap in the beat opens no pause sheet later either');
      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    /// A classic game whose last move ends it with a record and a level-up
    /// (each of which would cheer), opened on [locale]; the pause button.
    Future<({GameController c, AppModel m, _Audio audio, _Haptics haptics, Finder pause})> lastMove(
      WidgetTester tester,
      Locale locale,
    ) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final audio = _Audio(), haptics = _Haptics();
      final m = (await tester.runAsync(() => buildTestApp(audio: audio, haptics: haptics, clock: () => _now)))!;
      m.profile
        ..setBestScore('tr', 40)
        ..totalXp = Levels.xpToNext(1) - 1;
      final c = await open(tester, m, locale, _game(m, _oneHole, [_mono, _square, _square], score: 50));
      final pause = find.byWidgetPredicate((w) => w is IconBtn && w.icon == AppIconName.pause);
      return (c: c, m: m, audio: audio, haptics: haptics, pause: pause);
    }

    /// What a run out of moves, its result and its cheers would sound like.
    const ending = [SoundId.invalid, SoundId.gameOver, SoundId.newRecord, SoundId.levelUp];

    testWidgets('pause as the last move resolves: no beat behind the sheet, the result waits there in silence', (
      tester,
    ) async {
      const locale = Locale('tr');
      final l = lookupL10n(locale);
      final (:c, :m, :audio, :haptics, :pause) = await lastMove(tester, locale);

      _playCorner(c);
      expect(c.phase, UiPhase.resolving);
      await tester.tap(pause);
      await wait(tester, 400, step: 50);
      expect(find.text(l.paused), findsOneWidget, reason: 'the pause sheet opens as the move resolves');
      await wait(tester, 2500, step: 50);
      expect(c.phase, UiPhase.over, reason: 'the result is ready under the sheet');
      expect(c.outOfMovesAt, lessThan(GameController.never), reason: 'no beat behind the sheet');
      expect(c.endResult!.newRecord, isTrue, reason: 'fixture: a record');
      expect(c.endResult!.rewards.whereType<LevelUpReward>(), isNotEmpty, reason: 'fixture: a level-up');

      await tester.tap(find.text(l.resume));
      await wait(tester, 2000, step: 50);
      expect(find.text(l.playAgain), findsOneWidget, reason: 'the result, once the sheet goes');
      expect(audio.ids.where(ending.contains), isEmpty, reason: 'it came up in silence');
      expect(haptics.kinds, isNot(contains(HapticKind.warning)));
      expect(haptics.kinds, isNot(contains(HapticKind.success)));
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('restart over a game that ended behind the pause sheet records it first', (tester) async {
      const locale = Locale('en');
      final l = lookupL10n(locale);
      final (:c, :m, :audio, :haptics, :pause) = await lastMove(tester, locale);
      final games = m.profile.totalGames;

      _playCorner(c);
      final score = c.state.score;
      await tester.tap(pause);
      await wait(tester, 2500, step: 50);
      expect(c.phase, UiPhase.over);
      expect(c.endRecorded, isFalse, reason: 'a classic result is recorded when the player leaves it');

      await tester.tap(find.text(l.restart));
      await wait(tester, 600, step: 50);
      expect(find.text(l.restartConfirmTitle), findsOneWidget);
      await tester.tap(find.text(l.restart));
      await wait(tester, 1000, step: 50);
      expect(m.profile.totalGames, games + 1, reason: 'the finished game was recorded');
      expect(m.profile.bestScoreFor('tr'), score, reason: 'with its record');
      expect(c.phase, UiPhase.idle, reason: 'then the new game');
      expect(c.state.actions, isEmpty);
      expect(c.runBest, score, reason: 'played against the record just set');
      expect(audio.ids.where(ending.contains), isEmpty, reason: 'no sound of the old game');
      expect(haptics.kinds, isNot(contains(HapticKind.success)));
      await wait(tester, 1500, step: 50);
      expect(m.profile.totalGames, games + 1, reason: 'recorded once');
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('system back late in the beat: home, recorded once, and no result or sound on the way', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const locale = Locale('en');
      final l = lookupL10n(locale);
      final audio = _Audio();
      final m = (await tester.runAsync(() => buildTestApp(audio: audio, clock: () => _now)))!;
      final games = m.profile.totalGames;
      final c = await open(tester, m, locale, _game(m, _oneHole, [_mono, _square, _square]));

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0);
      expect(c.showOutOfMoves, isTrue);
      // Back just before the beat would end: it ends while the screen slides away.
      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdMs - 100);
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.navigation.name,
        SystemChannels.navigation.codec.encodeMethodCall(const MethodCall('popRoute')),
        (_) {},
      );
      for (var i = 0; i < 40; i++) {
        await wait(tester, 20);
        expect(find.text(l.playAgain), findsNothing, reason: 'no result on the screen sliding away');
      }
      expect(find.byType(GameScreen), findsNothing);
      expect(m.profile.totalGames, games + 1, reason: 'recorded on the way out');
      expect(audio.ids, isNot(contains(SoundId.gameOver)));
      expect(audio.played.where((p) => p.id == SoundId.invalid), [_thud]);
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('German, small screen, large text, reduce motion: the banner fits, then the result', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2; // the app clamps this to 1.35
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      const locale = Locale('de');
      final l = lookupL10n(locale);
      final m = (await tester.runAsync(() => buildTestApp(clock: () => _now)))!;
      final c = await open(tester, m, locale, _game(m, _oneHole, [_mono, _square, _square]));
      expect(c.reduceMotion, isTrue);

      _playCorner(c);
      await wait(tester, Motion.settle.inMilliseconds + 10.0 + OutOfMovesBeat.bannerIn.inMilliseconds);
      expect(find.text(l.stuckTitle), findsOneWidget);
      expect(_scaling(find.text(l.stuckTitle)), findsNothing, reason: 'no scale with reduce motion, only the fade');
      // The tiles dim at once, all of them, instead of in a sweep.
      final ground = tester.element(find.byType(BoardView)).palette.background;
      var veils = 0;
      bool veil(Symbol method, List<dynamic> args) {
        if (method != #drawRRect) return true;
        final colour = (args[1] as Paint).color;
        if ((colour.r - ground.r).abs() < 0.01 &&
            (colour.g - ground.g).abs() < 0.01 &&
            (colour.b - ground.b).abs() < 0.01 &&
            (colour.a - OutOfMovesBeat.dimAlpha).abs() < 0.01) {
          veils++;
        }
        return true;
      }

      expect(find.byType(BoardView), paints..everything(veil));
      final filled = [for (var i = 0; i < 64; i++) i].where((i) => c.state.grid.isFilled(i)).length;
      expect(veils, filled, reason: 'every filled tile, fully dimmed, right as the beat starts');
      expect(find.text(l.playAgain), findsNothing);
      expect(tester.takeException(), isNull);

      await waitUntil(tester, c.outOfMovesAt + OutOfMovesBeat.holdReducedMs + 600, step: 50);
      expect(c.phase, UiPhase.over);
      expect(find.text(l.playAgain), findsOneWidget);
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });
}
