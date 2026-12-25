// The board's geometry follows a new size (1.2 review). The game and the
// tutorial measured the board only when the screen rebuilt, and a new window
// size (split screen, a foldable unfolding, a tablet turned) lays the board
// out again without a rebuild: taps and drags then went by the old board, so
// the first tap could land on the wrong cell. Each layout measures it again.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/screens/tutorial_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 12, 24, 9);

const _empty = ['........', '........', '........', '........', '........', '........', '........', '........'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAppFonts();
    await AssetIndex.load();
  });

  var fakeMs = 0.0;
  setUp(() {
    fakeMs = 0;
    GameController.debugNow = () => fakeMs;
  });
  tearDown(() => GameController.debugNow = null);

  Future<void> wait(WidgetTester tester, double ms, {double step = 50}) async {
    final until = fakeMs + ms;
    while (fakeMs < until) {
      final dt = math.min(step, until - fakeMs);
      fakeMs += dt;
      await tester.pump(Duration(microseconds: (dt * 1000).round()));
    }
  }

  Future<AppModel> model(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = (await tester.runAsync(() => buildTestApp(clock: () => _now)))!;
    addTearDown(m.dispose);
    m.profile
      ..tutorialDone = true
      ..introSeen = true
      ..missionsDay = m.today.toString()
      ..missions = [];
    await tester.pumpWidget(HarfBlokApp(model: m, locale: const Locale('tr')));
    await wait(tester, 1500, step: 100);
    return m;
  }

  /// The board [c] plays on, as laid out now, and as [c] has it measured.
  void expectMeasured(WidgetTester tester, GameController c, String when) {
    expect(c.geometry?.rect, tester.getRect(find.byType(BoardView)), reason: when);
  }

  testWidgets('the game: a new window size moves the board, and a tap still finds its cell', (tester) async {
    final m = await model(tester);
    final e = m.engine!;
    final mono = Piece(ShapeCatalog.byFamily[ShapeFamily.mono]!.first, const ['E']);
    final s = e.revalidate(
      e
          .newGame(seed: 3, mode: GameMode.classic, startedAt: m.clock(), powerups: m.profile.powerups)
          .copyWith(grid: Grid.fromRows(_empty), hand: [mono, mono, mono]),
    );
    tester.state<NavigatorState>(find.byType(Navigator).first).push(GameScreen.route(s));
    await wait(tester, 1200);
    final c = tester.widget<BoardView>(find.byType(BoardView)).controller;
    expectMeasured(tester, c, 'as it opens');
    final before = c.geometry!.rect;

    // Split screen: the window gets narrower and shorter.
    tester.view.physicalSize = const Size(360, 700);
    await wait(tester, 200);
    expect(tester.getRect(find.byType(BoardView)), isNot(before), reason: 'fixture: the board moved');
    expectMeasured(tester, c, 'after the new size');

    // A tap on a cell of the board as it is now places the piece there.
    final g = c.geometry!;
    await tester.tap(find.byType(HandSlot).first);
    await wait(tester, 100);
    expect(c.selectedPiece, 0);
    await tester.tapAt(g.rect.topLeft + g.cellRect(5, 6).center);
    await wait(tester, 600);
    expect(c.state.actions.single, isA<PlaceAction>());
    expect(c.state.grid.isFilled(Grid.indexOf(5, 6)), isTrue, reason: 'the cell under the finger');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tutorial: a new window size moves its board, and the board follows', (tester) async {
    await model(tester);
    tester.state<NavigatorState>(find.byType(Navigator).first).push(TutorialScreen.route());
    await wait(tester, 1200);
    final c = tester.widget<BoardView>(find.byType(BoardView)).controller;
    expectMeasured(tester, c, 'as it opens');
    final before = c.geometry!.rect;

    tester.view.physicalSize = const Size(390, 740);
    await wait(tester, 200);
    expect(tester.getRect(find.byType(BoardView)), isNot(before), reason: 'fixture: the board moved');
    expectMeasured(tester, c, 'after the new size');
    expect(tester.takeException(), isNull);
  });
}
