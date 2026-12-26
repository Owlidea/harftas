// No frames while the player thinks (1.2). The game screen's ticker ran from
// the moment the screen opened until it closed, so the phone drew 60 to 120
// frames a second over a board that sat still, and every cell a dragged
// piece snapped onto rebuilt the whole screen. Now the controller stops the
// ticker as soon as nothing moves and starts it again on the next change or
// timed effect, a drag repaints only the painters, and the hand slots and the
// dragged piece paint on layers of their own. Every effect still gets all its
// frames, up to one that shows it finished: the hand coming in, the drag and
// the spring home, a word popping with its label and '+N', an emptied board
// and the new hand, the record's moment, a combo, the 'Yer kalmadı' beat and
// the tutorial's steps.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/services/haptics_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/fx_art.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/screens/tutorial_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:harfblok/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 12, 24, 9);

/// The haptics the game asked for, in order.
class _Haptics implements HapticsService {
  final kinds = <HapticKind>[];

  int count(HapticKind kind) => kinds.where((k) => k == kind).length;

  @override
  set enabled(bool v) {}
  @override
  void play(HapticKind kind) => kinds.add(kind);
}

const _empty = ['........', '........', '........', '........', '........', '........', '........', '........'];

/// K A _ alone: an R makes KAR, and the board is empty after it pops.
const _kaOnly = ['KA......', '........', '........', '........', '........', '........', '........', '........'];

/// Four rows waiting for an R in the third column: KAR, KARE, KAR, KARE.
const _fourRows = ['KA......', 'KA.E....', 'KA......', 'KA.E....', '........', '........', '........', '.......E'];

/// Full but for the top left corner.
const _oneHole = ['.EEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE'];

Piece _piece(ShapeFamily family, String letter, {bool tall = false}) {
  final shape = ShapeCatalog.byFamily[family]!.firstWhere((s) => !tall || s.height > s.width);
  return Piece(shape, List.filled(shape.size, letter));
}

List<Piece> _monos(String letters) => [for (final l in letters.split('')) _piece(ShapeFamily.mono, l)];

/// A classic game of [m] on [rows] ('.' is empty) with [hand] and no
/// power-ups.
GameState _game(AppModel m, List<String> rows, List<Piece?> hand) {
  final e = m.engine!;
  final s = e.newGame(
    seed: 3,
    mode: GameMode.classic,
    startedAt: m.clock(),
    powerups: {for (final t in PowerupType.values) t: 0},
  );
  return e.revalidate(s.copyWith(grid: Grid.fromRows(rows), hand: hand));
}

/// Plays hand piece [i] with its first square on cell (x, y), with the
/// player's two taps.
void _play(GameController c, int i, int x, int y) {
  final n = c.state.actions.length;
  final first = c.state.hand[i]!.shape.cells.first;
  c.tapPiece(i);
  c.tapCell(Grid.indexOf(x + first.dx, y + first.dy));
  expect(c.state.actions.length, n + 1, reason: 'the piece was placed');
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

/// The frames [c]'s board was painted in, by the controller's clock.
List<double> _frames(GameController c) {
  final at = <double>[];
  c.frame.addListener(() => at.add(c.nowMs));
  return at;
}

/// [at] has a frame at least every [step] ms from [from] to [to], the last
/// at [to] or later: the effect ran smoothly and was left at rest.
void _smooth(List<double> at, double from, double to, {double step = 10}) {
  final inside = [
    for (final t in at)
      if (t >= from - step && t <= to + step) t,
  ];
  expect(inside, isNotEmpty, reason: 'frames from $from to $to ms');
  expect(inside.first, lessThanOrEqualTo(from + step), reason: 'frames from $from ms on');
  expect(inside.last, greaterThanOrEqualTo(to), reason: 'a frame shows it finished at $to ms');
  for (var k = 1; k < inside.length; k++) {
    expect(inside[k] - inside[k - 1], lessThanOrEqualTo(step + 1e-6), reason: 'no frame after ${inside[k - 1]} ms');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAppFonts(); // the test font's square glyphs would overflow
    await AssetIndex.load();
    // The board's own sprite sheets (tile pops, the combo burst), as the
    // app loads them at start.
    await FxArt.load();
  });
  tearDownAll(FxArt.clear);

  // The controller's clock and the test's fake timers move together.
  var fakeMs = 0.0;

  /// The board every frame is checked on (see [wait]).
  GameController? Function()? watching;
  setUp(() {
    fakeMs = 0;
    watching = null;
    GameController.debugNow = () => fakeMs;
  });
  tearDown(() => GameController.debugNow = null);

  /// Lets [ms] pass, in [step] ms frames. After each, whatever moves on the
  /// watched board has its ticker running: an effect without frames freezes.
  Future<void> wait(WidgetTester tester, double ms, {double step = 10}) async {
    final until = fakeMs + ms;
    while (fakeMs < until) {
      final dt = math.min(step, until - fakeMs);
      fakeMs += dt;
      await tester.pump(Duration(microseconds: (dt * 1000).round()));
      final c = watching?.call();
      if (c != null && c.animating) {
        expect(c.tickerActive, isTrue, reason: 'something moves at $fakeMs ms: it needs its frames');
      }
    }
  }

  Future<void> waitUntil(WidgetTester tester, double ms, {double step = 10}) => wait(tester, ms - fakeMs, step: step);

  /// Nothing moves on [c]'s board: its ticker is off, and the screen asks
  /// for no frame at all.
  void expectIdle(WidgetTester tester, GameController c) {
    expect(c.animating, isFalse);
    expect(c.tickerActive, isFalse, reason: 'no frames while nothing moves');
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'the screen asks for no frame');
  }

  Future<AppModel> model(WidgetTester tester, {HapticsService? haptics}) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = (await tester.runAsync(() => buildTestApp(haptics: haptics, clock: () => _now)))!;
    addTearDown(m.dispose);
    m.profile
      ..tutorialDone = true
      ..introSeen = true;
    return m;
  }

  Future<void> home(WidgetTester tester, AppModel m) async {
    await tester.pumpWidget(HarfBlokApp(model: m, locale: const Locale('tr')));
    await wait(tester, 1500, step: 100);
  }

  /// [s] on the game screen, once its hand is in.
  Future<GameController> open(WidgetTester tester, AppModel m, GameState s) async {
    await home(tester, m);
    tester.state<NavigatorState>(find.byType(Navigator).first).push(GameScreen.route(s));
    await wait(tester, 1200, step: 100);
    final c = tester.widget<BoardView>(find.byType(BoardView)).controller;
    watching = () => c;
    return c;
  }

  testWidgets('once the hand is in, no frames; a drag gets them all but no rebuild per cell, until the piece is home', (
    tester,
  ) async {
    final haptics = _Haptics();
    final m = await model(tester, haptics: haptics);
    final c = await open(tester, m, _game(m, _empty, _monos('EEE')));
    expectIdle(tester, c);
    final at = _frames(c);
    await wait(tester, 600, step: 50);
    expect(at, isEmpty, reason: 'the board sat still: not one frame');
    // What repaints with the board's frames paints on a layer of its own.
    final slots = find.byType(HandSlot);
    for (final f in [find.byType(BoardView), slots.at(0), slots.at(1), slots.at(2), find.byType(DragOverlay)]) {
      expect(find.descendant(of: f, matching: find.byType(RepaintBoundary)), findsOneWidget);
    }

    // Picked up: the frames start.
    final slot = tester.getCenter(find.byType(HandSlot).first);
    final gesture = await tester.startGesture(slot);
    await gesture.moveBy(const Offset(0, -40));
    await wait(tester, 60);
    expect(c.dragPiece, 0);
    expect(c.tickerActive, isTrue);

    // Across the board: the painters follow every frame, the screen is not
    // rebuilt, and each new cell still ticks.
    var rebuilds = 0;
    c.addListener(() => rebuilds++);
    final snaps = haptics.count(HapticKind.snap);
    final from = fakeMs;
    for (var x = 1; x <= 5; x++) {
      await gesture.moveTo(_aim(c, 0, x, 3));
      await wait(tester, 60);
      expect(c.dragTarget, (x: x, y: 3));
    }
    expect(rebuilds, 0, reason: 'only the painters show the target');
    expect(haptics.count(HapticKind.snap), snaps + 5, reason: 'each new cell still ticks');
    _smooth(at, from, fakeMs);

    // Let go over the tray: it springs home, then the board is still.
    await gesture.moveTo(slot);
    await wait(tester, 20);
    expect(c.dragTarget, isNull);
    await gesture.up();
    expect(c.returningPiece, 0);
    final back = c.returnAt;
    await wait(tester, Motion.returnToHand.inMilliseconds + 100.0);
    expect(c.returningPiece, isNull);
    _smooth(at, back, back + Motion.returnToHand.inMilliseconds);
    expectIdle(tester, c);
    final rest = at.length;
    await wait(tester, 300, step: 50);
    expect(at, hasLength(rest));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a finger trembling on the line between two cells: the shadow stays put, and nothing buzzes', (
    tester,
  ) async {
    final haptics = _Haptics();
    final m = await model(tester, haptics: haptics);
    final c = await open(tester, m, _game(m, _empty, _monos('EEE')));
    final g = c.geometry!;
    final slot = tester.getCenter(find.byType(HandSlot).first);
    final gesture = await tester.startGesture(slot);
    await gesture.moveBy(const Offset(0, -40));
    await wait(tester, 60);
    await gesture.moveTo(_aim(c, 0, 2, 3));
    await wait(tester, 60);
    expect(c.dragTarget, (x: 2, y: 3));
    final snaps = haptics.count(HapticKind.snap);

    // A second either side of the middle between columns 2 and 3.
    Offset at(double x) => _aim(c, 0, 2, 3) + Offset((x - 2) * g.step, 0);
    for (var k = 0; k < 20; k++) {
      await gesture.moveTo(at(k.isEven ? 2.55 : 2.45));
      await wait(tester, 50);
      expect(c.dragTarget, (x: 2, y: 3), reason: 'move $k');
    }
    expect(haptics.count(HapticKind.snap), snaps, reason: 'no tick on the line');

    // Clearly nearer the next column: there it goes, with one tick, and it
    // holds there as the finger trembles back over the middle.
    await gesture.moveTo(at(2.7));
    await wait(tester, 50);
    expect(c.dragTarget, (x: 3, y: 3));
    expect(haptics.count(HapticKind.snap), snaps + 1);
    for (var k = 0; k < 10; k++) {
      await gesture.moveTo(at(k.isEven ? 2.45 : 2.55));
      await wait(tester, 50);
      expect(c.dragTarget, (x: 3, y: 3), reason: 'back $k');
    }
    expect(haptics.count(HapticKind.snap), snaps + 1);

    await gesture.moveTo(slot);
    await gesture.up();
    await wait(tester, Motion.returnToHand.inMilliseconds + 100.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets("the board's measured cells are there for screen readers before the first move", (tester) async {
    // The board learns its size after its first frame. Nothing used to
    // rebuild it after that until the player acted, so a screen reader found
    // no cells on a freshly opened game.
    final semantics = tester.ensureSemantics();
    final m = await model(tester);
    final c = await open(tester, m, _game(m, _empty, _monos('EEE')));
    final l = lookupL10n(const Locale('tr'));
    final g = c.geometry!;
    final cell = tester.getRect(find.bySemanticsLabel(l.a11yEmptyCell(8, 8)));
    final want = g.cellRect(7, 7).shift(g.rect.topLeft);
    // The same rect, to the float's last digits (the gilt frame's inset is fractional).
    for (final (a, b) in [
      (cell.left, want.left),
      (cell.top, want.top),
      (cell.right, want.right),
      (cell.bottom, want.bottom),
    ]) {
      expect(a, moreOrLessEquals(b, epsilon: 0.01), reason: '$cell vs $want');
    }
    expect(c.state.actions, isEmpty);
    expectIdle(tester, c);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('a word that passes the record and empties the board: every frame of its pop, crown and new hand', (
    tester,
  ) async {
    final m = await model(tester);
    m.profile.setBestScore(WordLanguage.turkish.code, 1);
    final c = await open(tester, m, _game(m, _kaOnly, [_monos('R').single, null, null]));
    expect(c.runBest, 1, reason: 'fixture: this move passes the record');
    expectIdle(tester, c);
    final at = _frames(c);

    _play(c, 0, 2, 0);
    final t0 = fakeMs;
    expect(c.tickerActive, isTrue, reason: 'the move starts the frames');
    final label = c.wordLabels.single;
    expect(c.popups, hasLength(2), reason: "fixture: '+N' and the emptied board's +100");
    final faded = c.popups.map((p) => p.startMs).reduce(math.max) + Motion.scoreFloat.inMilliseconds;
    final landed = c.handDealtAt + Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds;
    expect(math.max(label.endMs, landed), lessThan(faded), reason: 'fixture: the +100 is the last to go');

    await waitUntil(tester, faded + 20);
    expect(c.pastRecord, isTrue, reason: 'the record fell mid-move');
    expect(find.text(lookupL10n(const Locale('tr')).newRecord), findsOneWidget);
    expect(c.state.hand.whereType<Piece>(), hasLength(3), reason: 'a new hand was dealt');
    // One unbroken run of frames: the pop and its label, the new hand, and
    // the +100 until it has risen and faded; then none.
    _smooth(at, t0, faded);
    expect(c.popups, isEmpty);
    expect(c.wordLabels, isEmpty);
    expectIdle(tester, c);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a move that builds no word: frames until the score has counted to its last digit', (tester) async {
    final m = await model(tester);
    // A square on an empty board: points for its tiles, no word.
    final c = await open(tester, m, _game(m, _empty, [_piece(ShapeFamily.o4, 'E'), ..._monos('EE')]));
    expectIdle(tester, c);
    final at = _frames(c);
    final before = c.state.score;

    _play(c, 0, 2, 2);
    final t0 = fakeMs;
    expect(c.moveWordsA11y, isNull, reason: 'fixture: no word');
    expect(c.state.score, greaterThan(before), reason: 'fixture: the tiles score');
    expect(c.scoreAt, t0, reason: 'it counts from the move');
    await wait(tester, 800);
    // Every frame of the count, up to one that shows it done: the HUD does
    // not rest a point or so short of the score.
    _smooth(at, t0, t0 + Motion.counter.inMilliseconds);
    expect(c.displayedScore, c.state.score);
    expect(find.text('${c.state.score}'), findsOneWidget);
    expectIdle(tester, c);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a combo of four words: the shards, the burst, its numeral and the shake get their frames', (
    tester,
  ) async {
    final m = await model(tester);
    final c = await open(tester, m, _game(m, _fourRows, [_piece(ShapeFamily.i4, 'R', tall: true), ..._monos('EE')]));
    final at = _frames(c);

    _play(c, 0, 2, 0);
    final t0 = fakeMs;
    final combo = c.comboFx;
    expect(combo, isNotNull, reason: 'fixture: the burst art is loaded');
    expect(combo!.count, 4);
    expect(c.boardFx, isNotEmpty, reason: 'the tiles pop with their shards');
    expect(c.shakeAmp, greaterThan(0), reason: 'a combo of four shakes the board');

    await wait(tester, 2000);
    expect(c.comboFx, isNull);
    expect(c.boardFx, isEmpty);
    _smooth(at, t0, combo.startMs + ComboFx.durationMs);
    expectIdle(tester, c);
    expect(tester.takeException(), isNull);
  });

  testWidgets("the 'Yer kalmadı' beat: frames for the shake and the sweep, none while the banner holds", (
    tester,
  ) async {
    final m = await model(tester);
    final square = _piece(ShapeFamily.o4, 'E');
    final c = await open(tester, m, _game(m, _oneHole, [_monos('E').single, square, square]));
    final at = _frames(c);

    _play(c, 0, 0, 0);
    await wait(tester, Motion.settle.inMilliseconds + 10.0);
    expect(c.showOutOfMoves, isTrue);
    final start = c.outOfMovesAt;
    await waitUntil(tester, start + OutOfMovesBeat.fxMs + 100);
    _smooth(at, start, start + OutOfMovesBeat.fxMs);
    expect(c.tickerActive, isFalse, reason: 'the board is still while the banner holds');
    final still = at.length;

    await waitUntil(tester, start + OutOfMovesBeat.holdMs - 20);
    expect(c.phase, UiPhase.outOfMoves);
    expect(at, hasLength(still), reason: 'not one frame of the board more');
    await waitUntil(tester, start + OutOfMovesBeat.holdMs + 1200, step: 50);
    expect(c.phase, UiPhase.over);
    expect(c.outOfMovesDim, isTrue, reason: 'the board stays dim under the result');
    expect(c.tickerActive, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets("the tutorial: every step's board gets its frames, and none while the player reads", (tester) async {
    final m = await model(tester);
    await home(tester, m);
    tester.state<NavigatorState>(find.byType(Navigator).first).push(TutorialScreen.route());
    GameController? board() =>
        find.byType(BoardView).evaluate().isEmpty ? null : tester.widget<BoardView>(find.byType(BoardView)).controller;
    watching = board;
    await wait(tester, 1200, step: 100);
    final first = board()!;
    expectIdle(tester, first);
    final at = _frames(first);

    // Step 1: R after K A makes KAR.
    first
      ..tapPiece(1)
      ..tapCell(Grid.indexOf(4, 3));
    final t0 = fakeMs;
    expect(first.state.actions, hasLength(1), reason: 'the R was placed');
    // Its '+N', and the +100 for the board it empties.
    final rise = first.popups.map((p) => p.startMs).reduce(math.max) + Motion.scoreFloat.inMilliseconds;
    await waitUntil(tester, rise + 100);
    _smooth(at, t0, rise);
    expect(board(), same(first), reason: 'step 2 comes a moment after the word');
    expectIdle(tester, first);

    // Step 2 sets up its board: its hand comes in with frames of its own.
    for (var i = 0; i < 100 && identical(board(), first); i++) {
      await wait(tester, 10);
    }
    final second = board()!;
    expect(second, isNot(same(first)));
    final from = fakeMs;
    final at2 = _frames(second);
    await wait(tester, 800);
    _smooth(at2, from, second.handDealtAt + Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds);
    expectIdle(tester, second);
    expect(tester.takeException(), isNull);
  });
}
