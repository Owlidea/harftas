// The touch and sound feel of a move (1.2). A piece put back on the tray is
// not a mistake: it springs home without a buzz or a sound. Let go over the
// board where it does not fit, it gets a gentle tap and a quiet sound, and a
// tapped placement that does not fit is a warning. The dragged piece ticks
// as it is picked up and as it snaps onto each new cell, at most every 45 ms.
// A combo feels stronger than one word on Android too (two firm taps there:
// its heavy impact is a faint tick), the long vibrate() buzz is kept for real
// wins (an emptied board, a new record), and a mission or level-up won
// mid-game chimes once the move has settled.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/progress/levels.dart';
import 'package:harfblok/progress/missions.dart';
import 'package:harfblok/services/audio_service.dart';
import 'package:harfblok/services/haptics_service.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/theme/tokens.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 12, 24, 9);

// The argument 'HapticFeedback.vibrate' carries: the feedback type, or null
// for the plain vibrate() buzz.
const _light = 'HapticFeedbackType.lightImpact';
const _medium = 'HapticFeedbackType.mediumImpact';
const _heavy = 'HapticFeedbackType.heavyImpact';
const _selection = 'HapticFeedbackType.selectionClick';
const _success = 'HapticFeedbackType.successNotification';
const _warning = 'HapticFeedbackType.warningNotification';
const String? _buzz = null;

/// The haptics the game asked for, in order.
class _Haptics implements HapticsService {
  final kinds = <HapticKind>[];

  int count(HapticKind kind) => kinds.where((k) => k == kind).length;

  @override
  set enabled(bool v) {}
  @override
  void play(HapticKind kind) => kinds.add(kind);
}

/// The sounds the game asked for, with their volumes.
class _Audio implements AudioService {
  final played = <({SoundId id, double volume})>[];

  List<SoundId> get ids => [for (final p in played) p.id];

  @override
  Future<void> init() async {}
  @override
  void play(SoundId id, {double volume = 1, double pitch = 1}) => played.add((id: id, volume: volume));
  @override
  set soundEnabled(bool v) {}
  @override
  set musicEnabled(bool v) {}
  @override
  void dispose() {}
}

const _empty = ['........', '........', '........', '........', '........', '........', '........', '........'];

/// Full but for a 2×2 hole in the bottom right corner.
const _full = ['EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEE..', 'EEEEEE..'];

/// K A _ : an R makes KAR, and the board is empty after it pops.
const _kaOnly = ['KA......', '........', '........', '........', '........', '........', '........', '........'];

/// The same with one tile more, so the board is not emptied.
const _kaAndOne = ['KA......', '........', '........', '........', '........', '........', '........', '.......E'];

/// K A _ on a crowded board: once KAR has popped, no 2×2 piece fits.
const _kaLast = ['KA.....E', 'EE.EEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE'];

Piece _piece(ShapeFamily family, String letter) {
  final shape = ShapeCatalog.byFamily[family]!.first;
  return Piece(shape, List.filled(shape.size, letter));
}

List<Piece> _monos(String letters) => [for (final l in letters.split('')) _piece(ShapeFamily.mono, l)];

Future<AppModel> _model(_Haptics haptics, _Audio audio) async {
  final m = await buildTestApp(haptics: haptics, audio: audio, clock: () => _now);
  addTearDown(m.dispose);
  // No daily mission of the test date gets in the way; tests add their own.
  m.profile
    ..missionsDay = m.today.toString()
    ..missions = [];
  return m;
}

/// A classic game of [m] on [rows] ('.' is empty) with [hand] and no
/// power-ups, on a measured 320 × 320 board.
GameController _controller(AppModel m, List<String> rows, List<Piece?> hand) {
  final e = m.engine!;
  final s = e.newGame(
    seed: 3,
    mode: GameMode.classic,
    startedAt: m.clock(),
    powerups: {for (final t in PowerupType.values) t: 0},
  );
  final c = GameController(
    app: m,
    state: e.revalidate(s.copyWith(grid: Grid.fromRows(rows), hand: hand)),
  )..geometry = const BoardGeometry(Rect.fromLTWH(20, 120, 320, 320));
  addTearDown(c.dispose);
  return c;
}

/// Where the finger goes for hand piece [i]'s shadow to land on cell (x, y):
/// the dragged piece floats Motion.dragLift above the finger.
Offset _aim(GameController c, int i, int x, int y) {
  final g = c.geometry!;
  final shape = c.state.hand[i]!.shape;
  final lifted = g.pieceSize(shape, Motion.dragScale);
  final plain = g.pieceSize(shape);
  final shadow = g.rect.topLeft + Offset(g.padding + x * g.step, g.padding + y * g.step);
  return shadow + Offset(plain.width / 2, Motion.dragLift + (lifted.height + plain.height) / 2);
}

/// Below the board, where the tray is.
Offset _tray(GameController c) => Offset(c.geometry!.rect.center.dx, c.geometry!.rect.bottom + 120);

/// Today's one mission: a word of 3 letters or more. KAR, which finishes it,
/// is in the Kelime Defteri already: a word never built before chimes as well
/// (test/ui/word_label_test.dart), and these tests listen for the mission.
void _missionAtHand(AppModel m) {
  m.profile.missions = [const Mission(type: MissionType.wordsOfLength, tier: MissionTier.easy, target: 1, length: 3)];
  m.wordbookFor('tr').add('KAR', 4, m.today);
}

/// Places the R of hand slot 0 after K A with the player's two taps.
void _playR(GameController c) {
  c.tapPiece(0);
  c.tapCell(Grid.indexOf(2, 0));
  expect(c.state.actions.first, isA<PlaceAction>(), reason: 'the R was placed');
}

/// Waits, in real time, for the move's timers.
Future<void> _until(bool Function() done, String what) async {
  for (var i = 0; i < 500 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue, reason: what);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SystemHaptics', () {
    late List<Object?> sent;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      sent = [];
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') sent.add(call.arguments);
        return null;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    /// What [kind] sends to the platform, a late second tap included.
    Future<List<Object?>> feel(WidgetTester tester, HapticKind kind) async {
      sent.clear();
      SystemHaptics().play(kind);
      await tester.pump(SystemHaptics.comboGap * 2);
      return List.of(sent);
    }

    // TargetPlatformVariant sets debugDefaultTargetPlatformOverride and
    // clears it again before the test ends.
    testWidgets('iOS: every kind has its UIKit feedback', (tester) async {
      final expected = <HapticKind, List<Object?>>{
        HapticKind.place: [_light],
        HapticKind.word: [_medium],
        HapticKind.combo: [_heavy],
        HapticKind.success: [_success],
        HapticKind.warning: [_warning],
        HapticKind.invalid: [_medium],
        HapticKind.softInvalid: [_light],
        HapticKind.snap: [_selection],
        HapticKind.button: [_selection],
      };
      for (final kind in HapticKind.values) {
        expect(await feel(tester, kind), expected[kind], reason: kind.name);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('Android: tuned to its haptics, and a snap is silent', (tester) async {
      final expected = <HapticKind, List<Object?>>{
        HapticKind.place: [_light],
        HapticKind.word: [_medium],
        HapticKind.combo: [_medium, _medium],
        HapticKind.success: [_buzz],
        HapticKind.warning: [_medium],
        HapticKind.invalid: [_medium],
        HapticKind.softInvalid: [_light],
        HapticKind.snap: <Object?>[],
        HapticKind.button: [_selection],
      };
      for (final kind in HapticKind.values) {
        expect(await feel(tester, kind), expected[kind], reason: kind.name);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('Android: a combo is two medium taps 70 ms apart, never the faint heavy tick', (tester) async {
      SystemHaptics().play(HapticKind.combo);
      expect(sent, [_medium]);
      await tester.pump(SystemHaptics.comboGap - const Duration(milliseconds: 1));
      expect(sent, [_medium], reason: 'the second tap waits for the gap');
      await tester.pump(const Duration(milliseconds: 1));
      expect(sent, [_medium, _medium]);
      expect(await feel(tester, HapticKind.word), [_medium], reason: 'one word is one tap: the combo is stronger');
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a refused move or a snap is never the plain vibrate() buzz, only a win is', (tester) async {
      for (final kind in [HapticKind.invalid, HapticKind.softInvalid, HapticKind.snap]) {
        expect(await feel(tester, kind), isNot(contains(_buzz)), reason: kind.name);
      }
      for (final kind in HapticKind.values.where((k) => k != HapticKind.success)) {
        expect(await feel(tester, kind), isNot(contains(_buzz)), reason: kind.name);
      }
    }, variant: TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}));

    testWidgets('switched off, nothing is felt, not even the second tap of a combo', (tester) async {
      final haptics = SystemHaptics()..enabled = false;
      for (final kind in HapticKind.values) {
        haptics.play(kind);
      }
      await tester.pump(SystemHaptics.comboGap * 2);
      expect(sent, isEmpty);

      haptics
        ..enabled = true
        ..play(HapticKind.combo)
        ..enabled = false; // turned off within the gap
      await tester.pump(SystemHaptics.comboGap * 2);
      expect(sent, [_medium], reason: 'the second tap is dropped');
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('a move feels right', () {
    var fakeMs = 0.0;
    setUp(() {
      fakeMs = 0;
      GameController.debugNow = () => fakeMs;
    });
    tearDown(() => GameController.debugNow = null);

    test('a piece put back on the tray springs home without a buzz or a sound', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      final c = _controller(m, _empty, _monos('AAA'));

      expect(c.startDrag(0, _aim(c, 0, 3, 3)), isTrue);
      expect(c.dragTarget, (x: 3, y: 3), reason: 'it hovered over the board first');
      fakeMs += 100;
      c.updateDrag(_tray(c));
      expect(c.dragTarget, isNull);
      c.endDrag();

      expect(c.returningPiece, 0, reason: 'it springs home');
      expect(c.state.actions, isEmpty);
      for (final refused in [HapticKind.invalid, HapticKind.softInvalid, HapticKind.warning]) {
        expect(haptics.kinds, isNot(contains(refused)), reason: refused.name);
      }
      expect(haptics.kinds, everyElement(HapticKind.snap), reason: 'only the pick-up and snap ticks');
      expect(audio.ids, [SoundId.pick], reason: 'no invalid sound');
    });

    test('let go over the board where it does not fit: a gentle tap and a quiet sound', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      final c = _controller(m, _full, _monos('AAA'));
      final g = c.geometry!;

      // Over the filled top left: nothing fits within the magnet's reach.
      expect(c.startDrag(0, _aim(c, 0, 1, 1)), isTrue);
      expect(c.dragTarget, isNull);
      c.endDrag();
      expect(c.returningPiece, 0);
      expect(haptics.kinds, [HapticKind.snap, HapticKind.softInvalid]);
      expect(audio.played.last, (id: SoundId.invalid, volume: 0.35));

      // Less than half a cell below the board still counts as over it...
      fakeMs += 100;
      expect(c.startDrag(0, Offset(g.rect.center.dx, g.rect.bottom + g.cell * 0.4)), isTrue);
      expect(c.dragTarget, isNull);
      c.endDrag();
      expect(haptics.count(HapticKind.softInvalid), 2);
      expect(audio.played.where((p) => p.id == SoundId.invalid), hasLength(2));

      // ...a little further down is the tray's side: back home in silence.
      fakeMs += 100;
      expect(c.startDrag(0, Offset(g.rect.center.dx, g.rect.bottom + g.cell * 0.6)), isTrue);
      expect(c.dragTarget, isNull);
      c.endDrag();
      expect(haptics.count(HapticKind.softInvalid), 2);
      expect(audio.played.where((p) => p.id == SoundId.invalid), hasLength(2));
      expect(haptics.kinds, isNot(contains(HapticKind.invalid)), reason: 'never the hard no');
    });

    test('picking a piece up ticks, and so does every new cell it snaps onto', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      final c = _controller(m, _empty, _monos('AAA'));

      expect(c.startDrag(0, _tray(c)), isTrue);
      expect(c.dragTarget, isNull);
      expect(haptics.kinds, [HapticKind.snap], reason: 'picked up');
      for (var x = 0; x < 5; x++) {
        fakeMs += 60;
        c.updateDrag(_aim(c, 0, x, 3));
        expect(c.dragTarget, (x: x, y: 3));
      }
      expect(haptics.count(HapticKind.snap), 1 + 5);

      fakeMs += 60;
      c.updateDrag(_aim(c, 0, 4, 3) + const Offset(2, 1));
      expect(c.dragTarget, (x: 4, y: 3), reason: 'still the same cell');
      fakeMs += 60;
      c.updateDrag(_tray(c));
      expect(c.dragTarget, isNull, reason: 'off the board');
      expect(haptics.count(HapticKind.snap), 6, reason: 'no new cell, no tick');

      fakeMs += 60;
      c.updateDrag(_aim(c, 0, 2, 3));
      expect(haptics.count(HapticKind.snap), 7, reason: 'back onto a cell');
      c.endDrag();
      expect(haptics.kinds.last, HapticKind.place, reason: 'the drop lands');
    });

    test('5 snapped cells within 100 ms tick at most 3 times', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      final c = _controller(m, _empty, _monos('AAA'));

      expect(c.startDrag(0, _tray(c)), isTrue);
      expect(haptics.count(HapticKind.snap), 1, reason: 'picked up');
      fakeMs = 1000;
      for (var x = 0; x < 5; x++) {
        c.updateDrag(_aim(c, 0, x, 3));
        expect(c.dragTarget, (x: x, y: 3));
        if (x < 4) fakeMs += 25;
      }
      expect(fakeMs, 1100);
      final ticks = haptics.count(HapticKind.snap) - 1;
      expect(ticks, lessThanOrEqualTo(3));
      expect(ticks, greaterThanOrEqualTo(2), reason: 'merged, not muted');
      c.cancelDrag();
    });

    test('a tap on a cell where the piece does not fit is a warning', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      final c = _controller(m, _full, _monos('AAA'));

      c.tapPiece(0);
      c.tapCell(Grid.indexOf(1, 1));
      expect(c.state.actions, isEmpty, reason: 'nothing placed');
      expect(haptics.kinds, [HapticKind.button, HapticKind.warning]);
      expect(audio.ids, [SoundId.pick, SoundId.invalid]);
    });

    test('an emptied board feels like a win', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      final c = _controller(m, _kaOnly, _monos('REE'));
      final preview = c.engine.preview(c.state, 0, 2, 0)!;
      expect(preview.hits.map((h) => h.word), ['KAR'], reason: 'fixture: one word');
      expect(preview.score.clearBonus, greaterThan(0), reason: 'fixture: it empties the board');

      _playR(c);
      await _until(() => audio.ids.contains(SoundId.boardClear), 'the board-clear sound');
      expect(haptics.kinds, containsAllInOrder([HapticKind.place, HapticKind.word, HapticKind.success]));
      expect(haptics.count(HapticKind.success), 1);
      expect(haptics.kinds, isNot(contains(HapticKind.combo)), reason: 'one word is no combo');
    });

    test('a new record on the result feels like a win', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      final over = finishedClassicGame(m);
      expect(over.score, greaterThan(m.profile.bestScoreFor(over.language)), reason: 'fixture: a record');
      final c = GameController(app: m, state: over);
      addTearDown(c.dispose);

      await _until(() => audio.ids.contains(SoundId.newRecord), 'the record sound');
      expect(haptics.kinds, [HapticKind.success]);
    });

    test('a mission done mid-game chimes once the move has settled', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      _missionAtHand(m);
      final c = _controller(m, _kaAndOne, _monos('REE'));
      List<SoundId>? whenSettled;
      c.addListener(() {
        if (whenSettled == null && c.state.actions.isNotEmpty && c.phase == UiPhase.idle) {
          whenSettled = List.of(audio.ids);
        }
      });

      _playR(c);
      expect(c.phase, UiPhase.resolving);
      expect(m.profile.missions.single.done, isTrue, reason: 'fixture: KAR finishes the mission');
      await _until(() => audio.ids.contains(SoundId.missionDone), 'the mission chime');
      expect(whenSettled, isNotNull);
      expect(whenSettled, isNot(contains(SoundId.missionDone)), reason: 'not before the move has settled');
      expect(audio.ids.where((s) => s == SoundId.missionDone), hasLength(1));
      expect(audio.ids, isNot(contains(SoundId.levelUp)));
      expect(haptics.kinds.last, HapticKind.place, reason: 'a light tap with the chime');
    });

    test('a level-up mid-game chimes as a level-up, not as the mission that paid for it', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      _missionAtHand(m);
      m.profile.totalXp = Levels.xpToNext(1) - 10; // the mission's 40 XP passes level 2
      final c = _controller(m, _kaAndOne, _monos('REE'));

      _playR(c);
      await _until(() => audio.ids.contains(SoundId.levelUp), 'the level-up chime');
      expect(audio.ids.where((s) => s == SoundId.levelUp), hasLength(1));
      expect(audio.ids, isNot(contains(SoundId.missionDone)));
      expect(haptics.kinds.last, HapticKind.place);
    });

    test('a mid-game chime is for the player at the board: not under a sheet, not on the way out', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);

      // A sheet (pause) comes up over the move as it settles.
      _missionAtHand(m);
      var covered = false;
      final c = _controller(m, _kaAndOne, _monos('REE'))..onScreen = () => !covered;
      _playR(c);
      expect(m.profile.missions.single.done, isTrue, reason: 'fixture: KAR finishes the mission');
      covered = true;
      await _until(() => c.phase == UiPhase.idle, 'the move settles');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(audio.ids, isNot(contains(SoundId.missionDone)), reason: 'not under the sheet');
      final felt = haptics.kinds.length;
      covered = false;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(audio.ids, isNot(contains(SoundId.missionDone)), reason: 'nor once it goes');
      expect(haptics.kinds, hasLength(felt));

      // Left (Ana menü from the pause sheet) as the move settles.
      _missionAtHand(m);
      final left = _controller(m, _kaAndOne, _monos('REE'));
      _playR(left);
      await left.leaveFinishedGame();
      await _until(() => left.phase == UiPhase.idle, 'the move settles');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(audio.ids, isNot(contains(SoundId.missionDone)), reason: 'not over the next screen');
    });

    test('a move that ends the game leaves the moment to the result', () async {
      final haptics = _Haptics(), audio = _Audio();
      final m = await _model(haptics, audio);
      _missionAtHand(m);
      final c = _controller(m, _kaLast, [
        _piece(ShapeFamily.mono, 'R'),
        _piece(ShapeFamily.o4, 'E'),
        _piece(ShapeFamily.o4, 'E'),
      ]);

      _playR(c);
      expect(c.state.overReason, GameOverReason.noFit, reason: 'fixture: nothing fits after KAR');
      expect(m.profile.missions.single.done, isTrue, reason: 'fixture: KAR finishes the mission');
      // The result plays its own sounds; its record comes 500 ms in, well
      // after a chime would have. (The result replays the game from its seed,
      // whose empty board takes the same tap; its score is this game's.)
      await _until(() => audio.ids.contains(SoundId.newRecord), 'the record sound');
      expect(c.phase, UiPhase.over);
      expect(audio.ids, contains(SoundId.gameOver));
      expect(audio.ids, isNot(contains(SoundId.missionDone)));
      expect(audio.ids, isNot(contains(SoundId.levelUp)));
      expect(haptics.kinds.last, HapticKind.success, reason: 'the record is a win');
    });
  });
}
