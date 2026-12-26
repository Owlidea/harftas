import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import '../../app/app_model.dart';
import '../../config/asset_paths.dart';
import '../../core/core.dart';
import '../../progress/calendar.dart';
import '../../progress/missions.dart';
import '../../progress/progression.dart';
import '../../progress/summaries.dart';
import '../../services/ads_service.dart';
import '../../services/analytics.dart';
import '../../services/haptics_service.dart';
import '../theme/tokens.dart';
import 'fx_art.dart';
import 'tile_renderer.dart';

/// UI state machine (spec 14): Idle -> Dragging -> Resolving -> Idle | Over.
/// Input is locked while resolving. A move that leaves nothing that fits goes
/// Resolving -> OutOfMoves (the 'Yer kalmadı' beat) -> Stuck | Over.
enum UiPhase { idle, dragging, resolving, pickJokerCell, pickJokerLetter, pickHammerCell, stuck, outOfMoves, over }

/// The 'Yer kalmadı' beat (1.2): before the stuck panel or the result covers
/// the board, the hand that no longer fits stays in view, shakes, the filled
/// tiles dim and a banner says why. Times are in milliseconds.
abstract final class OutOfMovesBeat {
  /// How long it holds once the hand on the tray has landed.
  static const double holdMs = 1100;

  /// With reduce motion only the banner shows, for this long.
  static const double holdReducedMs = 600;

  /// Each piece left shakes sideways: [shakeCycles] of a sine over
  /// [shakeMs], [shakeAmp] of a cell wide and fading out, one piece
  /// [shakeStaggerMs] after the other.
  static const double shakeMs = 360;
  static const double shakeStaggerMs = 80;
  static const double shakeCycles = 3;
  static const double shakeAmp = 0.08;

  /// Filled tiles dim to [dimAlpha] of the background in a diagonal sweep
  /// from the top left: tile (x, y) starts (x + y) * [dimStepMs] in and
  /// takes [dimFadeMs].
  static const double dimStepMs = 25;
  static const double dimFadeMs = 120;
  static const double dimAlpha = 0.35;

  /// The shake and the sweep are over by now (the sweep's last tile ends at
  /// 14 * 25 + 120 = 470): the board is still from here on.
  static const double fxMs = 2 * shakeStaggerMs + shakeMs;

  /// The banner scales in (fades in with reduce motion).
  static const Duration bannerIn = Duration(milliseconds: 160);

  /// Sideways offset, in cells, of the [rank]-th piece left on the tray
  /// [ms] after the beat started.
  static double shake(double ms, int rank) {
    final t = (ms - rank * shakeStaggerMs) / shakeMs;
    if (t <= 0 || t >= 1) return 0;
    return math.sin(t * shakeCycles * 2 * math.pi) * shakeAmp * (1 - t);
  }

  /// How far tile (x, y) has dimmed, 0 to 1, [ms] after the beat started.
  static double dim(double ms, int x, int y) => ((ms - (x + y) * dimStepMs) / dimFadeMs).clamp(0, 1).toDouble();
}

sealed class GameToast {
  const GameToast();
}

class MissionToast extends GameToast {
  const MissionToast(this.mission);
  final Mission mission;
}

class LevelToast extends GameToast {
  const LevelToast(this.reward);
  final LevelUpReward reward;
}

class WeeklyToast extends GameToast {
  const WeeklyToast(this.goal);
  final WeeklyGoal goal;
}

class TextToast extends GameToast {
  const TextToast(this.kind);
  final TextToastKind kind;
}

enum TextToastKind {
  dailyNoPowerups,
  noPowerupLeft,

  /// A reward was tapped but no ad could open in time (l10n rewardNotReady).
  rewardNotReady,
}

/// Floating label (word score, combo, board clear).
class ScorePopup {
  ScorePopup(this.painter, this.at, this.startMs, {this.big = false, this.outline});
  final TextPainter painter;
  final Offset at; // board-local
  final double startMs;
  final bool big;

  /// The same text stroked in the board colour, painted under [painter] so
  /// it reads on tiles of any colour (1.2).
  final TextPainter? outline;

  /// Once it has risen and faded, or the board is reset.
  void dispose() {
    painter.dispose();
    outline?.dispose();
  }
}

/// The small tag above a [WordLabel].
enum WordTag { praise6, praise7, praise8, newWord }

/// What a [WordTag] says, in the UI language. The game screen sets it as it
/// does the palette.
class WordFxStrings {
  const WordFxStrings({
    required this.praise6,
    required this.praise7,
    required this.praise8,
    required this.newWord,
    this.newWordSpoken,
  });

  final String praise6;
  final String praise7;
  final String praise8;

  /// Already upper-cased by the UI language's rules ('YENİ').
  final String newWord;

  /// [newWord] as a screen reader should say it ('Yeni'): all capitals may
  /// be spelled out. [newWord] when unset.
  final String? newWordSpoken;

  String of(WordTag tag) => switch (tag) {
    WordTag.praise6 => praise6,
    WordTag.praise7 => praise7,
    WordTag.praise8 => praise8,
    WordTag.newWord => newWord,
  };

  String spoken(WordTag tag) => tag == WordTag.newWord ? newWordSpoken ?? newWord : of(tag);
}

/// A word a move built, shown in a pill as it pops (1.2), with an optional
/// [tag] above it. Everything is worked out once per move: the board only
/// scales the pills in, holds them and fades them out by [endMs]. Rects are
/// board-local.
class WordLabel {
  WordLabel({
    required this.word,
    required this.isNew,
    required this.wordText,
    required this.pill,
    required this.pillColor,
    required this.anchor,
    required this.startMs,
    required this.endMs,
    this.tag,
    this.tagText,
    this.badge,
    this.badgeColor,
  });

  /// In board letters.
  final String word;

  /// Never built before: neither in the Kelime Defteri nor earlier in this
  /// game.
  final bool isNew;
  final WordTag? tag;

  final TextPainter wordText;
  final Rect pill;
  final Color pillColor;

  /// The tag's text and pill, when the screen gave its strings.
  final TextPainter? tagText;
  final Rect? badge;
  final Color? badgeColor;

  /// Where the pills grow from: the point nearest the word.
  final Offset anchor;
  final double startMs;

  /// A later move shortens it, so the label makes way.
  double endMs;

  static const double popInMs = 120;
  static const double tagDelayMs = 50;
  static const double fadeMs = 160;

  /// Up to this many of a move's longest words get a label.
  static const int maxPerMove = 3;

  /// The pill's scale [now], popping in with an overshoot ([tag]: the tag
  /// follows a moment later).
  double scale(double now, {bool tag = false}) =>
      Curves.easeOutBack.transform(((now - startMs - (tag ? tagDelayMs : 0)) / popInMs).clamp(0, 1).toDouble());

  /// Opacity of the whole label [now]: it fades out by [endMs], and with
  /// [reduceMotion] also fades in instead of scaling.
  double opacity(double now, {required bool reduceMotion}) {
    final out = ((endMs - now) / fadeMs).clamp(0, 1).toDouble();
    return reduceMotion ? math.min(out, ((now - startMs) / popInMs).clamp(0, 1).toDouble()) : out;
  }

  void dispose() {
    wordText.dispose();
    tagText?.dispose();
  }

  /// [pill], or a shade of it that keeps 4.5:1 against [text] (the orange
  /// colour-blind highlight is too light for white text).
  static Color legible(Color pill, Color text) {
    final target = text.computeLuminance() > 0.5 ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    var c = pill;
    for (var i = 0; i < 10 && _contrast(c, text) < 4.5; i++) {
      c = Color.lerp(c, target, 0.08)!;
    }
    return c;
  }

  static double _contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }
}

/// A sprite-sheet effect playing on the board canvas (tile pop, dust puff,
/// hammer, joker). [center] is board-local.
class BoardFx {
  BoardFx(this.sheet, this.center, this.size, this.startMs);
  final FxSheet sheet;
  final Offset center;
  final double size;
  final double startMs;
}

/// The "×N" combo flourish: burst sheet plus a 3D numeral popped by code.
class ComboFx {
  ComboFx(this.count, this.center, this.startMs);
  final int count;
  final Offset center; // board-local
  final double startMs;

  static const double durationMs = 900;

  /// The burst's size for [count] words: bigger with every extra word. The
  /// numeral is [numeralScale] of it (before its pop and wobble).
  static double sizeFor(int count, double cell) => cell * (3.0 + 0.55 * math.min(count - 2, 3));
  static const double numeralScale = 0.72;
}

/// A one-shot sprite sheet played by the game screen above everything.
class OverlayFx {
  const OverlayFx(this.asset, {this.align = const Alignment(0, -0.18), this.size = 340});
  final String asset;
  final Alignment align;
  final double size;
}

/// Board geometry in global coordinates, measured by the screen.
class BoardGeometry {
  const BoardGeometry(this.rect);
  final Rect rect;

  double get padding => rect.width * 0.022;
  double get gap => rect.width * 0.012;
  double get cell => (rect.width - 2 * padding - 7 * gap) / 8;
  double get step => cell + gap;

  /// Local rect of cell (x, y).
  Rect cellRect(int x, int y) => Rect.fromLTWH(padding + x * step, padding + y * step, cell, cell);
  Rect cellRectIndex(int i) => cellRect(Grid.xOf(i), Grid.yOf(i));

  Size pieceSize(Shape s, [double scale = 1]) =>
      Size((s.width * cell + (s.width - 1) * gap) * scale, (s.height * cell + (s.height - 1) * gap) * scale);

  /// Cell under a global point, or null.
  int? cellAt(Offset global) {
    final l = global - rect.topLeft;
    final x = ((l.dx - padding) / step).floor();
    final y = ((l.dy - padding) / step).floor();
    if (x < 0 || y < 0 || x > 7 || y > 7) return null;
    return Grid.indexOf(x, y);
  }
}

class GameController extends ChangeNotifier {
  GameController({required this.app, required GameState state, this.dailyDay, this.tutorial = false, this.onResolved})
    : _state = state,
      displayGrid = state.grid.copy(),
      scoreFrom = state.score,
      scoreTo = state.score {
    placedAt.fillRange(0, 64, _never);
    highlightAt.fillRange(0, 64, _never);
    clearAt.fillRange(0, 64, _never);
    phase = _phaseFor(state);
    _meetRecord(state);
    // Power-ups added from outside play (a purchase, a gift, a late approval)
    // reach the classic game shown here at once, not after its next move.
    // Every non-tutorial controller listens; [adoptGrants] takes classic
    // games only.
    if (!tutorial) app.inventoryVersion.addListener(_onInventory);
    if (state.isOver) _onGameOver(initial: true);
  }

  static const double _never = -1e12;

  /// Sentinel threshold: timestamps above this are real.
  static const double never = -1e11;

  /// Test hook: replaces the wall clock (milliseconds).
  @visibleForTesting
  static double Function()? debugNow;

  final AppModel app;
  final DayKey? dailyDay;
  final bool tutorial;
  final void Function(GameAction action, List<GameEvent> events)? onResolved;

  /// The engine of the game's own word language (karar 29).
  GameEngine get engine => app.engineFor(_state.language)!;

  GameState _state;
  GameState get state => _state;
  Grid displayGrid;
  UiPhase phase = UiPhase.idle;
  bool reduceMotion = false;

  /// The player's text size (MediaQuery's scale, which the app keeps within
  /// 0.85 to 1.35), set by the game screen. The word tags follow it.
  double textScale = 1;

  /// Bumped every animation frame; painters listen to this, not to the
  /// controller, so widgets do not rebuild per frame.
  final ValueNotifier<int> frame = ValueNotifier(0);

  final Stopwatch _clock = Stopwatch()..start();
  double get nowMs => debugNow?.call() ?? _clock.elapsedMicroseconds / 1000;
  double _animUntil = 0;
  Duration _lastTick = Duration.zero;

  final Float64List placedAt = Float64List(64);
  final Float64List highlightAt = Float64List(64);
  final Float64List clearAt = Float64List(64);
  double handDealtAt = _never;

  /// When the 'Yer kalmadı' beat's shake, dimming and banner started (once a
  /// hand dealt by the last move had landed); [never] before that and after
  /// any later action. It outlives the beat, so the board stays dimmed under
  /// the stuck panel or the result it leads to.
  double outOfMovesAt = _never;

  /// The beat's banner is up.
  bool get showOutOfMoves => phase == UiPhase.outOfMoves && outOfMovesAt > never;

  /// The filled tiles are dimmed: from the beat on, until the next action.
  bool get outOfMovesDim =>
      outOfMovesAt > never && (phase == UiPhase.outOfMoves || phase == UiPhase.stuck || phase == UiPhase.over);

  int scoreFrom;
  int scoreTo;
  double scoreAt = _never;

  /// The record this run plays against (1.2): the classic best of the game's
  /// word language as the run began. 0 in the daily and the tutorial, and
  /// before a first classic game: there is none to pass.
  int runBest = 0;

  /// When the record fell in this run: the HUD's record line became the
  /// 'Yeni rekor!' chip, with a crown and a chime. [never] before, and in a
  /// game resumed already past it.
  double recordBrokenAt = _never;

  /// The HUD shows the record as broken ('Yeni rekor!').
  bool get pastRecord => _pastRecord;
  bool _pastRecord = false;

  /// The record's moment comes this long after the score starts counting,
  /// or as the shown score passes the record if that is later.
  static const double recordDelayMs = 300;

  final List<ScorePopup> popups = [];

  /// The words popping now, longest first (see [WordLabel]).
  final List<WordLabel> wordLabels = [];

  /// What the score's live region says for the last move besides the score:
  /// its words, each with the tag its label wears, and their points
  /// ('kar (Yeni), kare, +24'). Null when it built none.
  String? moveWordsA11y;

  /// The last word a move popped in this game (its longest, as on the
  /// board) and that move's word points, shown beside the power-ups until
  /// the next word pops (1.3). Null before the first word.
  String? lastWord;
  int lastWordPoints = 0;

  /// Words built earlier in this game, for 'Yeni'. Null until first needed:
  /// a resumed game replays its history for them.
  Set<String>? _seenWords;
  double shakeAt = _never;
  double shakeAmp = 0;
  final ParticlePool particles = ParticlePool();

  /// Measured by the screen after layout. A new one shows at once, even
  /// while nothing moves: the board repaints, and its cells for screen
  /// readers follow.
  BoardGeometry? get geometry => _geometry;
  set geometry(BoardGeometry? g) {
    if (g?.rect == _geometry?.rect) return;
    _geometry = g;
    notifyListeners();
  }

  BoardGeometry? _geometry;
  final Map<int, Offset> slotCenters = {};

  // Drag
  int? dragPiece;
  Offset dragPointer = Offset.zero;
  ({int x, int y})? dragTarget;
  PlacementPreview? dragPreview;

  /// Snap ticks closer together than this merge into one, so a fast drag
  /// across the board does not buzz.
  static const double snapGapMs = 45;

  /// How near, in cells, the dragged piece's shadow must come to a cell to
  /// snap onto it.
  static const double magnet = 0.9;

  /// How much closer, in cells, another cell must be for the shadow to
  /// leave its target for it.
  static const double snapMargin = 0.15;
  double _snapAt = _never;

  // Return-to-hand spring
  int? returningPiece;
  Offset returnFrom = Offset.zero;
  double returnAt = _never;

  /// "+N" bubble for the current drag preview (built once per change).
  TextPainter? previewLabel;

  int? selectedPiece;
  int? jokerCell;

  GameEndResult? endResult;
  bool endRecorded = false;
  final List<GameToast> toasts = [];

  /// One-shot celebration sprite sheets to play over the screen; drained by
  /// the game screen.
  final List<OverlayFx> effects = [];

  /// Sprite effects painted by the board itself.
  final List<BoardFx> boardFx = [];
  ComboFx? comboFx;
  final List<Timer> _timers = [];
  Palette? _palette;

  set palette(Palette p) => _palette = p;

  /// The tags' texts; without them labels carry no tag.
  WordFxStrings? wordFx;

  // ------------------------------------------------------------- frames

  /// The screen's frame ticker, which calls [tick] (1.2). It runs only while
  /// there is something to paint: [tick] stops it once nothing moves, and
  /// any change ([notifyListeners]) or timed effect starts it again, so a
  /// board the player is thinking over costs no frames at all.
  set ticker(Ticker t) {
    _ticker = t;
    _wake();
  }

  Ticker? _ticker;

  /// The ticker runs: the screen is producing frames.
  @visibleForTesting
  bool get tickerActive => _ticker?.isActive ?? false;

  /// Starts the ticker if it has stopped, so the next frame shows what just
  /// changed.
  void _wake() {
    final t = _ticker;
    if (t == null || t.isActive || _disposed) return;
    t.start();
  }

  @override
  void notifyListeners() {
    _wake();
    super.notifyListeners();
  }

  bool get animating =>
      nowMs < _animUntil ||
      particles.active ||
      dragPiece != null ||
      returningPiece != null ||
      popups.isNotEmpty ||
      wordLabels.isNotEmpty ||
      boardFx.isNotEmpty ||
      comboFx != null;

  void tick(Duration elapsed) {
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0, 0.05).toDouble();
    _lastTick = elapsed;
    particles.update(dt);
    final now = nowMs;
    // Gone once risen and faded: the board paints nothing of them after.
    popups.removeWhere((p) {
      if (now - p.startMs <= Motion.scoreFloat.inMilliseconds) return false;
      p.dispose();
      return true;
    });
    wordLabels.removeWhere((w) {
      if (now < w.endMs) return false;
      w.dispose();
      return true;
    });
    boardFx.removeWhere((f) => now - f.startMs > f.sheet.grid.durationMs);
    final cf = comboFx;
    if (cf != null && now - cf.startMs > ComboFx.durationMs) comboFx = null;
    if (returningPiece != null && now - returnAt > Motion.returnToHand.inMilliseconds) {
      returningPiece = null;
    }
    frame.value++;
    // This frame shows everything at rest: none until the next change.
    if (!animating) _ticker?.stop();
  }

  double get displayedScore {
    final t = ((nowMs - scoreAt) / Motion.counter.inMilliseconds).clamp(0, 1).toDouble();
    return scoreFrom + (scoreTo - scoreFrom) * Curves.easeOut.transform(t);
  }

  // ------------------------------------------------------------- drag

  bool get inputLocked => phase == UiPhase.resolving || phase == UiPhase.outOfMoves || phase == UiPhase.over;

  bool startDrag(int piece, Offset pointer) {
    if (inputLocked || phase == UiPhase.stuck || state.hand[piece] == null) return false;
    if (phase == UiPhase.pickHammerCell || phase == UiPhase.pickJokerCell) phase = UiPhase.idle;
    if (nowMs < handDealtAt) return false;
    dragPiece = piece;
    selectedPiece = null;
    dragPointer = pointer;
    phase = UiPhase.dragging;
    _feedback(SoundId.pick, null);
    _snap();
    _updateTarget();
    notifyListeners();
    return true;
  }

  void updateDrag(Offset pointer) {
    if (dragPiece == null) return;
    dragPointer = pointer;
    // Only the painters show the target, its preview and '+N', and they
    // paint every frame of a drag: no rebuild of the screen per cell.
    _updateTarget();
  }

  /// Global top-left of the dragged piece (lifted above the finger).
  Offset dragTopLeft(Shape s) {
    final g = geometry!;
    final size = g.pieceSize(s, Motion.dragScale);
    final lift = Motion.dragLift + size.height / 2;
    final leftHand = app.settings.leftHanded ? 12.0 : 0.0;
    return dragPointer - Offset(size.width / 2 - leftHand, lift + size.height / 2);
  }

  void _updateTarget() {
    final g = geometry;
    final i = dragPiece;
    if (g == null || i == null) return;
    final shape = state.hand[i]!.shape;
    // Compare using the unscaled size so the ghost sits under the piece.
    final tl =
        dragTopLeft(shape) +
        Offset(
              g.pieceSize(shape, Motion.dragScale).width - g.pieceSize(shape).width,
              g.pieceSize(shape, Motion.dragScale).height - g.pieceSize(shape).height,
            ) /
            2;
    final fx = (tl.dx - g.rect.left - g.padding) / g.step;
    final fy = (tl.dy - g.rect.top - g.padding) / g.step;
    ({int x, int y})? best;
    var bestD = magnet;
    for (var y = fy.floor() - 1; y <= fy.ceil() + 1; y++) {
      for (var x = fx.floor() - 1; x <= fx.ceil() + 1; x++) {
        if (!shape.fits(state.grid, x, y)) continue;
        final d = math.sqrt((x - fx) * (x - fx) + (y - fy) * (y - fy));
        if (d < bestD) {
          bestD = d;
          best = (x: x, y: y);
        }
      }
    }
    // A finger resting between two cells keeps the shadow where it is: the
    // target moves only for a cell clearly closer, so it neither flickers
    // nor buzzes on the line.
    final held = dragTarget;
    if (best != null && held != null && best != held && shape.fits(state.grid, held.x, held.y)) {
      final d = math.sqrt((held.x - fx) * (held.x - fx) + (held.y - fy) * (held.y - fy));
      if (d < magnet && d - bestD < snapMargin) best = held;
    }
    if (best != dragTarget) {
      if (best != null) _snap();
      dragTarget = best;
      dragPreview = best == null ? null : engine.preview(state, i, best.x, best.y);
      final pv = dragPreview;
      final pal = _palette;
      previewLabel?.dispose();
      previewLabel = pv == null || pv.hits.isEmpty || pal == null
          ? null
          : _label('+${pv.score.wordPoints}', pal.onAccent, g.cell * 0.34);
    }
  }

  void endDrag() {
    final i = dragPiece;
    if (i == null) return;
    final target = dragTarget;
    dragPiece = null;
    dragTarget = null;
    dragPreview = null;
    if (target == null) {
      returningPiece = i;
      returnFrom = dragPointer;
      returnAt = nowMs;
      phase = _phaseFor(state);
      // Let go over the board where it does not fit: a gentle no. Put back
      // on the tray (or anywhere else) it just springs home: not a mistake.
      if (_overBoard(dragPointer)) _feedback(SoundId.invalid, HapticKind.softInvalid, volume: 0.35);
      notifyListeners();
      return;
    }
    _apply(PlaceAction(i, target.x, target.y));
  }

  /// Whether the finger at [global] is over the board, give or take half a
  /// cell.
  bool _overBoard(Offset global) {
    final g = geometry;
    return g != null && g.rect.inflate(g.cell / 2).contains(global);
  }

  /// A tick as the dragged piece is picked up or snaps onto a new cell, at
  /// most one per [snapGapMs].
  void _snap() {
    final now = nowMs;
    if (now - _snapAt < snapGapMs) return;
    _snapAt = now;
    app.services.haptics.play(HapticKind.snap);
  }

  void cancelDrag() {
    if (dragPiece == null) return;
    dragPiece = null;
    dragTarget = null;
    dragPreview = null;
    phase = _phaseFor(state);
    notifyListeners();
  }

  /// Tap-to-place (accessibility alternative to dragging).
  void tapPiece(int i) {
    if (inputLocked || state.hand[i] == null) return;
    selectedPiece = selectedPiece == i ? null : i;
    if (phase == UiPhase.pickHammerCell || phase == UiPhase.pickJokerCell) phase = UiPhase.idle;
    _feedback(SoundId.pick, HapticKind.button);
    notifyListeners();
  }

  void tapCell(int index) {
    if (inputLocked) return;
    switch (phase) {
      case UiPhase.pickHammerCell:
        if (state.grid.isFilled(index)) _apply(HammerAction(Grid.xOf(index), Grid.yOf(index)));
        return;
      case UiPhase.pickJokerCell:
        if (!state.grid.isFilled(index)) {
          jokerCell = index;
          phase = UiPhase.pickJokerLetter;
          notifyListeners();
        }
        return;
      default:
        break;
    }
    final sel = selectedPiece;
    if (sel == null || state.hand[sel] == null) return;
    final first = state.hand[sel]!.shape.cells.first;
    final x = Grid.xOf(index) - first.dx;
    final y = Grid.yOf(index) - first.dy;
    if (engine.canPlace(state, sel, x, y)) {
      selectedPiece = null;
      _apply(PlaceAction(sel, x, y));
    } else {
      _feedback(SoundId.invalid, HapticKind.warning);
    }
  }

  // ---------------------------------------------------------- powerups

  /// Set by the game screen: in a classic game the player tapped [type],
  /// which none are left of (its slot, or its row on the stuck panel). The
  /// screen opens the refill sheet and returns true, or returns false when
  /// the sheet would have nothing to offer. Unset (the tutorial), or false,
  /// the tap only says none are left. The daily puzzle never asks: it has no
  /// power-ups (karar 15).
  bool Function(PowerupType type)? onNeedPowerup;

  void tapPowerup(PowerupType t) {
    if (inputLocked) return;
    if (state.mode == GameMode.daily) {
      toasts.add(const TextToast(TextToastKind.dailyNoPowerups));
      notifyListeners();
      return;
    }
    if (state.powerup(t) <= 0) {
      // Never while a piece is dragged; only the player's tap opens it.
      if (!tutorial && phase != UiPhase.dragging && (onNeedPowerup?.call(t) ?? false)) {
        // Asking for another power-up drops a target being picked.
        if (phase == UiPhase.pickHammerCell || phase == UiPhase.pickJokerCell) phase = _phaseFor(state);
        notifyListeners();
        return;
      }
      toasts.add(const TextToast(TextToastKind.noPowerupLeft));
      notifyListeners();
      return;
    }
    selectedPiece = null;
    switch (t) {
      case PowerupType.refresh:
        _apply(const RefreshAction());
      case PowerupType.joker:
        phase = phase == UiPhase.pickJokerCell ? _phaseFor(state) : UiPhase.pickJokerCell;
        notifyListeners();
      case PowerupType.hammer:
        phase = phase == UiPhase.pickHammerCell ? _phaseFor(state) : UiPhase.pickHammerCell;
        notifyListeners();
    }
  }

  void chooseJokerLetter(String? letter) {
    final cell = jokerCell;
    jokerCell = null;
    if (letter == null || cell == null) {
      phase = _phaseFor(state);
      notifyListeners();
      return;
    }
    _apply(JokerAction(Grid.xOf(cell), Grid.yOf(cell), letter));
  }

  void endGame() {
    if (phase == UiPhase.stuck) _apply(const EndAction());
  }

  /// Bonus XP the rewarded "2x XP" already paid for this game.
  int xpBonus = 0;

  /// True while a rewarded call ("2x XP" or Devam Et) runs: its ad is
  /// loading or showing. Both reward controls are disabled meanwhile, and
  /// further taps are ignored.
  bool get rewardBusy => _rewardBusy;
  bool _rewardBusy = false;
  bool _disposed = false;

  /// The screen is being left ([leaveFinishedGame]) until the next [reset].
  bool _leaving = false;

  /// The move resolving now (or the last one) left nothing that fits: the
  /// 'Yer kalmadı' beat comes next, and the move cheers for nothing.
  bool _runsOut = false;

  /// Set by the screen: false as soon as it is being left (Ana menü, back)
  /// or covered. A reward still loading then opens no ad and shows no toast.
  bool Function()? onScreen;

  /// Offered once per game, and only when there is something worth doubling.
  bool get canDoubleXp => !tutorial && phase == UiPhase.over && xpBonus == 0 && (endResult?.xpGained ?? 0) >= 10;

  /// Rewarded "2x XP": pays this game's XP a second time, right away. Null
  /// when it is not offered or another reward is running (nothing happens);
  /// the XP comes only with [RewardOutcome.rewarded].
  Future<RewardOutcome?> doubleXp() async {
    if (!canDoubleXp || _rewardBusy) return null;
    final game = _state;
    final xp = endResult!.xpGained;
    bool here() => identical(_state, game) && canDoubleXp;
    final outcome = await _reward(RewardPlacement.doubleXp, here);
    if (outcome != RewardOutcome.rewarded || !here()) return outcome;
    xpBonus = xp;
    app.services.analytics.log(AnalyticsEvent.xpDoubled, {'xp': xp});
    final ups = app.grantBonusXp(xp);
    if (_disposed) return outcome;
    for (final l in ups) {
      toasts.add(LevelToast(l));
      if (!reduceMotion) effects.add(const OverlayFx(AssetPaths.fxLevelUp));
    }
    if (ups.isNotEmpty) _feedback(SoundId.levelUp, null);
    // A classic result is only a preview until the player leaves: redo it so
    // the "next goal" line counts the bonus.
    if (!endRecorded) endResult = app.previewGameEnd(state);
    notifyListeners();
    return outcome;
  }

  bool get canContinue =>
      !tutorial &&
      state.mode == GameMode.classic &&
      state.isOver &&
      state.overReason == GameOverReason.noFit &&
      !state.continueUsed &&
      !endRecorded;

  /// Rewarded Devam Et: clears the two fullest rows and plays on. Null when
  /// it is not offered or another reward is running; the game goes on only
  /// with [RewardOutcome.rewarded].
  Future<RewardOutcome?> continueGame() async {
    if (!canContinue || _rewardBusy) return null;
    final game = _state;
    bool here() => identical(_state, game) && canContinue;
    final outcome = await _reward(RewardPlacement.continueGame, here);
    if (outcome != RewardOutcome.rewarded || _disposed || !here()) return outcome;
    app.services.analytics.log(AnalyticsEvent.continueUsed);
    endResult = null;
    _apply(const ContinueAction());
    return outcome;
  }

  /// Runs one rewarded call. [here] is whether this game over still offers
  /// the reward. An ad that finishes loading once the player has moved on
  /// (Tekrar Oyna, Ana menü, back, [onScreen] false) is dropped unshown, and
  /// only a player still here is told that no ad was ready. Closing an ad
  /// early is silent.
  Future<RewardOutcome> _reward(RewardPlacement placement, bool Function() here) async {
    bool wanted() => !_disposed && (onScreen?.call() ?? true) && here();
    _rewardBusy = true;
    notifyListeners();
    final RewardOutcome outcome;
    try {
      outcome = await app.watchRewarded(placement, stillWanted: wanted);
    } finally {
      _rewardBusy = false;
    }
    if (!_disposed) {
      if (outcome == RewardOutcome.unavailable && wanted()) toasts.add(const TextToast(TextToastKind.rewardNotReady));
      notifyListeners();
    }
    return outcome;
  }

  /// Records an unrecorded result (a classic one, or a daily left during
  /// the 'Yer kalmadı' beat); safe to call again (Ana menü records, then
  /// pops, and the pop calls it once more). Nothing opens on the way out: no
  /// forced ads (karar 34). The screen calls it on every exit, so a 'Yer
  /// kalmadı' beat still playing ends without bringing up a panel on the
  /// screen sliding away, and nothing cheers on the next one; [reset] plays
  /// on.
  Future<void> leaveFinishedGame() async {
    _leaving = true;
    if (tutorial || !state.isOver || endRecorded) return;
    await _recordEnd();
  }

  /// Records the finished game, once. A daily puzzle already done today
  /// pays nothing again: it has no result.
  Future<void> _recordEnd() async {
    endRecorded = true;
    endResult = state.mode == GameMode.daily && app.dailyDoneToday ? null : await app.recordGameEnd(state);
  }

  /// Animates the current hand in (screen opened / game resumed).
  void playEntrance() {
    handDealtAt = nowMs;
    _animUntil = nowMs + Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds + 50;
    // A resumed game replays its history for the words it built: once the
    // screen and the hand are in, not in the move that first needs them.
    if (!tutorial && _seenWords == null && _state.actions.isNotEmpty && !_state.isOver) {
      _at(_animUntil + Motion.screen.inMilliseconds, () => _seenIn(_state));
    }
  }

  void reset(GameState s) {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _state = s;
    displayGrid = s.grid.copy();
    placedAt.fillRange(0, 64, _never);
    highlightAt.fillRange(0, 64, _never);
    clearAt.fillRange(0, 64, _never);
    scoreFrom = scoreTo = s.score;
    _clearPopups();
    _clearWordLabels();
    moveWordsA11y = null;
    lastWord = null;
    lastWordPoints = 0;
    _seenWords = s.actions.isEmpty ? <String>{} : null;
    particles.clear();
    boardFx.clear();
    comboFx = null;
    xpBonus = 0;
    endResult = null;
    endRecorded = false;
    selectedPiece = null;
    outOfMovesAt = _never;
    _leaving = false;
    _runsOut = false;
    handDealtAt = nowMs;
    _animUntil = nowMs + Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds;
    phase = _phaseFor(s);
    _meetRecord(s);
    notifyListeners();
  }

  /// A run of [s] begins: the record it plays against ([runBest]), already
  /// passed in a resumed game.
  void _meetRecord(GameState s) {
    runBest = !tutorial && s.mode == GameMode.classic ? app.profile.bestScoreFor(s.language) : 0;
    recordBrokenAt = _never;
    _pastRecord = runBest > 0 && s.score > runBest;
  }

  // ------------------------------------------------------------ resolve

  void _apply(GameAction action) {
    final before = _state;
    final StepResult r;
    try {
      r = engine.apply(before, action);
    } on InvalidActionException catch (e, st) {
      app.services.crash.record(e, st, reason: 'invalid action from UI');
      phase = _phaseFor(before);
      notifyListeners();
      return;
    }
    _state = r.state;
    final events = r.events;
    final t0 = nowMs;
    final g = geometry;
    outOfMovesAt = _never;
    _runsOut = _ranOutOfMoves(action, events);

    // Board as it looks right after placement, before explosions.
    final pre = before.grid.copy();
    var placedCells = 0;
    final placedIdx = <int>[];
    int? jokerIdx;
    for (final e in events) {
      if (e is PiecePlaced) {
        final piece = before.hand[e.pieceIndex]!;
        // Event cells are ascending grid indices = the shape's reading order.
        for (var k = 0; k < piece.size; k++) {
          final idx = e.cells[k];
          pre.set(idx, Cell(piece.letters[k]));
          placedAt[idx] = t0;
          placedCells++;
          placedIdx.add(idx);
        }
      } else if (e is JokerPlaced) {
        pre.set(e.cell, Cell(e.letter, isJoker: true));
        placedAt[e.cell] = t0;
        jokerIdx = e.cell;
      }
    }
    displayGrid = pre;

    final hits = [for (final e in events.whereType<WordsFound>()) ...e.hits];
    final score = events.whereType<ScoreAwarded>().lastOrNull;
    var end = t0 + (placedCells > 0 || events.any((e) => e is JokerPlaced) ? Motion.settle.inMilliseconds : 0);
    final hiStart = t0 + Motion.settle.inMilliseconds;
    final popStart = hiStart + Motion.wordHighlight.inMilliseconds;

    // The last move's words make way, and these are news or not.
    for (final w in wordLabels) {
      w.endMs = math.min(w.endMs, t0 + WordLabel.fadeMs);
    }
    final fresh = _freshWords(before, hits);
    final tags = _tags(hits, fresh);
    final strings = wordFx;
    String said(WordHit h) {
      final tag = tags[h];
      return tag == null || strings == null ? _spoken(h.word) : '${_spoken(h.word)} (${strings.spoken(tag)})';
    }

    moveWordsA11y = hits.isEmpty
        ? null
        : '${[for (final h in hits) said(h)].join(', ')}, +${score?.score.wordPoints ?? 0}';
    if (hits.isNotEmpty) {
      lastWord = hits.reduce((a, b) => b.word.length > a.word.length ? b : a).word;
      lastWordPoints = score?.score.wordPoints ?? 0;
    }

    // Rendered sprite effects (optional art, see FxArt); none with reduced motion.
    void fx(String name, int cell, double cells, double startMs) {
      final sheet = FxArt.sheet(name);
      if (g == null || sheet == null || reduceMotion) return;
      boardFx.add(BoardFx(sheet, g.cellRectIndex(cell).center, g.cell * cells, startMs));
    }

    if (jokerIdx != null) fx(FxArt.joker, jokerIdx, 3.0, t0);
    // The mallet lands ~230 ms into its sheet; the tile breaks on impact.
    var hammerDelay = 0.0;
    if (action is HammerAction && g != null && !reduceMotion && FxArt.sheet(FxArt.hammer) != null) {
      hammerDelay = 233;
      fx(FxArt.hammer, Grid.indexOf(action.x, action.y), 3.2, t0);
    }

    if (hits.isNotEmpty) {
      final popped = <int>{};
      for (final h in hits) {
        for (var k = 0; k < h.cells.length; k++) {
          final c = h.cells[k];
          highlightAt[c] = hiStart;
          final at = popStart + k * Motion.popPerLetter.inMilliseconds;
          clearAt[c] = clearAt[c] > t0 ? math.min(clearAt[c], at) : at;
          end = math.max(end, at + Motion.pop.inMilliseconds);
          if (popped.add(c)) fx(FxArt.tilePop, c, 2.6, at);
        }
      }
    }
    for (final e in events.whereType<CellsCleared>()) {
      if (hits.isNotEmpty) continue;
      // Hammer / continue: pop row by row, left to right.
      for (var k = 0; k < e.cells.length; k++) {
        final at = t0 + hammerDelay + (e.cells.length > 1 ? (k % 8) * Motion.popPerLetter.inMilliseconds : 0);
        clearAt[e.cells[k]] = at;
        end = math.max(end, at + Motion.pop.inMilliseconds);
        fx(FxArt.tilePop, e.cells[k], 2.6, at);
      }
    }

    if (score != null && score.score.total > 0) {
      scoreFrom = displayedScore.round();
      scoreTo = _state.score;
      scoreAt = hits.isNotEmpty ? popStart : t0;
    } else {
      scoreFrom = scoreTo = _state.score;
    }
    // Passing the record gets a moment of its own (1.2): once a run, as the
    // score never falls, and not at all in a game resumed past it.
    if (runBest > 0 && before.score <= runBest && runBest < _state.score) {
      _at(scoreAt + math.max(recordDelayMs, _countPast(runBest)), _recordBroken);
    }

    final dealt = events.whereType<HandDealt>().isNotEmpty;
    if (dealt) handDealtAt = end;
    _animUntil = end + (dealt ? Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds : 0) + 50;
    // The landing ring outlasts the settle bounce.
    if (placedIdx.isNotEmpty) _animUntil = math.max(_animUntil, t0 + Motion.landRing.inMilliseconds + 20);
    // The HUD's count gets its frames to the last digit: a move without
    // words counts from t0, past the rest of its effects.
    if (scoreTo != scoreFrom) _animUntil = math.max(_animUntil, scoreAt + Motion.counter.inMilliseconds);

    // Feedback, popups, particles, shake.
    final pal = _palette;
    if (placedCells > 0) _feedback(SoundId.drop, HapticKind.place);
    if (action is RefreshAction) {
      _feedback(SoundId.puRefresh, HapticKind.word);
      if (!reduceMotion) effects.add(const OverlayFx(AssetPaths.fxRefresh, align: Alignment(0, 0.70), size: 190));
    }
    if (action is JokerAction) _feedback(SoundId.puJoker, HapticKind.place);
    if (action is HammerAction) _at(t0 + hammerDelay, () => _feedback(SoundId.puHammer, HapticKind.word));
    if (hits.isNotEmpty && g != null) {
      final maxLen = hits.map((h) => h.length).reduce(math.max);
      final combo = hits.length;
      _at(
        hiStart,
        () => _feedback(
          maxLen >= 7 ? SoundId.wordL : (maxLen >= 5 ? SoundId.wordM : SoundId.wordS),
          combo >= 2 ? HapticKind.combo : HapticKind.word,
        ),
      );
      if (combo >= 2) {
        _at(
          popStart,
          () => _feedback(combo >= 4 ? SoundId.combo3 : (combo == 3 ? SoundId.combo2 : SoundId.combo1), null),
        );
      }
      final streak = score?.streakAfter ?? 0;
      if (streak >= 2) {
        // Each streak step climbs the pentatonic scale (C D E G A C …).
        const steps = [0, 2, 4, 7, 9, 12, 14, 16];
        final semis = steps[math.min(streak - 2, steps.length - 1)];
        _at(popStart + 120, () => app.services.audio.play(SoundId.streakUp, pitch: math.pow(2, semis / 12).toDouble()));
      }
      // A word never built before chimes softly as it pops.
      if (_longest(hits).any(fresh.contains)) _at(popStart, () => _feedback(SoundId.missionDone, null, volume: 0.4));
      if ((score?.score.clearBonus ?? 0) > 0) {
        _at(end, () {
          _feedback(SoundId.boardClear, HapticKind.success);
          if (!reduceMotion) {
            effects.add(const OverlayFx(AssetPaths.fxBoardClear));
            notifyListeners();
          }
        });
      }
      if (!reduceMotion && pal != null) {
        _at(popStart, () {
          for (final h in hits) {
            for (final c in h.cells) {
              // The rendered shards carry the pop; keep only a sprinkle of theme colour.
              final n = FxArt.sheet(FxArt.tilePop) != null ? 1 + combo : 3 + combo * 2;
              particles.spawn(g.cellRectIndex(c).center, pal.highlight, n, g.cell * 5, g.cell * 0.18);
            }
          }
        });
        if (combo >= 3) {
          shakeAt = popStart;
          shakeAmp = g.cell * (combo >= 4 ? 0.12 : 0.07);
        }
      }
      if (pal != null) {
        // One popup per move at the centre of all exploding cells.
        var cx = 0.0, cy = 0.0, n = 0;
        for (final h in hits) {
          for (final c in h.cells) {
            final r = g.cellRectIndex(c);
            cx += r.center.dx;
            cy += r.center.dy;
            n++;
          }
        }
        final at = Offset(cx / n, cy / n);
        final firstPopup = popups.length;
        popups.add(_popup('+${score?.score.wordPoints ?? 0}', pal.ink, g.cell * 0.62, at, popStart, pal, big: true));
        if (combo >= 2) {
          final art = !reduceMotion && FxArt.sheet(FxArt.comboBurst) != null && FxArt.sheet(FxArt.comboNums) != null;
          if (art) {
            // Below the "+N" label, kept inside the board.
            final m = g.cell * 1.4;
            final size = g.rect.size;
            comboFx = ComboFx(
              combo,
              Offset(at.dx.clamp(m, size.width - m), (at.dy + g.cell * 1.2).clamp(m, size.height - m)),
              popStart + 60,
            );
          } else {
            popups.add(
              // The colour-blind orange is too light on a light board.
              _popup(
                '×$combo',
                WordLabel.legible(pal.highlight, pal.board),
                g.cell * 0.46,
                at + Offset(0, g.cell * 0.7),
                popStart + 80,
                pal,
              ),
            );
          }
        }
        if ((score?.score.clearBonus ?? 0) > 0) {
          popups.add(_popup('+100', pal.success, g.cell * 0.7, g.rect.size.center(Offset.zero), end, pal, big: true));
        }
        _addWordLabels(hits, fresh, tags, popups.sublist(firstPopup), hiStart, popStart, g, pal);
      }
    }

    phase = UiPhase.resolving;
    selectedPiece = null;
    notifyListeners();

    // Persist immediately (spec 7.1: save after every move).
    if (!tutorial) {
      unawaited(app.saveGame(_state, dailyDay));
      final summary = MoveSummary.fromEvents(action, events, language: _state.language);
      _logAnalytics(action, summary);
      if (action is! ContinueAction && action is! EndAction) {
        final rec = app.recordMove(summary);
        for (final m in rec.missions) {
          toasts.add(MissionToast(m));
        }
        if (rec.weekly != null) toasts.add(WeeklyToast(rec.weekly!));
        if (!reduceMotion && (rec.missions.isNotEmpty || rec.weekly != null)) {
          // A reward was just paid out: the gift opens under the toast.
          effects.add(const OverlayFx(AssetPaths.fxGiftOpen, align: Alignment(0, -0.56), size: 170));
        }
        for (final l in rec.levelUps) {
          toasts.add(LevelToast(l));
          if (!reduceMotion) effects.add(const OverlayFx(AssetPaths.fxLevelUp));
        }
        // Its chime as the toast comes up, once the move has settled. Only a
        // mission or the weekly goal pays XP mid-game, so a level-up comes
        // with one and outranks it. A move that ends the game leaves the
        // moment to the result's own sounds, and one that runs out of moves
        // to the 'Yer kalmadı' beat: no cheer inside it.
        final chime = rec.levelUps.isNotEmpty
            ? SoundId.levelUp
            : (rec.missions.isNotEmpty || rec.weekly != null ? SoundId.missionDone : null);
        if (chime != null && !_state.isOver && !_runsOut) _at(end + 150, () => _cheer(chime, HapticKind.place));
      }
      // What the save and this move's rewards added to the saved game (the
      // listener took most of it already; Devam Et's catch-up comes only
      // from the save): this game owns it from now on.
      adoptGrants();
    }

    _timers.add(Timer(Duration(microseconds: ((end - t0) * 1000).round()), () => _finish(action, events)));
  }

  void _finish(GameAction action, List<GameEvent> events) {
    displayGrid = _state.grid.copy();
    for (var i = 0; i < 64; i++) {
      if (!displayGrid.isFilled(i)) {
        clearAt[i] = _never;
        highlightAt[i] = _never;
      }
    }
    final beat = _ranOutOfMoves(action, events);
    phase = beat ? UiPhase.outOfMoves : _phaseFor(_state);
    notifyListeners();
    onResolved?.call(action, events);
    if (beat) {
      _beginOutOfMoves();
    } else if (_state.isOver) {
      _onGameOver();
    }
  }

  /// This move left nothing that fits: the game turned stuck, or over with
  /// [GameOverReason.noFit]. Ending a stuck game by choice is no news, and a
  /// stuck game that stays stuck has said it already.
  bool _ranOutOfMoves(GameAction action, List<GameEvent> events) =>
      !tutorial &&
      action is! EndAction &&
      events.any((e) => e is StatusChanged && (e.status == GameStatus.stuck || e.reason == GameOverReason.noFit));

  /// Plays the 'Yer kalmadı' beat ([OutOfMovesBeat]), then shows the stuck
  /// panel or the result. Input is locked meanwhile. Leaving is safe: a stuck
  /// game is saved, and an over one is recorded on the way out.
  void _beginOutOfMoves() {
    // A hand this very move dealt slides in first, so the player sees what
    // does not fit.
    final landed = handDealtAt + Motion.handIn.inMilliseconds + 3 * Motion.handStagger.inMilliseconds;
    _at(math.max(nowMs, landed), () {
      // Left or covered meanwhile: no beat to see.
      if (_leaving || !_onScreenNow) return _endOutOfMoves();
      final start = outOfMovesAt = nowMs;
      final hold = reduceMotion ? OutOfMovesBeat.holdReducedMs : OutOfMovesBeat.holdMs;
      if (!reduceMotion) _animUntil = math.max(_animUntil, start + OutOfMovesBeat.fxMs + 50);
      _feedback(SoundId.invalid, HapticKind.warning, volume: 0.6, pitch: 0.7);
      notifyListeners();
      // The result is a full replay of the game: work it out while the board
      // is still, not in the frame that opens the sheet.
      _at(start + math.min(OutOfMovesBeat.fxMs + 50, hold / 2), () {
        if (_state.isOver && _state.mode == GameMode.classic && !endRecorded) {
          endResult ??= app.previewGameEnd(_state);
        }
      });
      _at(start + hold, _endOutOfMoves);
    });
  }

  bool get _onScreenNow => onScreen?.call() ?? true;

  /// The beat is over: the stuck panel or the result. After the player left
  /// during it (back), the screen slides away as they last saw it: a
  /// finished game was recorded on the way out, and a stuck one is saved.
  /// Under a sheet the result is worked out in silence, no sound and no
  /// touch, ready when the sheet goes.
  void _endOutOfMoves() {
    if (_leaving) return;
    phase = _phaseFor(_state);
    notifyListeners();
    if (_state.isOver) _onGameOver(silent: !_onScreenNow);
  }

  /// Shows the result. [initial] (a game opened already over) skips the
  /// game-over sound; [silent] (one that ended under a sheet) plays nothing
  /// at all.
  Future<void> _onGameOver({bool initial = false, bool silent = false}) async {
    if (tutorial) return;
    phase = UiPhase.over;
    if (!initial && !silent) {
      // The daily's last hand played out is a success, not a loss.
      final done = state.mode == GameMode.daily && state.overReason == GameOverReason.handLimit;
      _feedback(done ? SoundId.missionDone : SoundId.gameOver, null);
    }
    if (state.mode == GameMode.daily) {
      if (!endRecorded) await _recordEnd();
    } else {
      // Usually worked out during the 'Yer kalmadı' beat already.
      endResult ??= app.previewGameEnd(state);
    }
    if (!silent) {
      if (endResult?.newRecord ?? false) {
        _at(nowMs + 500, () => _cheer(SoundId.newRecord, HapticKind.success));
      }
      for (final r in endResult?.rewards ?? const <Reward>[]) {
        if (r is LevelUpReward) _at(nowMs + 900, () => _cheer(SoundId.levelUp, null));
      }
    }
    notifyListeners();
  }

  /// The record just fell: the HUD's record line turns into the 'Yeni
  /// rekor!' chip, with a crown over it and a chime. A move that ended the
  /// game leaves the celebration to the result, and one that ran out of
  /// moves to the 'Yer kalmadı' beat and then the stuck panel or the result:
  /// as under a sheet, only the HUD changes. Nothing changes on a screen
  /// being left.
  void _recordBroken() {
    if (_leaving) return;
    recordBrokenAt = nowMs;
    _pastRecord = true;
    if (!_state.isOver && !_runsOut && _onScreenNow) {
      _feedback(SoundId.newRecord, HapticKind.success, volume: 0.6);
      if (!reduceMotion) {
        effects.add(const OverlayFx(AssetPaths.fxNewRecord, align: Alignment(0, -0.95), size: 150));
      }
    }
    notifyListeners();
  }

  /// How far into the score's count ([Motion.counter], from [scoreFrom] to
  /// [scoreTo]) the shown score first passes [mark], in milliseconds.
  double _countPast(int mark) {
    final ms = Motion.counter.inMilliseconds.toDouble();
    for (var t = 0.0; t < ms; t += 10) {
      if ((scoreFrom + (scoreTo - scoreFrom) * Curves.easeOut.transform(t / ms)).round() > mark) return t;
    }
    return ms;
  }

  /// The app model records every grant in the saved classic game: rewards a
  /// move pays (missions, levels, the weekly goal), power-ups added from
  /// outside play (purchases, gifts), and what Devam Et catches up on. When
  /// [AppModel.savedClassic] is this very game followed only by such grants,
  /// take it over, so the power-ups are usable now and survive the next
  /// save. True when the state changed. Only identity, counts and the few
  /// new actions are checked, so it is cheap enough for every inventory
  /// change.
  bool adoptGrants() {
    final saved = app.savedClassic;
    final mine = _state.actions;
    if (tutorial || _state.mode != GameMode.classic || saved == null || identical(saved, _state)) return false;
    if (saved.seed != _state.seed || saved.actions.length <= mine.length) return false;
    // The same history (shared action objects), then nothing but grants.
    if (mine.isNotEmpty && !identical(saved.actions[mine.length - 1], mine.last)) return false;
    for (var i = mine.length; i < saved.actions.length; i++) {
      if (saved.actions[i] is! GrantAction) return false;
    }
    _state = saved;
    return true;
  }

  /// [AppModel.inventoryVersion] changed. A grant leaves board and hand as
  /// they were, so the phase is re-derived only when the player is idle or
  /// stuck: never while a move resolves (this also runs inside [_apply],
  /// when the move's rewards are recorded), a piece is dragged, a target is
  /// picked or the game is over.
  void _onInventory() {
    if (_disposed || !adoptGrants()) return;
    if (phase == UiPhase.idle || phase == UiPhase.stuck) phase = _phaseFor(_state);
    notifyListeners();
  }

  UiPhase _phaseFor(GameState s) => switch (s.status) {
    GameStatus.over => UiPhase.over,
    GameStatus.stuck => UiPhase.stuck,
    GameStatus.playing => UiPhase.idle,
  };

  /// Runs [f] at [ms]. Whatever it sets moving gets its frames; a change
  /// that does not move must notify.
  void _at(double ms, VoidCallback f) {
    void run() {
      f();
      if (animating) _wake();
    }

    final delay = ms - nowMs;
    if (delay <= 0) {
      run();
    } else {
      _timers.add(Timer(Duration(microseconds: (delay * 1000).round()), run));
    }
  }

  void _feedback(SoundId? sound, HapticKind? haptic, {double volume = 1, double pitch = 1}) {
    if (sound != null) app.services.audio.play(sound, volume: volume, pitch: pitch);
    if (haptic != null) app.services.haptics.play(haptic);
  }

  /// [_feedback] for a cheer that comes a moment after what earned it: not
  /// on a screen being left, nor under a sheet.
  void _cheer(SoundId sound, HapticKind? haptic) {
    if (!_leaving && _onScreenNow) _feedback(sound, haptic);
  }

  TextPainter _label(String text, Color color, double size) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color, height: 1, fontFamily: 'AppFont'),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// A word label's tag: [tagSize] of a cell at the player's text size (never
  /// below the plain size), shrunk if its badge would be wider than [room].
  TextPainter _tagLabel(String text, Palette pal, double cell, double room) {
    final padding = cell * 0.28;
    var size = cell * tagSize * math.max(1.0, textScale);
    var tp = _label(text, pal.background, size);
    // Glyphs do not scale quite linearly: try again until it fits.
    for (var i = 0; i < 4 && tp.width + padding > room; i++) {
      size *= (room - padding) / tp.width * 0.99;
      tp.dispose();
      tp = _label(text, pal.background, size);
    }
    return tp;
  }

  /// A tag's font size at text scale 1, in cells.
  static const double tagSize = 0.28;

  /// A score popup over an outline in the board colour, [_outlineWidth] of
  /// the font size wide outside the letters, so '+N' reads on light tiles in
  /// dark mode too.
  ScorePopup _popup(String text, Color color, double size, Offset at, double startMs, Palette pal, {bool big = false}) {
    final outline = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          height: 1,
          fontFamily: 'AppFont',
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * _outlineWidth * size
            ..strokeJoin = StrokeJoin.round
            ..color = pal.board,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return ScorePopup(_label(text, color, size), at, startMs, big: big, outline: outline);
  }

  /// See [_popup].
  static const double _outlineWidth = 0.08;

  // ------------------------------------------------------------ words

  /// The move's words never built before: in neither the Kelime Defteri nor
  /// this game so far. From now on all of them count as seen. The tutorial
  /// has no news.
  Set<WordHit> _freshWords(GameState before, List<WordHit> hits) {
    if (tutorial || hits.isEmpty) return const {};
    final book = app.wordbookFor(before.language).entries;
    final seen = _seenIn(before);
    return {
      for (final h in hits)
        if (seen.add(h.word) && !book.containsKey(h.word)) h,
    };
  }

  /// The words built in [s] so far (a replay of its history, done once).
  Set<String> _seenIn(GameState s) {
    final known = _seenWords;
    if (known != null) return known;
    var words = <String>{};
    if (s.actions.isNotEmpty) {
      try {
        final played = app.summarize(s).words;
        words = {for (final w in played) w.word};
        // A resumed game shows the last word it popped, as it did before.
        if (lastWord == null && played.isNotEmpty) {
          lastWord = played.last.word;
          lastWordPoints = played.last.score;
          notifyListeners();
        }
      } catch (e, st) {
        app.services.crash.record(e, st, reason: 'words of a resumed game');
      }
    }
    return _seenWords = words;
  }

  /// Whether [word] would be news now (see [WordLabel.isNew]).
  @visibleForTesting
  bool isNewWord(String word) =>
      !tutorial && !app.wordbookFor(_state.language).entries.containsKey(word) && !_seenIn(_state).contains(word);

  /// The [WordLabel.maxPerMove] longest of [hits], longest first, in reading
  /// order on a tie.
  static List<WordHit> _longest(List<WordHit> hits) {
    final order = List.generate(hits.length, (i) => i)
      ..sort((a, b) => hits[a].length != hits[b].length ? hits[b].length - hits[a].length : a - b);
    return [for (final i in order.take(WordLabel.maxPerMove)) hits[i]];
  }

  /// [word] as a screen reader should say it: lower case by the rules of
  /// the game's word language (all capitals may be spelled out).
  String _spoken(String word) =>
      _state.language == WordLanguage.turkish.code ? TurkishText.toLower(word) : word.toLowerCase();

  /// The tags of the move's labelled words (see [WordLabel]): the longest one
  /// is praised from 6 letters on; otherwise a word never built before is
  /// tagged 'Yeni'. Without the tags' texts ([wordFx]) none shows.
  Map<WordHit, WordTag> _tags(List<WordHit> hits, Set<WordHit> fresh) {
    final ranked = _longest(hits);
    return {
      for (final h in ranked)
        if (identical(h, ranked.first) && h.length >= 6)
          h: h.length >= 8 ? WordTag.praise8 : (h.length == 7 ? WordTag.praise7 : WordTag.praise6)
        else if (fresh.contains(h))
          h: WordTag.newWord,
    };
  }

  /// Labels for the move's longest words (see [WordLabel]), with their
  /// [tags] (see [_tags]). Each sits above its word, or below it when the top of
  /// the board is in the way, and stays on the board, clear of the other
  /// labels and of the words they belong to; if it can, also of the score
  /// popups rising meanwhile ([moving]) and the combo numeral, and then of
  /// the other words.
  void _addWordLabels(
    List<WordHit> hits,
    Set<WordHit> fresh,
    Map<WordHit, WordTag> tags,
    List<ScorePopup> moving,
    double startMs,
    double popStart,
    BoardGeometry g,
    Palette pal,
  ) {
    final ranked = _longest(hits);
    final cell = g.cell;
    final bounds = (Offset.zero & g.rect.size).deflate(cell * 0.08);
    final cf = comboFx;
    final scores = [
      for (final p in moving) _popupPath(p, g),
      if (cf != null && cf.startMs > startMs)
        Rect.fromCenter(
          center: cf.center,
          width: ComboFx.sizeFor(cf.count, cell) * ComboFx.numeralScale * 1.1,
          height: ComboFx.sizeFor(cf.count, cell) * ComboFx.numeralScale * 1.1,
        ),
    ];
    final hard = <Rect>[];
    final labeled = <WordHit>{};
    final pillColor = WordLabel.legible(pal.highlight, pal.onAccent);
    for (final h in ranked) {
      final tag = tags[h];
      final wordText = _label(h.word, pal.onAccent, cell * 0.42);
      final strings = wordFx;
      final tagText = tag == null || strings == null ? null : _tagLabel(strings.of(tag), pal, cell, bounds.width);
      final pillSize = Size(wordText.width + cell * 0.4, wordText.height + cell * 0.2);
      final badgeSize = tagText == null ? null : Size(tagText.width + cell * 0.28, tagText.height + cell * 0.12);
      // The tag overlaps the pill's top padding only, never the letters.
      final lift = badgeSize == null ? 0.0 : badgeSize.height - cell * 0.04;
      final block = Size(math.max(pillSize.width, badgeSize?.width ?? 0), pillSize.height + lift);
      final word = _wordRect(h, g);
      labeled.add(h);
      hard.add(word);
      final others = [
        for (final o in hits)
          if (!labeled.contains(o)) _wordRect(o, g),
      ];
      final spot = _labelSpot(h, block, g, bounds, [hard, scores, others]);
      hard.add(spot.inflate(g.gap / 2));
      wordLabels.add(
        WordLabel(
          word: h.word,
          isNew: fresh.contains(h),
          tag: tag,
          wordText: wordText,
          pill: Rect.fromLTWH(
            spot.center.dx - pillSize.width / 2,
            spot.bottom - pillSize.height,
            pillSize.width,
            pillSize.height,
          ),
          pillColor: pillColor,
          tagText: tagText,
          badge: badgeSize == null
              ? null
              : Rect.fromLTWH(spot.center.dx - badgeSize.width / 2, spot.top, badgeSize.width, badgeSize.height),
          badgeColor: pal.ink,
          anchor: Offset(
            word.center.dx.clamp(spot.left, spot.right).toDouble(),
            word.center.dy.clamp(spot.top, spot.bottom).toDouble(),
          ),
          startMs: startMs,
          endMs: popStart + h.length * Motion.popPerLetter.inMilliseconds + 400,
        ),
      );
    }
  }

  /// Where a label block of [size] goes for [h]: above it (an across word:
  /// over its middle; a down word: over its top letter), a row higher, below
  /// it, then further out in the cross direction. The first spot that,
  /// moved onto the board, is clear of all the [obstacles]; else the first
  /// clear of all but the last group, and so on; else the first spot.
  static Rect _labelSpot(WordHit h, Size size, BoardGeometry g, Rect bounds, List<List<Rect>> obstacles) {
    final first = g.cellRectIndex(h.cells.first), last = g.cellRectIndex(h.cells.last);
    final across = h.direction == WordDirection.horizontal;
    final cx = across ? (first.left + last.right) / 2 : first.center.dx;
    final above = Rect.fromLTWH(cx - size.width / 2, first.top - g.gap - size.height, size.width, size.height);
    final below = Rect.fromLTWH(cx - size.width / 2, last.bottom + g.gap, size.width, size.height);
    final step = Offset(0, size.height + g.gap);
    final candidates = <Rect>[above, above.shift(-step), below, below.shift(step)];
    if (across) {
      candidates.addAll([above.shift(-step * 2), below.shift(step * 2)]);
    } else {
      // Beside the top letter, then above it further to either side.
      final beside = Rect.fromCenter(center: first.center, width: size.width, height: size.height);
      final side = Offset(size.width / 2 + g.cell / 2 + g.gap, 0);
      final wide = Offset(size.width + g.gap, 0);
      candidates.addAll([beside.shift(side), beside.shift(-side), above.shift(wide), above.shift(-wide)]);
    }
    Rect onBoard(Rect r) => r.shift(
      Offset(
        r.left < bounds.left ? bounds.left - r.left : (r.right > bounds.right ? bounds.right - r.right : 0),
        r.top < bounds.top ? bounds.top - r.top : (r.bottom > bounds.bottom ? bounds.bottom - r.bottom : 0),
      ),
    );
    for (var n = obstacles.length; n > 0; n--) {
      for (final c in candidates) {
        final r = onBoard(c);
        if (!obstacles.take(n).any((group) => group.any(r.overlaps))) return r;
      }
    }
    return onBoard(above);
  }

  /// The cells of [h].
  static Rect _wordRect(WordHit h, BoardGeometry g) =>
      g.cellRectIndex(h.cells.first).expandToInclude(g.cellRectIndex(h.cells.last));

  /// All the board a score popup covers as it rises (see the board painter).
  Rect _popupPath(ScorePopup p, BoardGeometry g) {
    final rise = (reduceMotion ? 0.3 : 1.0) * g.cell * 0.9;
    final s = p.painter.size;
    return Rect.fromLTRB(
      p.at.dx - s.width / 2,
      p.at.dy - s.height / 2 - rise,
      p.at.dx + s.width / 2,
      p.at.dy + s.height / 2,
    );
  }

  void _clearWordLabels() {
    for (final w in wordLabels) {
      w.dispose();
    }
    wordLabels.clear();
  }

  void _clearPopups() {
    for (final p in popups) {
      p.dispose();
    }
    popups.clear();
  }

  void _logAnalytics(GameAction a, MoveSummary m) {
    final an = app.services.analytics;
    if (a is PlaceAction) an.log(AnalyticsEvent.move, {'placed_cells': m.placedCells, 'words': m.words.length});
    for (final w in m.words) {
      an.log(AnalyticsEvent.wordFormed, {'length': w.length, 'score': w.score});
    }
    if (m.combo >= 2) an.log(AnalyticsEvent.combo, {'n': m.combo});
    if (m.powerup != null) an.log(AnalyticsEvent.powerupUsed, {'type': m.powerup!.name});
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker = null; // the screen's: it disposes it
    app.inventoryVersion.removeListener(_onInventory);
    for (final t in _timers) {
      t.cancel();
    }
    _clearWordLabels();
    _clearPopups();
    previewLabel?.dispose();
    previewLabel = null;
    frame.dispose();
    super.dispose();
  }
}
