// Passing the record mid-game is a moment of its own (1.2). The HUD used to
// show only 'En iyi max(best, score)', and the crown played on the result
// alone. Now a classic run knows the record it plays against (that of its
// word language, karar 30). Near it a thin bar fills toward it; as the score
// counts past it the line turns into a highlighted 'Yeni rekor!' chip, with a
// small crown over the HUD and a chime, once a run. A game resumed past the
// record, the first game ever, the daily and the tutorial have no such moment.
// A move that ends the game leaves the celebration to the result, which now
// also says which record fell and by how much.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/profile.dart';
import 'package:harfblok/services/audio_service.dart';
import 'package:harfblok/services/haptics_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/confetti.dart';
import 'package:harfblok/ui/components/sprite_anim.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/board_view.dart';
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

/// The sounds the game asked for, with volume.
class _Audio implements AudioService {
  final played = <({SoundId id, double volume})>[];

  /// The record's sounds so far.
  List<({SoundId id, double volume})> get records => [
    for (final p in played)
      if (p.id == SoundId.newRecord) p,
  ];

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

/// The record each test plays against.
const _record = 100;

/// K A _ in the top row and in the third: an R makes KAR in either. The
/// last tile keeps the board from emptying.
const _kaTwice = ['KA......', '........', 'KA......', '........', '........', '........', '........', '.......E'];

/// An R after ANAHTA makes ANAHTAR (7 letters, worth many points).
const _anahta = ['........', '........', 'ANAHTA..', '........', '........', '........', '........', '.......E'];

/// Full but for the top left corner.
const _oneHole = ['.EEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE', 'EEEEEEEE'];

Piece _piece(ShapeFamily family, String letter) {
  final shape = ShapeCatalog.byFamily[family]!.first;
  return Piece(shape, List.filled(shape.size, letter));
}

List<Piece> _monos(String letters) => [for (final l in letters.split('')) _piece(ShapeFamily.mono, l)];

/// A game of [m] on [rows] ('.' is empty) with [hand], at [score].
GameState _game(AppModel m, List<String> rows, List<Piece?> hand, {int score = 0, GameMode mode = GameMode.classic}) {
  final e = m.engine!;
  final s = e.newGame(seed: 3, mode: mode, startedAt: m.clock(), powerups: {for (final t in PowerupType.values) t: 0});
  return e.revalidate(s.copyWith(grid: Grid.fromRows(rows), hand: hand, score: score));
}

/// The points KAR in the top row earns in [s] (hand slot 0 is the R).
int _karPoints(AppModel m, GameState s) => m.engine!.apply(s, const PlaceAction(0, 2, 0)).state.score - s.score;

/// The [_kaTwice] game, at a score that KAR in the top row lifts from at most
/// the record to above it: the record falls halfway through its points.
GameState _crossing(AppModel m, {GameMode mode = GameMode.classic}) {
  final s = _game(m, _kaTwice, _monos('RRE'), mode: mode);
  final points = _karPoints(m, s);
  expect(points, greaterThan(2), reason: 'fixture: KAR is worth a few points');
  return s.copyWith(score: _record - points ~/ 2);
}

/// A controller on a measured 320 × 320 board, as the game screen sets it up.
GameController _controller(AppModel m, GameState s, {bool tutorial = false}) =>
    GameController(app: m, state: s, tutorial: tutorial, dailyDay: s.mode == GameMode.daily ? m.today : null)
      ..geometry = const BoardGeometry(Rect.fromLTWH(20, 120, 320, 320))
      ..palette = Palettes.light;

/// Plays hand piece [i] with its first square on cell (x, y), with the
/// player's two taps.
void _play(GameController c, int i, int x, int y) {
  final n = c.state.actions.length;
  final first = c.state.hand[i]!.shape.cells.first;
  c.tapPiece(i);
  c.tapCell(Grid.indexOf(x + first.dx, y + first.dy));
  expect(c.state.actions.length, n + 1, reason: 'the piece was placed');
}

/// The crowns [c] asked the screen to play.
List<OverlayFx> _crowns(GameController c) => [
  for (final e in c.effects)
    if (e.asset == AssetPaths.fxNewRecord) e,
];

/// When the words of a move made at 0 pop and the score starts counting.
final double _popStart = (Motion.settle.inMilliseconds + Motion.wordHighlight.inMilliseconds).toDouble();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The controller's clock and the test's fake timers move together.
  var fakeMs = 0.0;
  setUp(() {
    fakeMs = 0;
    GameController.debugNow = () => fakeMs;
  });
  tearDown(() => GameController.debugNow = null);

  /// Lets [ms] pass, in [step] ms steps.
  Future<void> wait(WidgetTester tester, double ms, {double step = 10}) async {
    final until = fakeMs + ms;
    while (fakeMs < until) {
      final dt = math.min(step, until - fakeMs);
      fakeMs += dt;
      await tester.pump(Duration(microseconds: (dt * 1000).round()));
    }
  }

  Future<void> waitUntil(WidgetTester tester, double ms, {double step = 10}) => wait(tester, ms - fakeMs, step: step);

  /// Waits, at most [ms], for [done].
  Future<void> waitFor(WidgetTester tester, bool Function() done, {double ms = 3000, double step = 10}) async {
    final until = fakeMs + ms;
    while (!done() && fakeMs < until) {
      await wait(tester, step, step: step);
    }
    expect(done(), isTrue, reason: 'it happened within $ms ms');
  }

  group('the moment', () {
    late _Audio audio;
    late _Haptics haptics;

    Future<AppModel> model(WidgetTester tester, {int record = _record}) async {
      audio = _Audio();
      haptics = _Haptics();
      final m = (await tester.runAsync(() => buildTestApp(audio: audio, haptics: haptics, clock: () => _now)))!;
      addTearDown(m.dispose);
      // No daily mission of the test date pays out on the way.
      m.profile
        ..missionsDay = m.today.toString()
        ..missions = []
        ..setBestScore(WordLanguage.turkish.code, record);
      return m;
    }

    testWidgets('a move past the record: once, as the score counts past it, with a crown and a chime', (tester) async {
      final m = await model(tester);
      final s = _crossing(m);
      final c = _controller(m, s);
      expect(c.runBest, _record);
      expect(c.pastRecord, isFalse);
      expect(c.recordBrokenAt, lessThan(GameController.never));

      _play(c, 0, 2, 0);
      expect(c.state.score, greaterThan(_record), reason: 'fixture: KAR passes the record');
      expect(_crowns(c), isEmpty, reason: 'not before the words pop');
      await waitUntil(tester, _popStart + GameController.recordDelayMs - 10);
      expect(c.pastRecord, isFalse);
      expect(audio.records, isEmpty);

      await waitFor(tester, () => c.pastRecord, ms: 200, step: 5);
      expect(c.recordBrokenAt, inInclusiveRange(_popStart + GameController.recordDelayMs, _popStart + 400));
      expect(c.displayedScore.round(), greaterThan(_record), reason: 'the digits have passed the record');
      final crown = _crowns(c).single;
      expect(crown.align, const Alignment(0, -0.95));
      expect(crown.size, 150);
      expect(audio.records, [(id: SoundId.newRecord, volume: 0.6)]);
      expect(haptics.kinds.last, HapticKind.success);

      // A later move past it is just a move.
      await waitFor(tester, () => c.phase == UiPhase.idle);
      final brokenAt = c.recordBrokenAt;
      final score = c.state.score;
      _play(c, 1, 2, 2);
      expect(c.moveWordsA11y, startsWith('kar,'), reason: 'fixture: KAR again');
      expect(c.state.score, greaterThan(score));
      await wait(tester, 1500, step: 20);
      expect(c.phase, UiPhase.idle);
      expect(_crowns(c), hasLength(1));
      expect(audio.records, hasLength(1));
      expect(c.recordBrokenAt, brokenAt);
      expect(c.pastRecord, isTrue);
      c.dispose();
    });

    testWidgets('a record passed only at the end of the count: the moment waits for the digits', (tester) async {
      final m = await model(tester);
      final base = _game(m, _anahta, _monos('REE'), score: 50);
      final points = m.engine!.apply(base, const PlaceAction(0, 6, 2)).state.score - base.score;
      expect(points, greaterThan(10), reason: 'fixture: ANAHTAR is worth many points');
      // The record is the last point short of the new score.
      m.profile.setBestScore(WordLanguage.turkish.code, 50 + points - 1);
      final c = _controller(m, base);

      _play(c, 0, 6, 2);
      // The score the HUD shows, every 5 ms.
      final shown = <double, int>{};
      while (!c.pastRecord && fakeMs < 3000) {
        await wait(tester, 5, step: 5);
        shown[fakeMs] = c.displayedScore.round();
      }
      expect(c.pastRecord, isTrue);
      expect(c.recordBrokenAt, greaterThan(_popStart + GameController.recordDelayMs));
      expect(c.displayedScore.round(), greaterThan(c.runBest));
      expect(shown[c.recordBrokenAt - 10], lessThanOrEqualTo(c.runBest), reason: 'not much earlier than the digits');
      await wait(tester, 1500, step: 20);
      expect(audio.records, hasLength(1));
      c.dispose();
    });

    testWidgets('the first game ever, the daily and the tutorial have no record moment', (tester) async {
      // No record yet: every point would be one.
      var m = await model(tester, record: 0);
      var c = _controller(m, _game(m, _kaTwice, _monos('RRE'), score: 10));
      expect(c.runBest, 0);
      _play(c, 0, 2, 0);
      await wait(tester, 1500, step: 20);
      expect(c.pastRecord, isFalse);
      expect(c.recordBrokenAt, lessThan(GameController.never));
      expect(_crowns(c), isEmpty);
      expect(audio.records, isEmpty);
      c.dispose();

      // The daily: same board and score, a record to pass in classic.
      m = await model(tester);
      c = _controller(m, _crossing(m, mode: GameMode.daily));
      expect(c.runBest, 0);
      _play(c, 0, 2, 0);
      expect(c.state.score, greaterThan(_record));
      await wait(tester, 1500, step: 20);
      expect(c.pastRecord, isFalse);
      expect(_crowns(c), isEmpty);
      expect(audio.records, isEmpty);
      c.dispose();

      // The tutorial.
      m = await model(tester);
      c = _controller(m, _crossing(m), tutorial: true);
      expect(c.runBest, 0);
      _play(c, 0, 2, 0);
      expect(c.state.score, greaterThan(_record));
      await wait(tester, 1500, step: 20);
      expect(c.pastRecord, isFalse);
      expect(_crowns(c), isEmpty);
      expect(audio.records, isEmpty);
      c.dispose();
    });

    testWidgets('a game resumed past the record has had its moment: the chip from the start, nothing more', (
      tester,
    ) async {
      final m = await model(tester);
      final c = _controller(m, _game(m, _kaTwice, _monos('RRE'), score: _record + 50));
      expect(c.runBest, _record);
      expect(c.pastRecord, isTrue, reason: 'the chip is up at once');
      expect(c.recordBrokenAt, lessThan(GameController.never), reason: 'no moment');

      _play(c, 0, 2, 0);
      await wait(tester, 1500, step: 20);
      expect(_crowns(c), isEmpty);
      expect(audio.records, isEmpty);
      expect(c.recordBrokenAt, lessThan(GameController.never));
      c.dispose();
    });

    testWidgets('reduce motion: the chime, the touch and the chip, no crown', (tester) async {
      final m = await model(tester);
      final c = _controller(m, _crossing(m))..reduceMotion = true;

      _play(c, 0, 2, 0);
      await waitFor(tester, () => c.pastRecord);
      expect(_crowns(c), isEmpty);
      expect(audio.records, [(id: SoundId.newRecord, volume: 0.6)]);
      expect(haptics.kinds.last, HapticKind.success);
      await wait(tester, 1500, step: 20);
      c.dispose();
    });

    testWidgets('under a sheet only the HUD changes; on the way out nothing changes', (tester) async {
      final m = await model(tester);
      var covered = true;
      final c = _controller(m, _crossing(m))..onScreen = () => !covered;

      _play(c, 0, 2, 0);
      await waitFor(tester, () => c.pastRecord);
      expect(_crowns(c), isEmpty, reason: 'no crown under the sheet');
      expect(audio.records, isEmpty);
      covered = false;
      await wait(tester, 1500, step: 20);
      expect(_crowns(c), isEmpty, reason: 'not later either');
      c.dispose();

      // Left (Ana menü, back) before the moment.
      final left = _controller(m, _crossing(m));
      _play(left, 0, 2, 0);
      await left.leaveFinishedGame();
      await wait(tester, 1500, step: 20);
      expect(left.pastRecord, isFalse, reason: 'the screen slides away as the player last saw it');
      expect(_crowns(left), isEmpty);
      expect(audio.records, isEmpty);
      left.dispose();
    });

    testWidgets('a move past the record that ends the game leaves the celebration to the result', (tester) async {
      final m = await model(tester);
      final mono = _piece(ShapeFamily.mono, 'E');
      final square = _piece(ShapeFamily.o4, 'E');
      final c = _controller(m, _game(m, _oneHole, [mono, square, square], score: _record));

      _play(c, 0, 0, 0);
      expect(c.state.score, greaterThan(_record), reason: 'fixture: a tile placed is a point');
      expect(c.state.isOver, isTrue, reason: 'fixture: nothing fits the full board');
      await waitFor(tester, () => c.pastRecord, ms: 500);
      expect(c.recordBrokenAt, GameController.recordDelayMs, reason: 'no words: as the score starts counting + 300');
      expect(_crowns(c), isEmpty);
      expect(audio.records, isEmpty);

      await waitFor(tester, () => c.phase == UiPhase.over);
      expect(c.endResult!.newRecord, isTrue);
      await wait(tester, 600, step: 20);
      expect(audio.records, [(id: SoundId.newRecord, volume: 1.0)], reason: "the result's own crown chime");
      c.dispose();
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
        ..introSeen = true
        ..missionsDay = m.today.toString()
        ..missions = [];
      await tester.pumpWidget(HarfBlokApp(model: m, locale: locale));
      await wait(tester, 1500, step: 100);
      tester.state<NavigatorState>(find.byType(Navigator).first).push(GameScreen.route(s));
      await wait(tester, 1200, step: 100);
      return tester.widget<BoardView>(find.byType(BoardView)).controller;
    }

    /// The opacity of the nearest fading ancestor of [f].
    double opacityOf(WidgetTester tester, Finder f) =>
        tester.widget<AnimatedOpacity>(find.ancestor(of: f, matching: find.byType(AnimatedOpacity)).first).opacity;

    final crown = find.byWidgetPredicate((w) => w is SpriteAnim && w.asset == AssetPaths.fxNewRecord);

    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    /// The record's mark at the bar's end: there, and 3:1 on the HUD's
    /// ground, where the bar's pale track is not.
    void expectBarEnd(WidgetTester tester, Finder bar) {
      final end = find.byKey(const ValueKey('recordBarEnd'));
      expect(end, findsOneWidget);
      final p = tester.element(bar).palette;
      final colour =
          (tester.widget<DecoratedBox>(find.descendant(of: end, matching: find.byType(DecoratedBox))).decoration
                  as BoxDecoration)
              .color!;
      expect(contrast(colour, p.background), greaterThanOrEqualTo(3), reason: 'the mark on the ground');
      expect(contrast(p.surfaceAlt, p.background), lessThan(3), reason: 'fixture: the track alone does not show');
      final b = tester.getRect(bar), e = tester.getRect(end);
      expect(e.center.dx, closeTo(b.right, 0.01), reason: 'at the record');
      expect(e.center.dy, closeTo(b.center.dy, 0.01));
      expect(e.height, greaterThan(b.height));
    }

    /// The 'Yeni rekor!' chip shows. It is laid out under the record line
    /// from the start, so the line keeps its height, but unseen and unread
    /// until the record falls.
    bool chipShown(WidgetTester tester, String text) =>
        find.text(text).evaluate().isNotEmpty &&
        find
            .ancestor(of: find.text(text), matching: find.byWidgetPredicate((w) => w is Visibility && !w.visible))
            .evaluate()
            .isEmpty;

    testWidgets('tr: the bar fills toward the record, then the line turns into the chip; nothing moves', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      const locale = Locale('tr');
      final l = lookupL10n(locale);
      final m = (await tester.runAsync(() => buildTestApp(clock: () => _now)))!;
      m.profile.setBestScore(WordLanguage.turkish.code, _record);
      final s = _crossing(m);
      expect(s.score, greaterThanOrEqualTo(0.7 * _record), reason: 'fixture: close to the record');
      final c = await open(tester, m, locale, s);

      final line = find.text('${l.best} $_record');
      expect(line, findsOneWidget);
      final bar = find.byType(ProgressBar);
      expect(bar, findsOneWidget);
      expect(opacityOf(tester, bar), 1, reason: 'shown from 70% of the record');
      expect(tester.widget<ProgressBar>(bar).value, closeTo(s.score / _record, 0.001));
      expect(tester.getSize(bar), const Size(64, 3));
      expectBarEnd(tester, bar);
      expect(chipShown(tester, l.newRecord), isFalse);
      expect(find.bySemanticsLabel(l.newRecord), findsNothing, reason: 'not read out before');
      final board = tester.getRect(find.byType(BoardView));

      final t0 = fakeMs;
      _play(c, 0, 2, 0);
      await waitUntil(tester, t0 + _popStart + 200);
      expect(find.text('${l.best} $_record'), findsOneWidget, reason: 'the record to pass, not the new score');
      expect(tester.widget<ProgressBar>(bar).value, greaterThan(s.score / _record), reason: 'it fills');
      await waitFor(tester, () => c.pastRecord);
      expect(tester.widget<ProgressBar>(bar).value, 1);
      await wait(tester, 400, step: 20);

      final chip = find.ancestor(of: find.text(l.newRecord), matching: find.byType(InfoChip));
      expect(chip, findsOneWidget);
      expect(chipShown(tester, l.newRecord), isTrue);
      expect(tester.widget<InfoChip>(chip).highlight, isTrue);
      expect(tester.widget<InfoChip>(chip).icon, AppIconName.crown);
      expect(opacityOf(tester, line), 0, reason: 'the line gave way to the chip');
      expect(tester.getSemantics(find.text(l.newRecord)), isSemantics(label: l.newRecord, isLiveRegion: true));
      expect(SpriteAnim.available(AssetPaths.fxNewRecord), isTrue);
      expect(crown, findsOneWidget, reason: 'the crown over the HUD');
      expect(tester.getRect(find.byType(BoardView)), board, reason: 'the HUD keeps its height');
      final pause = tester.getRect(find.bySemanticsLabel(l.pause));
      expect(tester.getRect(chip).overlaps(pause), isFalse);
      expect(tester.takeException(), isNull);

      semantics.dispose();
      m.dispose();
    });

    testWidgets('de, dark, colour-blind, small screen, large text, reduce motion: a still bar, the chip at once', (
      tester,
    ) async {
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
      m.profile.setBestScore(WordLanguage.turkish.code, _record);
      await tester.runAsync(
        () => m.updateSettings(m.settings.copyWith(themeMode: AppThemeMode.dark, colorBlind: true)),
      );
      final c = await open(tester, m, locale, _crossing(m));
      expect(c.reduceMotion, isTrue);
      // The bar shows with reduce motion too, without a fade in.
      final bar = find.byType(ProgressBar);
      final s = c.state;
      expect(opacityOf(tester, bar), 1, reason: 'shown with reduce motion too');
      expect(
        tester.widget<AnimatedOpacity>(find.ancestor(of: bar, matching: find.byType(AnimatedOpacity)).first).duration,
        Duration.zero,
      );
      expect(tester.widget<ProgressBar>(bar).value, closeTo(s.score / _record, 0.001));
      expectBarEnd(tester, bar);
      final board = tester.getRect(find.byType(BoardView));

      _play(c, 0, 2, 0);
      await waitFor(tester, () => c.pastRecord);
      await tester.pump();
      final chip = find.ancestor(of: find.text(l.newRecord), matching: find.byType(InfoChip));
      expect(chip, findsOneWidget, reason: 'at once');
      expect(
        find.ancestor(of: chip, matching: find.byWidgetPredicate((w) => w is TweenAnimationBuilder<double>)),
        findsNothing,
        reason: 'no pop',
      );
      expect(opacityOf(tester, find.text('${l.best} $_record')), 0);
      expect(crown, findsNothing);
      final screen = Offset.zero & tester.view.physicalSize;
      expect(
        screen.contains(tester.getRect(chip).topLeft) && screen.contains(tester.getRect(chip).bottomRight),
        isTrue,
      );
      expect(tester.getRect(find.byType(BoardView)), board);
      expect(tester.takeException(), isNull);
      await wait(tester, 1500, step: 50);
      m.dispose();
    });

    testWidgets('en: a record that ends the game shows the record it beat; Tekrar Oyna plays against the new one', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const locale = Locale('en');
      final l = lookupL10n(locale);
      final audio = _Audio();
      final m = (await tester.runAsync(() => buildTestApp(audio: audio, clock: () => _now)))!;
      m.profile.setBestScore(WordLanguage.turkish.code, _record);
      final mono = _piece(ShapeFamily.mono, 'E');
      final square = _piece(ShapeFamily.o4, 'E');
      final c = await open(tester, m, locale, _game(m, _oneHole, [mono, square, square], score: _record));

      _play(c, 0, 0, 0);
      await waitFor(tester, () => c.phase == UiPhase.over);
      await wait(tester, 1000, step: 50);
      final score = c.state.score;
      expect(find.text(l.newRecord.toUpperCase()), findsOneWidget, reason: "the result's title");
      expect(find.text(l.previousBest(_record, score - _record)), findsOneWidget);
      expect(find.text('Previous $_record · +${score - _record}'), findsOneWidget);
      expect(find.byType(Celebration), findsOneWidget, reason: 'the result still celebrates');
      expect(audio.records, hasLength(1), reason: "only the result's chime");
      expect(tester.takeException(), isNull);

      await tester.tap(find.text(l.playAgain));
      await wait(tester, 1500, step: 50);
      expect(c.phase, UiPhase.idle);
      expect(c.runBest, score, reason: 'the record just set');
      expect(c.pastRecord, isFalse);
      expect(find.text('${l.best} $score'), findsOneWidget);
      expect(chipShown(tester, l.newRecord), isFalse);
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });
}
