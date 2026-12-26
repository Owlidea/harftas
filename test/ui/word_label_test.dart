// Show the word when it pops (1.2). In a word game the word is the reward,
// yet only '+N' used to float up, and in dark mode it was light ink on light
// tiles. Now up to three of a move's longest words appear in pills as they
// pop: above the word (below it at the top of the board), clear of each
// other and of the rising '+N', and gone by the time the letters are. The
// longest word earns praise from 6 letters on; a word the player has never
// built (not in the Kelime Defteri, not earlier in this game) is tagged
// 'Yeni' and chimes softly. '+N' has an outline in the board colour, and a
// screen reader hears the words with the score.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/profile.dart';
import 'package:harfblok/services/audio_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:harfblok/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 12, 24, 9);

/// The sounds the game asked for, with volume.
class _Audio implements AudioService {
  final played = <({SoundId id, double volume})>[];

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

/// The soft chime of a word never built before.
const _newChime = (id: SoundId.missionDone, volume: 0.4);

const _strings = WordFxStrings(
  praise6: 'Harika!',
  praise7: 'Muhteşem!',
  praise8: 'Efsane!',
  newWord: 'YENİ',
  newWordSpoken: 'Yeni',
);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// K A _ in the top row and in the third: an R makes KAR in either. The
/// last tile keeps the board from emptying.
const _kaTwice = ['KA......', '........', 'KA......', '........', '........', '........', '........', '.......E'];

/// K A _ in the middle of the board.
const _kaMiddle = ['........', '........', '........', '........', 'KA......', '........', '........', '.......E'];

/// K over A down the left edge: an R under them makes KAR downwards.
const _kaDown = ['........', '........', '........', 'K.......', 'A.......', '........', '........', '.......E'];

/// An E after KELİM makes KELİME (6 letters).
const _kelim = ['KELİM...', '........', '........', '........', '........', '........', '........', '.......E'];

/// An R after ANAHTA makes ANAHTAR (7 letters).
const _anahta = ['........', '........', 'ANAHTA..', '........', '........', '........', '........', '.......E'];

/// An A after KARALAM makes KARALAMA (8 letters, the longest there is).
const _karalam = ['........', '........', '........', 'KARALAM.', '........', '........', '........', '.......E'];

/// Four rows waiting for an R in the third column: KAR, KARE, KAR, KARE.
const _fourRows = ['KA......', 'KA.E....', 'KA......', 'KA.E....', '........', '........', '........', '.......E'];

const _empty = ['........', '........', '........', '........', '........', '........', '........', '........'];

Piece _piece(ShapeFamily family, String letter, {bool tall = false}) {
  final shape = ShapeCatalog.byFamily[family]!.firstWhere((s) => !tall || s.height > s.width);
  return Piece(shape, List.filled(shape.size, letter));
}

List<Piece> _monos(String letters) => [for (final l in letters.split('')) _piece(ShapeFamily.mono, l)];

/// A classic game of [m] on [rows] ('.' is empty) with [hand].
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

/// A controller on a measured 320 × 320 board, as the game screen sets it up.
GameController _controller(AppModel m, List<String> rows, List<Piece?> hand, {bool tutorial = false}) =>
    GameController(app: m, state: _game(m, rows, hand), tutorial: tutorial)
      ..geometry = const BoardGeometry(Rect.fromLTWH(20, 120, 320, 320))
      ..palette = Palettes.light
      ..wordFx = _strings;

/// Plays hand piece [i] with its first square on cell (x, y), with the
/// player's two taps.
void _play(GameController c, int i, int x, int y) {
  final n = c.state.actions.length;
  final first = c.state.hand[i]!.shape.cells.first;
  c.tapPiece(i);
  c.tapCell(Grid.indexOf(x + first.dx, y + first.dy));
  expect(c.state.actions.length, n + 1, reason: 'the piece was placed');
}

/// The board, board-local.
Rect _board(GameController c) => Offset.zero & c.geometry!.rect.size;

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

/// Cells (x0, y0) to (x1, y1), board-local.
Rect _cells(GameController c, int x0, int y0, int x1, int y1) =>
    c.geometry!.cellRect(x0, y0).expandToInclude(c.geometry!.cellRect(x1, y1));

/// All the board the move's '+N' covers as it rises.
Rect _rising(GameController c) {
  final p = c.popups.first;
  final rise = (c.reduceMotion ? 0.3 : 1.0) * c.geometry!.cell * 0.9;
  final s = p.painter.size;
  return Rect.fromLTRB(
    p.at.dx - s.width / 2,
    p.at.dy - s.height / 2 - rise,
    p.at.dx + s.width / 2,
    p.at.dy + s.height / 2,
  );
}

/// The whole label: pill and tag.
Rect _block(WordLabel w) => w.badge == null ? w.pill : w.pill.expandToInclude(w.badge!);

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

  late _Audio audio;

  Future<AppModel> model(WidgetTester tester) async {
    audio = _Audio();
    final m = (await tester.runAsync(() => buildTestApp(audio: audio, clock: () => _now)))!;
    addTearDown(m.dispose);
    // No daily mission of the test date chimes in; the tests listen for one.
    m.profile
      ..missionsDay = m.today.toString()
      ..missions = [];
    return m;
  }

  /// The move's words have popped and the board is idle again.
  Future<void> settle(WidgetTester tester, GameController c) async {
    for (var i = 0; i < 300 && c.phase != UiPhase.idle; i++) {
      await wait(tester, 10);
    }
    expect(c.phase, UiPhase.idle);
  }

  group('the label', () {
    testWidgets('a move that builds a word shows that word, as the letters light up, until they are gone', (
      tester,
    ) async {
      final m = await model(tester);
      final c = _controller(m, _kaMiddle, _monos('REE'));

      _play(c, 0, 2, 4);
      final w = c.wordLabels.single;
      expect(w.word, 'KAR');
      expect(w.wordText.text!.toPlainText(), 'KAR');
      final hiStart = Motion.settle.inMilliseconds.toDouble();
      final popStart = hiStart + Motion.wordHighlight.inMilliseconds;
      expect(w.startMs, hiStart, reason: 'it comes with the highlight');
      expect(w.endMs, popStart + 3 * Motion.popPerLetter.inMilliseconds + 400);
      expect(w.endMs, greaterThan(popStart + 2 * Motion.popPerLetter.inMilliseconds + Motion.pop.inMilliseconds));
      expect(w.pillColor, Palettes.light.highlight, reason: 'the word highlight, legible as it is');

      // Above the word, clear of the '+N' that rises from it, on the board.
      final word = _cells(c, 0, 4, 2, 4);
      expect(_block(w).bottom, lessThanOrEqualTo(word.top));
      expect(_block(w).overlaps(_rising(c)), isFalse, reason: "the '+N' rises under it");
      expect(_board(c).contains(_block(w).topLeft) && _board(c).contains(_block(w).bottomRight), isTrue);
      expect(w.anchor.dy, _block(w).bottom, reason: 'it grows out of the word');

      // It stays until its letters have popped, then it is gone.
      expect(c.animating, isTrue);
      fakeMs = w.endMs - 1;
      c.tick(Duration.zero);
      expect(c.wordLabels, [w]);
      fakeMs = w.endMs;
      c.tick(Duration.zero);
      expect(c.wordLabels, isEmpty);

      await settle(tester, c);
      c.dispose();
    });

    testWidgets('a word in the top row is labelled below it; a down word over its top letter', (tester) async {
      final m = await model(tester);
      final top = _controller(m, _kaTwice, _monos('RRE'));
      _play(top, 0, 2, 0);
      final w = top.wordLabels.single;
      expect(_block(w).top, greaterThanOrEqualTo(_cells(top, 0, 0, 2, 0).bottom), reason: 'no room above');
      expect(_block(w).overlaps(_rising(top)), isFalse);
      expect(w.anchor.dy, _block(w).top);
      await settle(tester, top);
      top.dispose();

      final down = _controller(m, _kaDown, _monos('REE'));
      _play(down, 0, 0, 5);
      final d = down.wordLabels.single;
      expect(d.word, 'KAR');
      final k = down.geometry!.cellRect(0, 3);
      expect(_block(d).bottom, lessThanOrEqualTo(k.top), reason: 'over the top letter');
      expect(_block(d).left, greaterThanOrEqualTo(0), reason: 'kept on the board at its left edge');
      expect(_block(d).left, lessThanOrEqualTo(k.center.dx));
      await settle(tester, down);
      down.dispose();
    });

    testWidgets('a 4-word combo labels its 3 longest words, apart from each other and on the board', (tester) async {
      final m = await model(tester);
      final c = _controller(m, _fourRows, [_piece(ShapeFamily.i4, 'R', tall: true), ..._monos('EE')]);
      expect(c.state.hand.first!.shape.height, 4, reason: 'fixture: a tall I');

      _play(c, 0, 2, 0);
      // Each word with the tag its label wears: the first KAR and KARE are new.
      expect(c.moveWordsA11y, startsWith('kar (Yeni), kare (Yeni), kar, kare, +'), reason: 'fixture: four words');
      expect(c.wordLabels.map((w) => w.word), ['KARE', 'KARE', 'KAR'], reason: 'the longest first');
      for (var i = 0; i < c.wordLabels.length; i++) {
        final a = _block(c.wordLabels[i]);
        expect(_board(c).contains(a.topLeft) && _board(c).contains(a.bottomRight), isTrue, reason: 'label $i');
        for (var j = i + 1; j < c.wordLabels.length; j++) {
          expect(a.overlaps(_block(c.wordLabels[j])), isFalse, reason: 'labels $i and $j');
        }
      }
      // Each sits next to its own word, never on it.
      expect(c.wordLabels[0].pill.overlaps(_cells(c, 0, 1, 3, 1)), isFalse);
      expect(c.wordLabels[1].pill.overlaps(_cells(c, 0, 3, 3, 3)), isFalse);
      expect(c.wordLabels[2].pill.overlaps(_cells(c, 0, 0, 2, 0)), isFalse);

      await settle(tester, c);
      c.dispose();
    });

    testWidgets('a later move makes the last labels fade out at once', (tester) async {
      final m = await model(tester);
      final c = _controller(m, _kaTwice, _monos('RRE'));
      _play(c, 0, 2, 0);
      final first = c.wordLabels.single;
      await settle(tester, c);
      expect(first.endMs, greaterThan(fakeMs + WordLabel.fadeMs), reason: 'fixture: still showing');

      _play(c, 1, 2, 2);
      expect(first.endMs, fakeMs + WordLabel.fadeMs);
      expect(c.wordLabels, hasLength(2));
      await settle(tester, c);
      c.dispose();
    });

    testWidgets('a move that builds no word shows none', (tester) async {
      final m = await model(tester);
      final c = _controller(m, _empty, _monos('EEE'));
      _play(c, 0, 4, 4);
      expect(c.wordLabels, isEmpty);
      expect(c.moveWordsA11y, isNull);
      await settle(tester, c);
      c.dispose();
    });
  });

  group('news and praise', () {
    testWidgets('a word is new with an empty Kelime Defteri, and no longer later in the same game', (tester) async {
      final m = await model(tester);
      expect(m.wordbookFor('tr').entries, isEmpty, reason: 'fixture: a fresh Kelime Defteri');
      final c = _controller(m, _kaTwice, _monos('RRE'));
      expect(c.isNewWord('KAR'), isTrue);

      _play(c, 0, 2, 0);
      final first = c.wordLabels.single;
      expect(first.isNew, isTrue);
      expect(first.tag, WordTag.newWord);
      expect(first.tagText!.text!.toPlainText(), 'YENİ');
      expect(first.badge!.bottom, greaterThan(first.pill.top), reason: 'the tag sits on the pill');
      expect(first.badge!.bottom, lessThan(first.pill.top + c.geometry!.cell * 0.1), reason: 'not on its letters');
      expect(audio.played, isNot(contains(_newChime)), reason: 'not before the letters pop');
      await wait(tester, Motion.settle.inMilliseconds + Motion.wordHighlight.inMilliseconds + 1.0);
      expect(audio.played.where((p) => p == _newChime), hasLength(1), reason: 'a soft chime as it pops');
      await settle(tester, c);

      expect(c.isNewWord('KAR'), isFalse);
      _play(c, 1, 2, 2);
      final again = c.wordLabels.last;
      expect(again.word, 'KAR');
      expect(again.isNew, isFalse);
      expect(again.tag, isNull);
      expect(again.badge, isNull);
      await settle(tester, c);
      expect(audio.played.where((p) => p == _newChime), hasLength(1), reason: 'no chime the second time');
      c.dispose();
    });

    testWidgets('a word already in the Kelime Defteri is not new', (tester) async {
      final m = await model(tester);
      m.wordbookFor('tr').add('KAR', 4, m.today);
      final c = _controller(m, _kaMiddle, _monos('REE'));
      _play(c, 0, 2, 4);
      expect(c.wordLabels.single.isNew, isFalse);
      expect(c.wordLabels.single.tag, isNull);
      await settle(tester, c);
      expect(audio.played, isNot(contains(_newChime)));
      c.dispose();
    });

    testWidgets('a resumed game remembers the words it built; the tutorial has no news', (tester) async {
      final m = await model(tester);
      final e = m.engine!;
      var s = e.newGame(seed: 7, mode: GameMode.classic, startedAt: m.clock(), powerups: Map.of(m.profile.powerups));
      String? built;
      while (built == null) {
        final move = greedyPlacement(e, s);
        expect(move, isNotNull, reason: 'fixture: the bot builds a word before it gets stuck');
        final r = e.apply(s, move!);
        s = r.state;
        built = r.events.whereType<WordsFound>().expand((f) => f.hits).firstOrNull?.word;
      }

      final resumed = GameController(app: m, state: s);
      expect(resumed.isNewWord(built), isFalse, reason: 'built earlier in this game');
      resumed.dispose();
      final fresh = GameController(app: m, state: m.newClassicGame());
      expect(fresh.isNewWord(built), isTrue);
      fresh.dispose();

      final tutorial = _controller(m, _kaMiddle, _monos('REE'), tutorial: true);
      expect(tutorial.isNewWord('KAR'), isFalse);
      _play(tutorial, 0, 2, 4);
      expect(tutorial.wordLabels.single.isNew, isFalse);
      expect(tutorial.wordLabels.single.tag, isNull);
      await settle(tester, tutorial);
      expect(audio.played, isNot(contains(_newChime)));
      tutorial.dispose();
    });

    testWidgets('6, 7 and 8 letters earn praise, which outranks news', (tester) async {
      final m = await model(tester);
      for (final (rows, x, y, letter, word, tag, text) in [
        (_kelim, 5, 0, 'E', 'KELİME', WordTag.praise6, 'Harika!'),
        (_anahta, 6, 2, 'R', 'ANAHTAR', WordTag.praise7, 'Muhteşem!'),
        (_karalam, 7, 3, 'A', 'KARALAMA', WordTag.praise8, 'Efsane!'),
      ]) {
        final c = _controller(m, rows, _monos('${letter}EE'));
        _play(c, 0, x, y);
        final w = c.wordLabels.first;
        expect(w.word, word, reason: 'fixture: $word');
        expect(w.tag, tag, reason: word);
        expect(w.tagText!.text!.toPlainText(), text);
        expect(w.isNew, isTrue, reason: 'new as well, but the praise is what shows');
        expect(_board(c).contains(_block(w).topLeft) && _board(c).contains(_block(w).bottomRight), isTrue);
        await settle(tester, c);
        c.dispose();
      }
    });

    testWidgets('without the strings a label still knows its tag, and shows none', (tester) async {
      final m = await model(tester);
      final c = _controller(m, _kelim, _monos('EEE'))..wordFx = null;
      _play(c, 0, 5, 0);
      final w = c.wordLabels.single;
      expect(w.tag, WordTag.praise6);
      expect(w.tagText, isNull);
      expect(w.badge, isNull);
      await settle(tester, c);
      c.dispose();
    });
  });

  group('the tag at the player\'s text size', () {
    testWidgets('it grows with the text size, never shrinks below its own, and is read out with its word', (
      tester,
    ) async {
      final m = await model(tester);
      for (final (scale, grows) in [(1.0, 1.0), (1.35, 1.35), (0.85, 1.0)]) {
        final c = _controller(m, _kaMiddle, _monos('REE'))..textScale = scale;
        expect(c.isNewWord('KAR'), isTrue, reason: 'fixture: news on each board');
        _play(c, 0, 2, 4);
        final w = c.wordLabels.single;
        final cell = c.geometry!.cell;
        expect(
          w.tagText!.text!.style!.fontSize,
          closeTo(cell * GameController.tagSize * grows, 1e-9),
          reason: '$scale',
        );
        expect(w.badge!.width, closeTo(w.tagText!.width + cell * 0.28, 1e-9));
        expect(w.badge!.bottom, lessThan(w.pill.top + cell * 0.1), reason: 'still off its letters at $scale');
        expect(_board(c).contains(_block(w).topLeft) && _board(c).contains(_block(w).bottomRight), isTrue);
        expect(c.moveWordsA11y, 'kar (Yeni), ${c.popups.first.painter.text!.toPlainText()}', reason: '$scale');
        await settle(tester, c);
        c.dispose();
      }

      // Praise is read as it shows.
      final kelime = _controller(m, _kelim, _monos('EEE'));
      _play(kelime, 0, 5, 0);
      expect(kelime.moveWordsA11y, startsWith('kelime (Harika!), +'));
      await settle(tester, kelime);
      kelime.dispose();

      // Without the strings no tag shows, and none is read.
      final bare = _controller(m, _kaMiddle, _monos('REE'))..wordFx = null;
      _play(bare, 0, 2, 4);
      expect(bare.moveWordsA11y, startsWith('kar, +'));
      await settle(tester, bare);
      bare.dispose();
    });

    testWidgets('a tag too long for the board at a large text size shrinks to fit on it', (tester) async {
      final m = await model(tester);
      const long = 'Außergewöhnlich, unglaublich, fantastisch!';
      final c = GameController(app: m, state: _game(m, _kelim, _monos('EEE')))
        ..geometry = const BoardGeometry(Rect.fromLTWH(20, 120, 240, 240))
        ..palette = Palettes.light
        ..textScale = 1.35
        ..wordFx = const WordFxStrings(praise6: long, praise7: long, praise8: long, newWord: 'NEU');
      _play(c, 0, 5, 0);
      final w = c.wordLabels.single;
      final cell = c.geometry!.cell;
      final room = _board(c).deflate(cell * 0.08);
      expect(w.tagText!.text!.toPlainText(), long);
      expect(
        w.tagText!.text!.style!.fontSize,
        lessThan(cell * GameController.tagSize * 1.35),
        reason: 'fixture: too long at full size',
      );
      expect(w.badge!.width, lessThanOrEqualTo(room.width + 1e-6));
      expect(
        room.inflate(1e-6).contains(w.badge!.topLeft) && room.inflate(1e-6).contains(w.badge!.bottomRight),
        isTrue,
      );
      await settle(tester, c);
      c.dispose();
    });
  });

  group('drawing', () {
    test('it pops in with an overshoot, holds, and fades by its end; with reduce motion it only fades', () {
      final w = WordLabel(
        word: 'KAR',
        isNew: false,
        wordText: TextPainter(
          text: const TextSpan(text: 'KAR'),
          textDirection: TextDirection.ltr,
        ),
        pill: Rect.zero,
        pillColor: Palettes.light.highlight,
        anchor: Offset.zero,
        startMs: 100,
        endMs: 1000,
      );
      expect(w.scale(100), 0);
      expect(w.scale(100 + WordLabel.popInMs / 2), greaterThan(1), reason: 'overshoot');
      expect(w.scale(100 + WordLabel.popInMs), 1);
      expect(w.scale(100 + WordLabel.tagDelayMs, tag: true), 0, reason: 'the tag follows');
      expect(w.scale(100 + WordLabel.tagDelayMs + WordLabel.popInMs, tag: true), 1);
      expect(w.opacity(150, reduceMotion: false), 1, reason: 'no fade in: it scales');
      expect(w.opacity(150, reduceMotion: true), closeTo(50 / WordLabel.popInMs, 1e-9));
      expect(w.opacity(600, reduceMotion: true), 1);
      expect(w.opacity(1000 - WordLabel.fadeMs / 2, reduceMotion: false), closeTo(0.5, 1e-9));
      expect(w.opacity(1000, reduceMotion: false), 0);
      w.dispose();
    });

    test('pills stay legible in every theme, mode and colour-blind palette', () {
      double contrast(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      for (final t in ThemeDef.all) {
        for (final dark in [false, true]) {
          for (final cb in [false, true]) {
            final p = t.resolve(dark: dark, colorBlind: cb);
            final pill = WordLabel.legible(p.highlight, p.onAccent);
            final what = '${t.id} dark=$dark colorBlind=$cb';
            expect(contrast(pill, p.onAccent), greaterThanOrEqualTo(4.5), reason: 'word: $what');
            expect(contrast(p.ink, p.background), greaterThanOrEqualTo(4.5), reason: 'tag: $what');
            if (contrast(p.highlight, p.onAccent) >= 4.5) expect(pill, p.highlight, reason: what);
          }
        }
      }
    });

    testWidgets("'+N' has an outline in the board colour", (tester) async {
      final m = await model(tester);
      final c = _controller(m, _kaMiddle, _monos('REE'))..palette = Palettes.dark;
      _play(c, 0, 2, 4);
      final plus = c.popups.first;
      final fill = plus.painter.text!.style!;
      final outline = plus.outline!.text!.style!;
      expect(plus.outline!.text!.toPlainText(), plus.painter.text!.toPlainText());
      expect(fill.color, Palettes.dark.ink);
      expect(outline.foreground!.style, PaintingStyle.stroke);
      expect(outline.foreground!.color.toARGB32(), Palettes.dark.board.toARGB32());
      expect(outline.foreground!.strokeWidth, closeTo(2 * 0.08 * fill.fontSize!, 1e-4), reason: 'a float32');
      expect(outline.fontSize, fill.fontSize);
      await settle(tester, c);
      c.dispose();
    });

    testWidgets("'×N' keeps 4.5:1 on the board in every theme, mode and colour-blind palette", (tester) async {
      final m = await model(tester);
      for (final t in ThemeDef.all) {
        for (final dark in [false, true]) {
          for (final cb in [false, true]) {
            final p = t.resolve(dark: dark, colorBlind: cb);
            final what = '${t.id} dark=$dark colorBlind=$cb';
            // With reduce motion (or without the combo art) the combo is text.
            // A tutorial board: moves that earn nothing (dozens would level
            // up, and a reward join the game).
            final c =
                _controller(m, _fourRows, [_piece(ShapeFamily.i4, 'R', tall: true), ..._monos('EE')], tutorial: true)
                  ..palette = p
                  ..reduceMotion = true;
            _play(c, 0, 2, 0);
            expect(c.comboFx, isNull);
            final times = c.popups.singleWhere((x) => x.painter.text!.toPlainText() == '×4');
            final colour = times.painter.text!.style!.color!;
            expect(_contrast(colour, p.board), greaterThanOrEqualTo(4.5), reason: what);
            expect(times.outline!.text!.style!.foreground!.color.toARGB32(), p.board.toARGB32(), reason: what);
            if (_contrast(p.highlight, p.board) >= 4.5) expect(colour, p.highlight, reason: 'unchanged: $what');
            await settle(tester, c);
            c.dispose();
          }
        }
      }
    });

    testWidgets("'+N' gives its text back once it has risen and faded, on a reset, and with the board", (tester) async {
      final m = await model(tester);
      bool gone(ScorePopup p) => p.painter.debugDisposed && p.outline!.debugDisposed;

      // Risen and faded: the next frame drops it.
      var c = _controller(m, _kaMiddle, _monos('REE'));
      _play(c, 0, 2, 4);
      final plus = c.popups.single;
      await wait(tester, plus.startMs + Motion.scoreFloat.inMilliseconds + 20 - fakeMs, step: 20);
      expect(gone(plus), isFalse, reason: 'kept until a frame has shown it gone');
      c.tick(Duration.zero);
      expect(c.popups, isEmpty);
      expect(gone(plus), isTrue);
      c.dispose();

      // A new game on the same screen (Tekrar Oyna).
      c = _controller(m, _kaMiddle, _monos('REE'));
      _play(c, 0, 2, 4);
      final reset = c.popups.single;
      c.reset(c.state);
      expect(gone(reset), isTrue);
      c.dispose();

      // The screen closes as it rises.
      c = _controller(m, _kaMiddle, _monos('REE'));
      _play(c, 0, 2, 4);
      final closed = c.popups.single;
      c.dispose();
      expect(gone(closed), isTrue);
    });

    testWidgets("the drag's '+N' bubble gives back the last one's text as the target moves", (tester) async {
      final m = await model(tester);
      final c = _controller(m, _kaTwice, _monos('REE'));
      expect(c.startDrag(0, _aim(c, 0, 2, 0)), isTrue);
      final first = c.previewLabel!;
      expect(c.dragTarget, (x: 2, y: 0), reason: 'fixture: KAR in the top row');
      c.updateDrag(_aim(c, 0, 2, 2));
      expect(c.dragTarget, (x: 2, y: 2));
      expect(first.debugDisposed, isTrue);
      final second = c.previewLabel!;
      c.updateDrag(_aim(c, 0, 5, 5));
      expect(c.previewLabel, isNull, reason: 'no word there');
      expect(second.debugDisposed, isTrue);
      c.updateDrag(_aim(c, 0, 2, 0));
      final last = c.previewLabel!;
      c.cancelDrag();
      c.dispose();
      expect(last.debugDisposed, isTrue);
    });
  });

  group('on the game screen', () {
    setUpAll(() async {
      await loadAppFonts();
      await AssetIndex.load();
    });

    for (final (locale, dark, colorBlind, reduce, large) in [
      (const Locale('tr'), false, false, false, false),
      (const Locale('de'), true, true, true, true),
    ]) {
      testWidgets('${locale.languageCode}, dark=$dark, colour-blind=$colorBlind, reduce motion=$reduce, '
          'large text=$large: the word is read out with its tag and the score, and the tag is in capitals', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        if (large) {
          tester.platformDispatcher.textScaleFactorTestValue = 2; // the app clamps this to 1.35
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        if (reduce) {
          tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
            disableAnimations: true,
          );
          addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        }
        final semantics = tester.ensureSemantics();
        final l = lookupL10n(locale);
        final m = (await tester.runAsync(() => buildTestApp(clock: () => _now)))!;
        m.profile
          ..tutorialDone = true
          ..introSeen = true;
        await tester.runAsync(
          () => m.updateSettings(
            m.settings.copyWith(themeMode: dark ? AppThemeMode.dark : AppThemeMode.light, colorBlind: colorBlind),
          ),
        );
        await tester.pumpWidget(HarfBlokApp(model: m, locale: locale));
        await wait(tester, 1500, step: 100);
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .push(GameScreen.route(_game(m, _kaMiddle, _monos('REE'))));
        await wait(tester, 1200, step: 100);
        final c = tester.widget<BoardView>(find.byType(BoardView)).controller;
        expect(c.reduceMotion, reduce);

        _play(c, 0, 2, 4);
        await wait(tester, Motion.settle.inMilliseconds + 60.0);
        final w = c.wordLabels.single;
        expect(w.tagText!.text!.toPlainText(), locale.languageCode == 'tr' ? 'YENİ' : 'NEU');
        final points = c.popups.first.painter.text!.toPlainText();
        expect(points, startsWith('+'));
        expect(c.textScale, large ? 1.35 : 1.0);
        expect(
          w.tagText!.text!.style!.fontSize,
          closeTo(c.geometry!.cell * GameController.tagSize * c.textScale, 1e-9),
        );
        final said = 'kar (${l.newWordTag}), $points';
        expect(c.moveWordsA11y, said);
        expect(find.bySemanticsLabel('$said. ${l.a11yScore(c.state.score)}'), findsOneWidget);
        expect(
          tester.getSemantics(find.bySemanticsLabel('$said. ${l.a11yScore(c.state.score)}')),
          isSemantics(isLiveRegion: true),
        );

        await wait(tester, w.endMs - fakeMs + 50, step: 16);
        expect(c.wordLabels, isEmpty);
        expect(tester.takeException(), isNull);

        // The next move builds no word: the score alone again.
        _play(c, 1, 5, 6);
        expect(c.moveWordsA11y, isNull);
        await wait(tester, 400, step: 50);
        expect(find.bySemanticsLabel(l.a11yScore(c.state.score)), findsOneWidget);
        expect(tester.takeException(), isNull);
        semantics.dispose();
        m.dispose();
      });
    }

    // The game look (1.3) draws the game dark whatever the mode setting:
    // the bubble is checked in the palette it is drawn in.
    testWidgets("colour-blind: the drag's '+N' bubble keeps 4.5:1 with its words", (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(() => buildTestApp(clock: () => _now)))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true
        ..missionsDay = m.today.toString()
        ..missions = [];
      await tester.runAsync(() => m.updateSettings(m.settings.copyWith(colorBlind: true)));
      await tester.pumpWidget(HarfBlokApp(model: m, locale: const Locale('tr')));
      await wait(tester, 1500, step: 100);
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(GameScreen.route(_game(m, _kaMiddle, _monos('REE'))));
      await wait(tester, 1200, step: 100);
      final c = tester.widget<BoardView>(find.byType(BoardView)).controller;
      final p = ThemeDef.byId('classic').resolve(dark: true, colorBlind: true);
      final pill = WordLabel.legible(p.highlight, p.onAccent);

      final gesture = await tester.startGesture(tester.getCenter(find.byType(HandSlot).first));
      await gesture.moveBy(const Offset(0, -40));
      await wait(tester, 60);
      await gesture.moveTo(_aim(c, 0, 2, 4));
      await wait(tester, 60);
      expect(c.dragTarget, (x: 2, y: 4));
      final label = c.previewLabel!;
      expect(label.text!.style!.color, p.onAccent);
      bool bubble(Symbol method, List<dynamic> args) =>
          method == #drawRRect && (args[1] as Paint).color.toARGB32() == pill.toARGB32();
      expect(find.byType(BoardView), paints..something(bubble));
      expect(_contrast(pill, p.onAccent), greaterThanOrEqualTo(4.5));
      await gesture.moveTo(tester.getCenter(find.byType(HandSlot).first));
      await gesture.up();
      await wait(tester, 600);
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets("'+N' paints straight onto the board as it rises; only its fade takes a layer", (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(() => buildTestApp(clock: () => _now)))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true
        ..missionsDay = m.today.toString()
        ..missions = [];
      await tester.pumpWidget(HarfBlokApp(model: m, locale: const Locale('tr')));
      await wait(tester, 1500, step: 100);
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(GameScreen.route(_game(m, _kaMiddle, _monos('REE'))));
      await wait(tester, 1200, step: 100);
      final c = tester.widget<BoardView>(find.byType(BoardView)).controller;
      bool layer(Symbol method, List<dynamic> _) => method == #saveLayer;
      bool noLayer(Symbol method, List<dynamic> _) => method != #saveLayer;

      _play(c, 0, 2, 4);
      final plus = c.popups.single;
      final rise = Motion.scoreFloat.inMilliseconds;
      // Its letters have popped (fading tiles take layers of their own).
      final popped = plus.startMs + 2 * Motion.popPerLetter.inMilliseconds + Motion.pop.inMilliseconds;
      expect(popped, lessThan(plus.startMs + 0.65 * rise), reason: 'fixture: KAR is gone before the fade');
      await wait(tester, plus.startMs + 0.65 * rise - fakeMs, step: 16);
      expect(c.popups, isNotEmpty);
      expect(find.byType(BoardView), paints..everything(noLayer), reason: 'rising, at full strength');
      await wait(tester, plus.startMs + 0.85 * rise - fakeMs, step: 16);
      expect(c.popups, isNotEmpty);
      expect(find.byType(BoardView), paints..something(layer), reason: 'fading: the text and its outline as one');
      await wait(tester, 400, step: 50);
      expect(c.popups, isEmpty);
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });
}
