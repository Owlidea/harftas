import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/asset_paths.dart';
import '../../progress/profile.dart';
import '../../core/core.dart';
import '../../l10n/app_localizations.dart';
import '../../progress/calendar.dart';
import '../../progress/next_goal.dart';
import '../../progress/progression.dart';
import '../../services/ads_service.dart';
import '../components/app_icon.dart';
import '../components/confetti.dart';
import '../components/overlays.dart';
import '../components/packs.dart';
import '../components/reward_badges.dart';
import '../components/sprite_anim.dart';
import '../components/widgets.dart';
import '../game/board_view.dart';
import '../game/game_controller.dart';
import '../game/pause_sheet.dart';
import '../game/refill_sheet.dart';
import '../game/tile_renderer.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'achievements_section.dart' show achievementName;
import 'missions_screen.dart' show levelUpText, missionText;
import 'share_card.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.initial, this.dailyDay});

  final GameState initial;
  final DayKey? dailyDay;

  static Route<void> route(GameState s, {DayKey? dailyDay}) => MaterialPageRoute(
    builder: (_) => GameScreen(initial: s, dailyDay: dailyDay),
  );

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late final GameController c;
  late final Ticker _ticker;
  late final AppLifecycleListener _lifecycle;
  final _boardKey = GlobalKey();
  final _slotKeys = List.generate(3, (_) => GlobalKey());
  final _shareKey = GlobalKey();
  TileRenderer? _renderer;
  Palette? _rendererPalette;
  String? _rendererStyle;
  bool _letterSheetOpen = false;
  bool _refillOpen = false;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    c = GameController(app: app, state: widget.initial, dailyDay: widget.dailyDay)
      ..addListener(_onChange)
      ..onNeedPowerup = _needPowerup;
    _ticker = createTicker(_onTick)..start();
    _lifecycle = AppLifecycleListener(onHide: c.cancelDrag, onPause: c.cancelDrag);
    c.playEntrance();
    // The controller stops the ticker whenever nothing moves and starts it
    // again on the next change: no frames while the player thinks.
    c.ticker = _ticker;
  }

  void _onTick(Duration d) => c.tick(d);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = context.palette;
    final style = context.appTheme.tileStyle;
    if (_renderer == null || _rendererPalette != p || _rendererStyle != style.id) {
      final config = AppScope.read(context).dataFor(c.state.language)!.config;
      _renderer = TileRenderer(palette: p, style: style, scores: config.letterScores);
      _rendererPalette = p;
      _rendererStyle = style.id;
    }
    final route = ModalRoute.of(context);
    final l = L10n.of(context);
    c
      ..palette = p
      ..wordFx = WordFxStrings(
        praise6: l.praise6,
        praise7: l.praise7,
        praise8: l.praise8,
        newWord: upperUi(context, l.newWordTag),
        newWordSpoken: l.newWordTag,
      )
      ..reduceMotion = context.reduceMotion
      ..textScale = MediaQuery.textScalerOf(context).scale(1)
      // Not current once popped (even while it slides away) or covered.
      ..onScreen = () => mounted && (route?.isCurrent ?? true);
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    _showToasts();
    if (c.effects.isNotEmpty) {
      for (final e in c.effects) {
        if (SpriteAnim.available(e.asset)) _fx.add((id: _fxSeq++, fx: e));
      }
      c.effects.clear();
    }
    if (c.phase == UiPhase.pickJokerLetter && !_letterSheetOpen) _pickLetter();
    if (c.phase == UiPhase.over && c.endResult?.dailyResult != null) _maybeAskNotifications();
  }

  /// The chosen board surface, if the player has unlocked it.
  String _boardStyle(BuildContext context) {
    final app = AppScope.of(context);
    final id = app.settings.boardStyleId;
    return app.profile.unlockedBoardStyles.contains(id) ? id : 'plain';
  }

  /// Celebration sprite sheets currently playing over the board.
  final List<({int id, OverlayFx fx})> _fx = [];
  int _fxSeq = 0;

  void _showToasts() {
    if (c.toasts.isEmpty) return;
    final l = L10n.of(context);
    final items = List.of(c.toasts);
    c.toasts.clear();
    for (final t in items) {
      final text = switch (t) {
        MissionToast(:final mission) =>
          '${l.missionCompleted}: ${missionText(l, mission, language: WordLanguage.byCode(c.state.language)!)}',
        LevelToast(:final reward) => levelUpText(l, reward.level, reward.reward),
        WeeklyToast() => l.weeklyDone,
        TextToast(kind: TextToastKind.dailyNoPowerups) => l.dailyNoPowerups,
        TextToast(kind: TextToastKind.noPowerupLeft) => l.noPowerupLeft,
        TextToast(kind: TextToastKind.rewardNotReady) => l.rewardNotReady,
      };
      showGameToast(
        context,
        text,
        icon: switch (t) {
          MissionToast() => AppIconName.missions,
          LevelToast() => AppIconName.star,
          WeeklyToast() => AppIconName.gift,
          TextToast() => AppIconName.info,
        },
      );
    }
  }

  bool _askedThisScreen = false;
  Future<void> _maybeAskNotifications() async {
    final app = AppScope.read(context);
    if (_askedThisScreen || app.profile.notificationAsked) return;
    _askedThisScreen = true;
    // Spec 8: ask only after the first daily puzzle, explaining why.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    final l = L10n.of(context);
    final yes = await showConfirmSheet(
      context,
      title: l.notifAskTitle,
      body: l.notifAskBody,
      confirm: l.notifAllow,
      cancel: l.notifDeny,
      icon: AppIconName.calendar,
    );
    app.profile.notificationAsked = true;
    unawaited(app.saveProfile());
    if (yes) {
      await app.enableNotifications(
        ReminderTexts(
          dailyTitle: l.notifDailyTitle,
          dailyBody: l.notifDailyBody,
          streakTitle: l.notifStreakTitle,
          streakBody: l.notifStreakBody,
          channelName: l.notifChannelName,
          channelDescription: l.notifChannelDesc,
        ),
      );
    }
  }

  void _measure() {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    if (c.geometry?.rect != rect) c.geometry = BoardGeometry(rect);
    for (var i = 0; i < 3; i++) {
      final b = _slotKeys[i].currentContext?.findRenderObject() as RenderBox?;
      if (b != null && b.hasSize) c.slotCenters[i] = b.localToGlobal(b.size.center(Offset.zero));
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _lifecycle.dispose();
    c
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ actions

  Future<void> _pickLetter() async {
    _letterSheetOpen = true;
    final l = L10n.of(context);
    final letter = await showGameSheet<String>(
      context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.s4, 0, Space.s4, Space.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.jokerPickLetter, style: ctx.text.headlineSmall),
              const SizedBox(height: Space.s3),
              Wrap(
                spacing: Space.s2,
                runSpacing: Space.s2,
                alignment: WrapAlignment.center,
                children: [
                  for (final letter in WordLanguage.byCode(c.state.language)!.letters)
                    Semantics(
                      button: true,
                      label: letter,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(Radii.sm),
                        onTap: () => Navigator.pop(ctx, letter),
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ctx.palette.tile,
                            borderRadius: BorderRadius.circular(Radii.sm),
                            border: Border.all(color: ctx.palette.tileEdge),
                          ),
                          child: Text(
                            letter,
                            style: ctx.text.headlineSmall!.copyWith(color: ctx.palette.tileInk),
                            textScaler: TextScaler.noScaling,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    _letterSheetOpen = false;
    c.chooseJokerLetter(letter);
  }

  /// [GameController.onNeedPowerup]: the player tapped a power-up none are
  /// left of, its slot or its row on the stuck panel. Opens the refill
  /// sheet, one at a time; false when it would have nothing to offer.
  bool _needPowerup(PowerupType t) {
    if (_refillOpen) return true;
    if (!refillOffered(AppScope.read(context), type: t)) return false;
    _refillOpen = true;
    final entry = c.phase == UiPhase.stuck ? 'stuck' : 'empty_slot';
    unawaited(showRefillSheet(context, controller: c, type: t, entry: entry).whenComplete(() => _refillOpen = false));
    return true;
  }

  Future<void> _pause() async {
    // The 'Yer kalmadı' beat leads straight to the stuck panel or the result,
    // which cover the pause button too.
    if (c.phase == UiPhase.outOfMoves) return;
    c.cancelDrag();
    final l = L10n.of(context);
    final app = AppScope.read(context);
    final action = await showPauseSheet(context, state: c.state);
    if (!mounted) return;
    if (action == PauseAction.menu) {
      Navigator.of(context).pop();
    } else if (action == PauseAction.restart) {
      final ok = await showConfirmSheet(
        context,
        title: l.restartConfirmTitle,
        body: l.restartConfirmBody,
        confirm: l.restart,
        cancel: l.cancel,
        icon: AppIconName.powerupRefresh,
      );
      if (!ok || !mounted) return;
      // A game that ended behind the sheet keeps its result.
      await c.leaveFinishedGame();
      if (mounted) c.reset(app.newClassicGame());
    }
  }

  Future<void> _playAgain() async {
    final app = AppScope.read(context);
    await c.leaveFinishedGame();
    if (!mounted) return;
    c.reset(app.newClassicGame());
  }

  Future<void> _home() async {
    await c.leaveFinishedGame();
    if (mounted) Navigator.of(context).pop();
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final p = context.palette;
    final app = AppScope.of(context);
    final left = app.settings.leftHanded;
    return PopScope(
      canPop: c.phase != UiPhase.resolving,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(c.leaveFinishedGame());
      },
      child: Scaffold(
        backgroundColor: p.background,
        body: Stack(
          children: [
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = math.min(box.maxWidth - 2 * Space.screenGutter, 560.0);
                  return Center(
                    child: SizedBox(
                      width: width,
                      child: Column(
                        children: [
                          // The beat leads straight to the stuck panel or the
                          // result: the pause button rests (and says so).
                          _Hud(controller: c, leftHanded: left, onPause: c.phase == UiPhase.outOfMoves ? null : _pause),
                          // What the HUD leaves, measured: the status bar and the
                          // text size have had their say. The HUD keeps one height
                          // through a run, so the board stays put.
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, rest) {
                                // A new size (split screen, a foldable, a tablet
                                // turned) moves the board without a rebuild of the
                                // screen: measure it again, so taps find their cells.
                                WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
                                final fit = _GameColumn.fit(width: width, screen: box.maxHeight, rest: rest.maxHeight);
                                return Column(
                                  children: [
                                    const Spacer(flex: 2),
                                    SizedBox.square(
                                      dimension: fit.board,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          BoardView(
                                            controller: c,
                                            renderer: _renderer!,
                                            boardKey: _boardKey,
                                            boardStyle: _boardStyle(context),
                                          ),
                                          // Fades in and, as the panel or result comes up, out.
                                          AnimatedSwitcher(
                                            duration: OutOfMovesBeat.bannerIn,
                                            child: c.showOutOfMoves
                                                ? const _OutOfMovesBanner()
                                                : const SizedBox.shrink(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: fit.gap),
                                    _PowerupBar(controller: c, leftHanded: left),
                                    const Spacer(),
                                    Container(
                                      height: fit.tray,
                                      decoration: BoxDecoration(
                                        color: p.surface.withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(Radii.xl + 4),
                                        border: Border.all(color: p.divider.withValues(alpha: 0.7)),
                                      ),
                                      child: Row(
                                        children: [
                                          for (var i = 0; i < 3; i++)
                                            Expanded(
                                              child: HandSlot(
                                                key: _slotKeys[i],
                                                controller: c,
                                                index: i,
                                                renderer: _renderer!,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: fit.bottom),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned.fill(
              child: DragOverlay(controller: c, renderer: _renderer!),
            ),
            for (final fx in _fx)
              Positioned.fill(
                key: ValueKey(fx.id),
                child: IgnorePointer(
                  child: Align(
                    alignment: fx.fx.align,
                    child: SpriteAnim(
                      fx.fx.asset,
                      size: fx.fx.size,
                      onDone: () {
                        if (mounted) setState(() => _fx.removeWhere((e) => e.id == fx.id));
                      },
                    ),
                  ),
                ),
              ),
            if (c.phase == UiPhase.pickHammerCell || c.phase == UiPhase.pickJokerCell)
              _Hint(
                text: c.phase == UiPhase.pickHammerCell
                    ? L10n.of(context).hammerPickCell
                    : L10n.of(context).jokerPickCell,
              ),
            if (c.phase == UiPhase.stuck) _StuckPanel(controller: c),
            if (c.phase == UiPhase.over)
              _GameOverPanel(controller: c, onPlayAgain: _playAgain, onHome: _home, shareKey: _shareKey),
            if (c.phase == UiPhase.over && (c.endResult?.newRecord ?? false))
              const Positioned.fill(child: Celebration()),
          ],
        ),
      ),
    );
  }
}

typedef AppSettingsUpdate = AppSettings Function(bool v);

/// How the game column shares the height the HUD leaves (1.2): the board,
/// the power-up bar and the hand tray. On a tall phone the board is as wide
/// as the column, up to 56% of the screen, and the tray takes spare height
/// in the thumb zone. Where that does not fit what the status bar and the
/// text size leave, the column goes tight: the tray and the gaps give some
/// back first (the pieces scale to the tray), and only then the board
/// shrinks, so the power-ups and the hand are never pushed off.
class _GameColumn {
  const _GameColumn(this.board, this.tray, this.gap, this.bottom);

  /// The board's side, the tray's height, the gap between the board and
  /// the power-up bar, and the one under the tray.
  final double board, tray, gap, bottom;

  /// The power-up bar's height (also the daily's rules line).
  static const double bar = 84;

  /// The column [width] wide, on a safe area [screen] high, with [rest] of
  /// it left under the HUD.
  static _GameColumn fit({required double width, required double screen, required double rest}) {
    double tray(double board, bool tight) =>
        math.max(board * (tight ? 0.32 : 0.4), math.min(screen * (tight ? 0.17 : 0.19), 188.0));
    final board = math.max(0.0, math.min(width, screen * 0.56));
    if (board + tray(board, false) + bar + Space.s4 + Space.s3 <= rest) {
      return _GameColumn(board, tray(board, false), Space.s4, Space.s3);
    }
    final room = rest - bar - 2 * Space.s2;
    // The tray at its tight share (a third of the board, at least 17% of the
    // screen) and the board must fit: whole pixels, so nothing overflows.
    final small = math.min(board, math.min(room / 1.32, room - math.min(screen * 0.17, 188.0)));
    final b = math.max(0.0, small.floorToDouble());
    return _GameColumn(b, tray(b, true), Space.s2, Space.s2);
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.controller, required this.leftHanded, required this.onPause});
  final GameController controller;
  final bool leftHanded;
  final VoidCallback? onPause;

  /// Each side slot's width: the streak or hand chip on one, the pause
  /// button on the other, each at the outer edge.
  static const double sideWidth = 104;

  /// How far the record chip may reach into the sides: up to the pause
  /// button, with a gap. The sides sit level with the score's digits, the
  /// chip under them, so it passes under the streak chip.
  static const double chipReach = sideWidth - (Space.touch + Space.s1) - Space.s1;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final s = controller.state;
    final pause = IconBtn(icon: AppIconName.pause, label: l.pause, onPressed: onPause);
    final streak10 = s.streak == 0 ? 10 : math.min(10 + s.streak - 1, 20);
    final side = s.mode == GameMode.daily
        ? InfoChip(
            icon: AppIconName.calendar,
            text: l.handOf(
              math.min(s.handCounter, app.dataFor(s.language)!.config.dailyHandLimit),
              app.dataFor(s.language)!.config.dailyHandLimit,
            ),
          )
        : AnimatedOpacity(
            duration: Motion.pick,
            opacity: s.streak >= 2 ? 1 : 0,
            child: InfoChip(
              icon: AppIconName.streak,
              text: l.streakMultiplier(decimal1(context, streak10 / 10)),
              highlight: s.streak >= 5,
            ),
          );
    final score = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<int>(
          valueListenable: controller.frame,
          builder: (context, _, _) {
            final v = controller.displayedScore.round();
            final words = controller.moveWordsA11y;
            return Semantics(
              liveRegion: true,
              // A move that built words says them first: 'kar, +12. Skor 130'.
              label: words == null ? l.a11yScore(s.score) : '$words. ${l.a11yScore(s.score)}',
              excludeSemantics: true,
              child: Text(
                '$v',
                style: TypeScale.score.copyWith(color: context.palette.ink, fontFamily: appFontFamily),
              ),
            );
          },
        ),
        // The record of the game's own word language (karar 30).
        if (s.mode == GameMode.classic)
          controller.runBest > 0
              ? _RecordLine(controller: controller, reach: chipReach)
              : Text(
                  '${l.best} ${math.max(app.profile.bestScoreFor(s.language), s.score)}',
                  style: context.text.bodySmall,
                ),
      ],
    );
    // The sides sit at the top, level with the digits: the record line
    // under the digits, and the chip it turns into, keep clear of them.
    final children = <Widget>[
      SizedBox(
        width: sideWidth,
        child: Align(alignment: Alignment.topLeft, child: leftHanded ? pause : side),
      ),
      Expanded(child: score),
      SizedBox(
        width: sideWidth,
        child: Align(alignment: Alignment.topRight, child: leftHanded ? side : pause),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.s1, Space.s2, Space.s1, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

/// The HUD's record line in a classic game with a record to pass (1.2). It
/// reads 'En iyi {record}'. From [barFrom] of the record on, a thin bar under
/// it fills toward the record, marked at its end, as the score counts.
/// Once the record falls, the line turns into a highlighted 'Yeni rekor!'
/// chip that pops in and is read out. The chip is laid out from the start,
/// unseen, so the line is as tall as the chip all run long and nothing below
/// it moves when it comes; it may reach [reach] past the line's column into
/// the HUD's sides, under their content.
class _RecordLine extends StatelessWidget {
  const _RecordLine({required this.controller, required this.reach});
  final GameController controller;
  final double reach;

  /// The bar shows from this share of the record on.
  static const double barFrom = 0.7;
  static const Size barSize = Size(64, 3);

  /// The key and size of the record's mark at the bar's end. The bar's pale
  /// track barely shows on the HUD's ground; the mark keeps 3:1 there (WCAG
  /// 1.4.11), so how far the record is still reads.
  static const Key barEnd = ValueKey('recordBarEnd');
  static const Size barEndSize = Size(2, 7);

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final best = controller.runBest;
    final reduce = context.reduceMotion;
    final past = controller.pastRecord;
    final fade = reduce ? Duration.zero : Motion.pick;
    final p = context.palette;
    final line = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${l.best} $best', style: context.text.bodySmall),
        const SizedBox(height: 3),
        // The score counts up frame by frame; so does the bar. With reduce
        // motion it comes without a fade.
        ValueListenableBuilder<int>(
          valueListenable: controller.frame,
          builder: (context, _, _) {
            final shown = controller.displayedScore;
            return AnimatedOpacity(
              opacity: shown >= barFrom * best ? 1 : 0,
              duration: fade,
              child: SizedBox.fromSize(
                size: barSize,
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    ProgressBar(value: math.min(1, shown / best), height: barSize.height),
                    Positioned(
                      key: barEnd,
                      right: -barEndSize.width / 2,
                      top: (barSize.height - barEndSize.height) / 2,
                      width: barEndSize.width,
                      height: barEndSize.height,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.inkMuted,
                          borderRadius: BorderRadius.circular(barEndSize.width / 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        final shown = Semantics(
          liveRegion: true,
          container: true,
          child: InfoChip(icon: AppIconName.crown, text: l.newRecord, highlight: true),
        );
        return SizedBox(
          width: box.maxWidth,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              AnimatedOpacity(opacity: past ? 0 : 1, duration: fade, child: line),
              OverflowBox(
                minWidth: 0,
                maxWidth: box.maxWidth + 2 * reach,
                fit: OverflowBoxFit.deferToChild,
                child: !past
                    // Unseen and unread until the record falls.
                    ? Visibility(
                        visible: false,
                        maintainState: true,
                        maintainAnimation: true,
                        maintainSize: true,
                        child: shown,
                      )
                    // It pops in as the record falls; a game resumed past it
                    // shows it at once.
                    : reduce || controller.recordBrokenAt <= GameController.never
                    ? shown
                    : TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 360),
                        curve: Curves.easeOutBack,
                        builder: (context, t, child) => Transform.scale(
                          scale: 0.6 + 0.4 * t,
                          child: Opacity(opacity: t.clamp(0, 1).toDouble(), child: child),
                        ),
                        child: shown,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PowerupBar extends StatelessWidget {
  const _PowerupBar({required this.controller, required this.leftHanded});
  final GameController controller;
  final bool leftHanded;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final s = controller.state;
    if (s.mode == GameMode.daily) {
      return SizedBox(
        height: _GameColumn.bar,
        child: Center(
          child: Text(l.dailyRules, textAlign: TextAlign.center, style: context.text.bodySmall),
        ),
      );
    }
    final p = context.palette;
    final app = AppScope.of(context);
    Widget btn(PowerupType t, AppIconName icon) {
      final n = s.powerup(t);
      final active =
          (t == PowerupType.joker && controller.phase == UiPhase.pickJokerCell) ||
          (t == PowerupType.hammer && controller.phase == UiPhase.pickHammerCell);
      final empty = n == 0;
      // An empty slot opens the refill sheet: a '+' on the accent instead
      // of a grey 0, wherever the sheet has something to offer.
      final refill = empty && refillOffered(app, type: t);
      final fg = active ? p.onAccent : (empty ? p.inkMuted : p.accent);
      void tap() {
        tapFeedback(context);
        controller.tapPowerup(t);
      }

      return Semantics(
        button: true,
        selected: active,
        label: refill ? l.a11yPowerupEmpty(powerupName(l, t)) : l.a11yPowerup(powerupName(l, t), n),
        excludeSemantics: true,
        // Its own tap: the gesture detector's is hidden with the children.
        onTap: tap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: Motion.pick,
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? p.accent : p.surface,
                        borderRadius: BorderRadius.circular(Radii.md + 2),
                        border: Border.all(color: active ? p.accent : p.divider, width: 1.2),
                      ),
                      child: Opacity(
                        opacity: empty && !active ? 0.55 : 1,
                        child: Image.asset(
                          AssetPaths.powerupArtwork(icon),
                          width: 38,
                          height: 38,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => AppIcon(icon, size: 28, color: fg),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -6,
                      top: -6,
                      child: AnimatedContainer(
                        duration: Motion.pick,
                        constraints: const BoxConstraints(minWidth: 22),
                        height: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: refill ? p.accent : (empty ? p.surfaceAlt : p.ink),
                          borderRadius: BorderRadius.circular(Radii.pill),
                          border: Border.all(color: p.background, width: 2),
                        ),
                        child: Text(
                          refill ? '+' : '$n',
                          textScaler: TextScaler.noScaling,
                          style: context.text.bodySmall!.copyWith(
                            color: refill ? p.onAccent : (empty ? p.inkMuted : p.background),
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s1 + 2),
                Text(
                  powerupName(l, t),
                  textScaler: TextScaler.noScaling,
                  style: context.text.bodySmall!.copyWith(
                    color: active ? p.accent : p.inkMuted,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: _GameColumn.bar,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: leftHanded ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          btn(PowerupType.refresh, AppIconName.powerupRefresh),
          btn(PowerupType.joker, AppIconName.powerupJoker),
          btn(PowerupType.hammer, AppIconName.powerupHammer),
        ],
      ),
    );
  }
}

/// 'Yer kalmadı' over the board while the out-of-moves beat plays. It lets
/// touches through and is read out; it scales in (with reduce motion it only
/// fades, which its AnimatedSwitcher does).
class _OutOfMovesBanner extends StatelessWidget {
  const _OutOfMovesBanner();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.s5, vertical: Space.s3),
      decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(Radii.pill)),
      child: Text(
        L10n.of(context).stuckTitle,
        textAlign: TextAlign.center,
        style: context.text.titleMedium!.copyWith(color: p.background, fontWeight: FontWeight.w800),
      ),
    );
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.all(Space.s4),
        child: Center(
          child: Semantics(
            liveRegion: true,
            container: true,
            child: context.reduceMotion
                ? pill
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.7, end: 1),
                    duration: OutOfMovesBeat.bannerIn,
                    curve: Curves.easeOutBack,
                    builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                    child: pill,
                  ),
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Positioned(
    left: Space.s4,
    right: Space.s4,
    top: MediaQuery.paddingOf(context).top + 72,
    child: IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
          decoration: BoxDecoration(color: context.palette.ink, borderRadius: BorderRadius.circular(Radii.pill)),
          child: Text(text, style: context.text.labelLarge!.copyWith(color: context.palette.background)),
        ),
      ),
    ),
  );
}

/// Bottom sheet-like overlay; keeps the board visible above.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Motion.screen,
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: p.background.withValues(alpha: 0.55 * t)),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionalTranslation(
                translation: Offset(0, context.reduceMotion ? 0 : (1 - t) * 0.3),
                child: Opacity(opacity: t, child: child),
              ),
            ),
          ],
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
          child: Container(
            width: double.infinity,
            // Never under the status bar, even when the sheet fills the screen.
            margin: EdgeInsets.fromLTRB(Space.s3, Space.s3 + MediaQuery.paddingOf(context).top, Space.s3, Space.s3),
            padding: const EdgeInsets.fromLTRB(Space.s5, Space.s6, Space.s5, Space.s5),
            decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(Radii.xl)),
            // Scrolls instead of overflowing when a small screen and large
            // text make the sheet taller than the display.
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(physics: const ClampingScrollPhysics(), child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// No piece fits, but a power-up can help (spec 14): one row per power-up,
/// with what it does. One that is left is used from here. An empty one
/// opens the refill sheet ('+ Çekiç'), or, for a Premium owner with free
/// power-ups left today, gives one at once ('+1 Çekiç' with the crown).
/// The panel itself never starts an ad.
class _StuckPanel extends StatelessWidget {
  const _StuckPanel({required this.controller});
  final GameController controller;

  /// A Premium owner's free power-up: at once, with no ad.
  Future<void> _claim(BuildContext context, PowerupType t) async {
    final app = AppScope.read(context);
    final l = L10n.of(context);
    if (!app.profile.adsRemoved) return; // never an ad from this panel
    final outcome = await app.claimFreePowerup(type: t, inGame: true);
    if (outcome == RewardOutcome.rewarded && context.mounted) {
      showGameToast(context, l.earnedPowerup(powerupName(l, t)), icon: AppIconName.gift);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final s = controller.state;
    // An owner's free power-up needs no ad, so it is given right here.
    final instant = app.profile.adsRemoved && app.freePowerupOffered(inGame: true);
    Widget row(PowerupType t) {
      final name = powerupName(l, t);
      final desc = powerupDescription(l, t);
      final n = s.powerup(t);
      final Widget child;
      if (n > 0) {
        child = PowerupRow(
          type: t,
          title: '$name · $n',
          subtitle: desc,
          semanticsLabel: '${l.a11yPowerup(name, n)}. $desc',
          onTap: () => controller.tapPowerup(t),
        );
      } else if (instant) {
        final title = l.earnedPowerup(name);
        child = PowerupRow(
          type: t,
          title: title,
          subtitle: desc,
          tag: const PremiumBadge(compact: true),
          semanticsLabel: '${rewardSemantics(l, app, title)}. $desc',
          faded: true,
          onTap: () => unawaited(_claim(context, t)),
        );
      } else if (refillOffered(app, type: t)) {
        child = PowerupRow(
          type: t,
          title: '+ $name',
          subtitle: desc,
          semanticsLabel: '${l.a11yPowerupEmpty(name)} $desc',
          faded: true,
          onTap: () => controller.tapPowerup(t),
        );
      } else {
        // Nothing to offer here (the web build): none left, and no tap.
        child = PowerupRow(
          type: t,
          title: '$name · 0',
          subtitle: desc,
          semanticsLabel: '${l.a11yPowerup(name, 0)}. $desc',
          faded: true,
          onTap: null,
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: Space.s2),
        child: child,
      );
    }

    return _Sheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.stuckTitle, textAlign: TextAlign.center, style: context.text.titleLarge),
          const SizedBox(height: Space.s1),
          Text(l.stuckBody, textAlign: TextAlign.center, style: context.text.bodySmall),
          const SizedBox(height: Space.s4),
          row(PowerupType.refresh),
          row(PowerupType.hammer),
          row(PowerupType.joker),
          const SizedBox(height: Space.s1),
          Center(
            child: QuietButton(label: l.endGame, onPressed: controller.endGame),
          ),
        ],
      ),
    );
  }
}

class _GameOverPanel extends StatelessWidget {
  const _GameOverPanel({
    required this.controller,
    required this.onPlayAgain,
    required this.onHome,
    required this.shareKey,
  });
  final GameController controller;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;
  final GlobalKey shareKey;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final app = AppScope.of(context);
    final s = controller.state;
    final r = controller.endResult;
    final daily = s.mode == GameMode.daily;
    final record = r?.newRecord ?? false;
    // The classic record of this game's word language (karar 30). A previewed
    // result leaves the profile alone, so until the game is recorded this is
    // still the record to beat.
    final best = app.profile.bestScoreFor(s.language);

    // Only what this game earned, at most two short lines.
    final earned = <String>[
      for (final rw in r?.rewards ?? const <Reward>[])
        switch (rw) {
          LevelUpReward(:final level, :final reward) => levelUpText(l, level, reward),
          AchievementReward(:final achievement) => l.achievementUnlocked(achievementName(l, achievement)),
          WeeklyReward() => l.weeklyDone,
          MissionReward(:final mission) =>
            '${l.missionCompleted}: ${missionText(l, mission, language: AppScope.read(context).wordLanguage)}',
          StreakBadgeReward(:final days) => l.streakBadge(days),
        },
      if (r != null && r.newWords > 0) l.newWordsAdded(r.newWords),
    ];

    final title = daily ? l.dailyComplete : (record ? l.newRecord : l.gameOver);
    final badge = (r?.rewards ?? const <Reward>[]).whereType<StreakBadgeReward>().lastOrNull;
    // The closest goal, once: the "next goal" line and Devam Et's hint both
    // name it.
    final goal = !daily && r != null
        ? NextGoal.pick(score: s.score, best: best, missions: r.missionsAfter, totalXp: r.totalXpAfter)
        : null;
    final continueOffered = controller.canContinue && app.rewardOffersVisible;
    // Near a record with no Devam Et to offer and at most one power-up left:
    // a quiet way to the packs for the next run (_NextRunPacks). Not once
    // the player is leaving (the result is recorded then, Devam Et gone).
    final packsNext =
        goal is RecordGoal &&
        !continueOffered &&
        !controller.endRecorded &&
        PowerupType.values.fold(0, (n, t) => n + s.powerup(t)) <= 1 &&
        app.services.purchases.supported &&
        app.products.isNotEmpty &&
        PackRow.hasPacks(app);
    return _Sheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (badge != null) ...[Center(child: _BadgeReveal(days: badge.days)), const SizedBox(height: Space.s2)],
          Text(
            upperUi(context, title),
            textAlign: TextAlign.center,
            style: context.text.bodySmall!.copyWith(
              letterSpacing: 1.6,
              fontWeight: FontWeight.w800,
              color: record ? p.accent : p.inkMuted,
            ),
          ),
          const SizedBox(height: Space.s2),
          if (daily && r?.dailyResult != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: RepaintBoundary(
                key: shareKey,
                child: DailyShareCard(day: controller.dailyDay!, result: r!.dailyResult!),
              ),
            )
          else ...[
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: s.score.toDouble()),
              duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Text(
                '${v.round()}',
                textAlign: TextAlign.center,
                style: TypeScale.display.copyWith(color: p.ink, fontSize: 64, fontFamily: appFontFamily, height: 1),
              ),
            ),
            if (!record) ...[
              const SizedBox(height: Space.s1),
              Text(l.bestChip(math.max(best, s.score)), textAlign: TextAlign.center, style: context.text.bodySmall),
            ] else if (controller.runBest > 0) ...[
              // The record it beat, and by how much (1.2).
              const SizedBox(height: Space.s1),
              Text(
                l.previousBest(controller.runBest, s.score - controller.runBest),
                textAlign: TextAlign.center,
                style: context.text.bodySmall,
              ),
            ],
          ],
          const SizedBox(height: Space.s5),
          Container(
            padding: const EdgeInsets.symmetric(vertical: Space.s3),
            decoration: BoxDecoration(
              border: Border.symmetric(horizontal: BorderSide(color: p.divider)),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _Mini(label: l.wordsBuilt, value: '${s.wordCount}'),
                  VerticalDivider(color: p.divider, width: 1),
                  _Mini(label: l.bestWord, value: s.bestWord.isEmpty ? l.dash : s.bestWord),
                  VerticalDivider(color: p.divider, width: 1),
                  _Mini(
                    label: controller.xpBonus > 0 ? l.xpDoubledLabel : 'XP',
                    value: '+${(r?.xpGained ?? 0) + controller.xpBonus}',
                    action: controller.canDoubleXp && app.rewardOffersVisible
                        ? _XpDoubleButton(onTap: controller.rewardBusy ? null : controller.doubleXp)
                        : null,
                  ),
                ],
              ),
            ),
          ),
          if (earned.isNotEmpty) ...[
            const SizedBox(height: Space.s3),
            // One line fewer on short screens keeps the buttons in view.
            for (final line in earned.take(MediaQuery.sizeOf(context).height < 700 ? 2 : 3))
              Padding(
                padding: const EdgeInsets.only(top: Space.s1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppIcon(AppIconName.check, size: 15, color: p.accent),
                    const SizedBox(width: Space.s2),
                    Flexible(
                      child: Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall!.copyWith(color: p.ink),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (goal != null) ...[const SizedBox(height: Space.s4), _NextGoalRow(goal)],
          const SizedBox(height: Space.s5),
          if (daily) ...[
            if (r?.dailyResult != null)
              PrimaryButton(
                label: l.share,
                icon: AppIconName.share,
                onPressed: () => Sharing.shareDaily(context, shareKey, controller.dailyDay!, r!.dailyResult!),
              ),
            const SizedBox(height: Space.s2),
            Center(
              child: _LinkButton(icon: AppIconName.home, label: l.mainMenu, onTap: onHome),
            ),
          ] else ...[
            PrimaryButton(label: l.playAgain, onPressed: onPlayAgain),
            if (continueOffered) ...[
              const SizedBox(height: Space.s2),
              _ContinueButton(
                title: l.continueFree,
                // What it is worth right now: the record within reach, or
                // the mission it could still finish.
                subtitle: switch (goal) {
                  RecordGoal(:final pointsLeft) => l.continueNearRecord(pointsLeft),
                  MissionGoal(:final mission) =>
                    '${l.nextGoalMission(missionText(l, mission, language: AppScope.read(context).wordLanguage))}'
                        ' · ${l.continueClears}',
                  _ => l.continueHint,
                },
                onTap: controller.rewardBusy ? null : controller.continueGame,
              ),
            ],
            const SizedBox(height: Space.s3),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LinkButton(icon: AppIconName.home, label: l.mainMenu, onTap: onHome),
                const SizedBox(width: Space.s6),
                _LinkButton(
                  icon: AppIconName.share,
                  label: l.share,
                  onTap: () => Sharing.shareScore(context, s.score, s.wordCount),
                ),
              ],
            ),
            _NextRunPacks(key: const ValueKey('nextRunPacks'), controller: controller, eligible: packsNext),
          ],
        ],
      ),
    );
  }
}

/// After a near-record loss with no Devam Et to offer and at most one
/// power-up left ([eligible]): one quiet link to the packs for the next run,
/// at most once an Istanbul day (karar 34). Once shown it stays for this
/// game-over sheet; the day is saved then. Only its tap opens anything: the
/// refill sheet with the packs. A finished game takes no grants, so what is
/// bought there waits in the inventory for the next game.
class _NextRunPacks extends StatefulWidget {
  const _NextRunPacks({super.key, required this.controller, required this.eligible});
  final GameController controller;
  final bool eligible;

  @override
  State<_NextRunPacks> createState() => _NextRunPacksState();
}

class _NextRunPacksState extends State<_NextRunPacks> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!_shown) {
      final day = app.today.toString();
      if (!widget.eligible || app.profile.packOfferDay == day) return const SizedBox.shrink();
      _shown = true;
      app.profile.packOfferDay = day;
      // Saving tells listeners: after this frame, never during a build.
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(app.saveProfile()));
    }
    return Padding(
      padding: const EdgeInsets.only(top: Space.s1),
      child: Center(
        child: _LinkButton(
          icon: AppIconName.store,
          label: L10n.of(context).nextRunPacks,
          wraps: true,
          onTap: () => unawaited(showRefillSheet(context, controller: widget.controller, entry: 'near_record')),
        ),
      ),
    );
  }
}

/// A freshly earned streak medal: pops in over a rendered sparkle burst.
class _BadgeReveal extends StatelessWidget {
  const _BadgeReveal({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    final asset = AssetPaths.streakBadge(days);
    if (!AssetIndex.has(asset)) return const SizedBox.shrink();
    return Semantics(
      label: L10n.of(context).streakBadge(days),
      child: SizedBox(
        width: 104,
        height: 104,
        child: OverflowBox(
          maxWidth: 220,
          maxHeight: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (SpriteAnim.available(AssetPaths.fxSparkle)) const SpriteAnim(AssetPaths.fxSparkle, size: 220),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 650),
                curve: Curves.easeOutBack,
                builder: (_, t, child) => Transform.rotate(
                  angle: (1 - t) * -0.5,
                  child: Transform.scale(scale: t, child: child),
                ),
                child: Image.asset(asset, width: 96, height: 96, filterQuality: FilterQuality.medium),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line that points at the closest goal (record, mission or level), so
/// "play again" has a reason attached.
class _NextGoalRow extends StatelessWidget {
  const _NextGoalRow(this.goal);
  final NextGoal goal;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final (icon, text) = switch (goal) {
      RecordGoal(:final pointsLeft) => (AppIconName.crown, l.nextGoalRecord(pointsLeft)),
      MissionGoal(:final mission) => (
        AppIconName.missions,
        l.nextGoalMission(missionText(l, mission, language: AppScope.read(context).wordLanguage)),
      ),
      LevelGoal(:final nextLevel, :final xpLeft) => (AppIconName.star, l.nextGoalLevel(nextLevel, xpLeft)),
    };
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(icon, size: 15, color: p.accent),
              const SizedBox(width: Space.s2),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall!.copyWith(color: p.ink, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s2),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.pill),
            child: SizedBox(
              height: 6,
              child: Stack(
                children: [
                  Container(color: p.surfaceAlt),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: goal.fraction.clamp(0.0, 1.0)),
                    duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, f, _) => FractionallySizedBox(
                      widthFactor: f,
                      child: Container(color: p.accent),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opt-in "2× XP" under the XP figure (karar 34): the accent pill names the
/// reward and the badge under it says what comes with it. Only this control
/// starts the ad; the figure above it is plain text. [onTap] null: a reward
/// call is running, the control is dimmed.
class _XpDoubleButton extends StatelessWidget {
  const _XpDoubleButton({required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final app = AppScope.of(context);
    final tap = onTap;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: rewardSemantics(l, app, l.doubleXpA11y),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap == null
            ? null
            : () {
                tapFeedback(context);
                tap();
              },
        child: AnimatedOpacity(
          duration: Motion.pick,
          opacity: tap == null ? 0.45 : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: Space.touch, minHeight: Space.touch),
            child: Padding(
              // Clear of the cell dividers, even for the widest badge (WERBUNG).
              padding: const EdgeInsets.symmetric(horizontal: Space.s1),
              // Pill and badge share one width, so they read as one control.
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s1),
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: Space.s2 + 2, vertical: 5),
                        decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(Radii.pill)),
                        child: Text(
                          l.doubleXp,
                          maxLines: 1,
                          style: context.text.labelSmall!.copyWith(
                            color: p.onAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    rewardTag(app, compact: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value, this.action});
  final String label;
  final String value;

  /// Optional small control shown instead of the label. It is the only
  /// tappable part: the value never starts anything.
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: context.text.headlineSmall!.copyWith(fontSize: 19),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          action ?? Text(label, style: context.text.bodySmall!.copyWith(fontSize: 12), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Outlined two-line rewarded button: the reward with its badge, and a small
/// explanation under it. [onTap] null: a reward call is running, the button
/// is dimmed.
class _ContinueButton extends StatelessWidget {
  const _ContinueButton({required this.title, required this.subtitle, required this.onTap});
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final tap = onTap;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: '${rewardSemantics(l, app, title)}. $subtitle',
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: Motion.pick,
        opacity: tap == null ? 0.45 : 1,
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.lg),
            side: BorderSide(color: p.divider, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.lg),
            onTap: tap == null
                ? null
                : () {
                    tapFeedback(context);
                    tap();
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s3),
              child: Column(
                children: [
                  LabelWithTag(
                    label: Text(title, textAlign: TextAlign.center, style: context.text.labelLarge),
                    tag: rewardTag(app),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, textAlign: TextAlign.center, style: context.text.bodySmall!.copyWith(fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.icon, required this.label, required this.onTap, this.wraps = false});
  final AppIconName icon;
  final String label;
  final VoidCallback onTap;

  /// The label wraps onto more lines when space is short; only where the
  /// link is given a bounded width (not beside another link in a row).
  final bool wraps;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Text(
      label,
      textAlign: wraps ? TextAlign.center : null,
      style: context.text.labelLarge!.copyWith(color: p.inkMuted),
    );
    void tap() {
      tapFeedback(context);
      onTap();
    }

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      // Its own tap: the InkWell's is hidden with the children.
      onTap: tap,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 18, color: p.inkMuted),
              const SizedBox(width: Space.s2),
              if (wraps) Flexible(child: text) else text,
            ],
          ),
        ),
      ),
    );
  }
}
