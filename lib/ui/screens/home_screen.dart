import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/asset_paths.dart';
import '../../l10n/app_localizations.dart';
import '../components/game_look.dart';
import '../components/app_icon.dart';
import '../../core/config/balance_config.dart';
import '../../progress/calendar.dart';
import '../../progress/levels.dart';
import '../components/hero.dart';
import '../components/overlays.dart';
import '../components/packs.dart';
import '../components/widgets.dart';
import '../game/tile_renderer.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'daily_gift_sheet.dart';
import 'daily_screen.dart';
import 'game_screen.dart';
import 'intro_screen.dart';
import 'missions_screen.dart';
import 'settings_screen.dart';
import 'store_screen.dart';
import 'tutorial_screen.dart';
import 'wordbook_stats_screens.dart';

/// Main menu (spec 9): one primary action, daily with streak, three
/// secondary destinations.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// The language the reminder was last planned in (null: not yet).
  Locale? _plannedIn;
  bool _introShown = false;

  /// Back in the app, maybe on a later day: the reminder is planned again,
  /// so it never announces a puzzle already solved or warns about a streak
  /// already safe.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _planReminder);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _planReminder() {
    if (!mounted) return;
    final app = AppScope.read(context);
    if (!app.ready) return;
    final l = L10n.of(context);
    _plannedIn = Localizations.localeOf(context);
    unawaited(
      app.rescheduleReminder(
        ReminderTexts(
          dailyTitle: l.notifDailyTitle,
          dailyBody: l.notifDailyBody,
          streakTitle: l.notifStreakTitle,
          streakBody: l.notifStreakBody,
          channelName: l.notifChannelName,
          channelDescription: l.notifChannelDesc,
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    // First launch: explain the goal before anything else.
    if (app.profileLoaded && !app.profile.introSeen && !_introShown) {
      _introShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).push(IntroScreen.route(firstRun: true));
      });
    }
    // Planned at launch, and again in the new language when it changes.
    if (app.ready && _plannedIn != Localizations.localeOf(context)) _planReminder();
    // A pack paid for earlier has just arrived (a payment approved later, a
    // purchase the app was closed during): said once, over whatever screen
    // is open, since Home stays under every other one.
    if (app.recoveredPacks > 0) {
      app.takeRecoveredPacks();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _packArrived();
      });
    }
    // Premium's welcome gift was given with no purchase or restore here to
    // say so (an owner's first launch of 1.2, a payment approved later):
    // said once, the same way.
    if (app.premiumWelcomePending) {
      app.takePremiumWelcome();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showPremiumWelcome(context, quiet: !(ModalRoute.isCurrentOf(context) ?? true));
      });
    }
    // After a Premium refund, consent waits until Home is in front again.
    if (ModalRoute.isCurrentOf(context) ?? true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (ModalRoute.isCurrentOf(context) ?? true)) app.homeInFront();
      });
    }
  }

  void _packArrived() {
    final l = L10n.of(context);
    // On Home the gift box opens and chimes, as for a pack bought here; over
    // a game or a sheet only the toast, so nothing large moves over a board.
    if (ModalRoute.isCurrentOf(context) ?? true) {
      AppScope.read(context).services.audio.play(SoundId.missionDone);
      openGiftFx(context);
    }
    showGameToast(context, l.purchaseRecovered, icon: AppIconName.gift);
  }

  Future<void> _push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Future<void> _play() async {
    final app = AppScope.read(context);
    if (!app.profile.tutorialDone) {
      await Navigator.of(context).push(TutorialScreen.route(thenPlay: true));
    } else {
      final s = app.savedClassic ?? app.newClassicGame();
      await Navigator.of(context).push(GameScreen.route(s));
    }
    if (mounted) setState(() {});
  }

  Future<void> _openDaily() async {
    await _push(const DailyScreen());
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final p = context.palette;
    final today = app.today;
    final streak = app.profile.streak.displayed(today);
    final level = Levels.fromTotalXp(app.profile.totalXp).level;
    // Records are kept per word language (karar 30): the chip shows the one
    // new games here play for.
    final best = app.profile.bestScoreFor(app.wordLanguage.code);

    final Widget actions;
    if (app.loadError != null) {
      actions = Column(
        children: [
          Text(l.loadError, style: context.text.bodyLarge),
          const SizedBox(height: Space.s3),
          SecondaryButton(label: l.retry, onPressed: () => app.loadData(DefaultAssetBundle.of(context))),
        ],
      );
    } else if (!app.ready) {
      actions = SizedBox(
        height: 164,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: p.accent)),
            const SizedBox(height: Space.s3),
            Text(l.loading, style: context.text.bodySmall),
          ],
        ),
      );
    } else {
      final saved = app.savedClassic;
      final daily = app.profile.dailyFor(today, app.wordLanguage.code);
      // A streak just lost can still be saved on the Daily screen today.
      final repairable = daily == null && app.rewardOffersVisible ? app.repairableStreak : 0;
      actions = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HeroButton(
            title: saved != null ? l.continueGame : l.play,
            subtitle: saved != null && saved.score > 0 ? l.playSubContinue(saved.score) : l.playSubNew,
            onTap: _play,
          ),
          const SizedBox(height: Space.s3),
          _DailyCard(
            day: today,
            subtitle: daily != null
                ? l.dailyDoneSub(daily.score)
                : (repairable > 0 ? l.streakRepairHome(repairable) : l.dailyReadySub),
            done: daily != null,
            streak: streak,
            atRisk: app.profile.streak.atRisk(today),
            onTap: _openDaily,
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: p.background,
      body: Stack(
        children: [
          const Positioned.fill(child: GameBackdrop()),
          const Positioned.fill(child: _HomeBackground()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s5),
                  // Spread over the height like a column with spacers; on a
                  // short phone with large text the logo gives way (_HomeLayout).
                  child: CustomMultiChildLayout(
                    delegate: _HomeLayout(),
                    children: [
                      LayoutId(
                        id: _HomePart.top,
                        child: Padding(
                          padding: const EdgeInsets.only(top: Space.s2),
                          child: Row(
                            children: [
                              _RoundIcon(
                                icon: AppIconName.stats,
                                label: l.stats,
                                onTap: () => _push(const StatsScreen()),
                              ),
                              const Spacer(),
                              _RoundIcon(
                                icon: AppIconName.info,
                                label: l.introHelp,
                                onTap: () => Navigator.of(context).push(IntroScreen.route()),
                              ),
                              const SizedBox(width: Space.s2),
                              _RoundIcon(
                                icon: AppIconName.store,
                                label: l.store,
                                onTap: () => _push(const StoreScreen()),
                              ),
                            ],
                          ),
                        ),
                      ),
                      LayoutId(
                        id: _HomePart.logo,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Logo(height: _HomeLayout.logo, animate: true),
                        ),
                      ),
                      LayoutId(
                        id: _HomePart.middle,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: Space.s4),
                            Text(
                              l.homeTagline,
                              textAlign: TextAlign.center,
                              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                              style: GameLook.display(18, color: GameLook.goldPale, letterSpacing: 0.3).copyWith(
                                shadows: const [Shadow(color: GameLook.ink, offset: Offset(0, 2), blurRadius: 2)],
                              ),
                            ),
                            const SizedBox(height: Space.s4),
                            if (app.profileLoaded)
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: Space.s2,
                                runSpacing: Space.s2,
                                children: [
                                  // Today's free gift, until it is opened.
                                  if (app.dailyGiftAvailable)
                                    Semantics(
                                      button: true,
                                      label: l.giftTitle,
                                      excludeSemantics: true,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          tapFeedback(context);
                                          showDailyGiftSheet(context);
                                        },
                                        // Padding widens the touch target to 44 pt without growing the chip.
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                                          child: InfoChip(icon: AppIconName.gift, text: l.giftChip, highlight: true),
                                        ),
                                      ),
                                    ),
                                  if (app.profile.adsRemoved) InfoChip(icon: AppIconName.crown, text: l.premiumTag),
                                  InfoChip(icon: AppIconName.missions, text: l.levelN(level)),
                                  if (streak > 0)
                                    InfoChip(
                                      icon: AppIconName.streak,
                                      text: l.dailyStreakChip(streak),
                                      highlight: app.profile.streak.atRisk(today),
                                    ),
                                  if (best > 0) InfoChip(icon: AppIconName.stats, text: l.bestChip(best)),
                                ],
                              ),
                          ],
                        ),
                      ),
                      LayoutId(
                        id: _HomePart.actions,
                        child: AnimatedSwitcher(
                          duration: Motion.screen,
                          child: KeyedSubtree(key: ValueKey(app.ready), child: actions),
                        ),
                      ),
                      LayoutId(
                        id: _HomePart.nav,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: Space.s3),
                          child: _BottomNav(
                            items: [
                              (AppIconName.book, l.wordbook, () => _push(const WordbookScreen())),
                              (AppIconName.missions, l.missions, () => _push(const MissionsScreen())),
                              (AppIconName.settings, l.settings, () => _push(const SettingsScreen())),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _HomePart { top, logo, middle, actions, nav }

/// Home's column, top to bottom: the top buttons, the logo, the tagline and
/// chips, the actions and the bottom bar. The height they leave is shared
/// out as spacers would: 3 parts over the logo, 3 over the actions, 2 over
/// the bottom bar. Where a short phone with large text leaves less than
/// [minSpare] (the chips on two or three rows, a two-line Daily card), the
/// logo gives height back first, down to [minLogo], so nothing is pushed
/// off the screen.
class _HomeLayout extends MultiChildLayoutDelegate {
  /// The logo's height where there is room.
  static const double logo = 112;
  static const double minLogo = 56;

  /// The least height left between the parts, all three gaps together.
  static const double minSpare = 3 * Space.s2;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(maxWidth: size.width);
    final top = layoutChild(_HomePart.top, loose);
    final middle = layoutChild(_HomePart.middle, loose);
    final actions = layoutChild(_HomePart.actions, loose);
    final nav = layoutChild(_HomePart.nav, loose);
    final rest = size.height - top.height - middle.height - actions.height - nav.height;
    final logoBox = layoutChild(
      _HomePart.logo,
      BoxConstraints(maxWidth: size.width, maxHeight: (rest - minSpare).clamp(minLogo, logo)),
    );
    final spare = math.max(0.0, rest - logoBox.height) / 8;
    var y = 0.0;
    void place(_HomePart id, Size s, double gapAfter) {
      positionChild(id, Offset((size.width - s.width) / 2, y));
      y += s.height + gapAfter;
    }

    place(_HomePart.top, top, 3 * spare);
    place(_HomePart.logo, logoBox, 0);
    place(_HomePart.middle, middle, 3 * spare);
    place(_HomePart.actions, actions, 2 * spare);
    place(_HomePart.nav, nav, 0);
  }

  @override
  bool shouldRelayout(_HomeLayout oldDelegate) => false;
}

/// Soft glow behind the logo + a few faint, tilted letter tiles near the
/// edges. Static: painted once.
class _HomeBackground extends StatelessWidget {
  const _HomeBackground();
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _BackgroundPainter(
          palette: p,
          dark: Theme.of(context).brightness == Brightness.dark,
          renderer: TileRenderer(
            palette: p,
            style: context.appTheme.tileStyle,
            scores: BalanceConfig.defaults.letterScores,
          ),
          accentRenderer: TileRenderer(
            palette: p.accentTiles,
            style: context.appTheme.tileStyle,
            scores: BalanceConfig.defaults.letterScores,
          ),
        ),
      ),
    );
  }
}

class _BackgroundPainter extends CustomPainter {
  _BackgroundPainter({required this.palette, required this.dark, required this.renderer, required this.accentRenderer});
  final Palette palette;
  final bool dark;
  final TileRenderer renderer;
  final TileRenderer accentRenderer;

  // (x, y) as fractions, size in px, rotation in radians, letter, accent?
  static const _tiles = <(double, double, double, double, String, bool)>[
    (0.08, 0.17, 44, -0.28, 'K', false),
    (0.90, 0.13, 36, 0.22, 'E', true),
    (0.93, 0.36, 30, -0.15, 'L', false),
    (0.06, 0.52, 34, 0.18, 'İ', true),
    (0.12, 0.86, 38, -0.20, 'E', false),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          palette.accent.withValues(alpha: dark ? 0.20 : 0.13),
          palette.accent.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(size.width / 2, size.height * 0.33), radius: size.width * 0.75));
    canvas.drawRect(Offset.zero & size, glow);
    for (final (x, y, s, r, letter, accent) in _tiles) {
      canvas.save();
      canvas.translate(size.width * x, size.height * y);
      canvas.rotate(r);
      (accent ? accentRenderer : renderer).draw(
        canvas,
        Rect.fromCenter(center: Offset.zero, width: s, height: s),
        letter: letter,
        opacity: 0.28,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BackgroundPainter old) => old.palette != palette || old.dark != dark;
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.label, required this.onTap});
  final AppIconName icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconBtn(icon: icon, label: label, onPressed: onTap, color: p.ink, plate: true);
  }
}

/// Daily puzzle card with a calendar-leaf date badge.
class _DailyCard extends StatelessWidget {
  const _DailyCard({
    required this.day,
    required this.subtitle,
    required this.done,
    required this.streak,
    required this.atRisk,
    required this.onTap,
  });
  final DayKey day;
  final String subtitle;
  final bool done;
  final int streak;
  final bool atRisk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    return Semantics(
      button: true,
      label: '${l.daily}. $subtitle',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: GiltPanel.decoration(radius: Radii.xl),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(Radii.xl),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.xl),
            onTap: () {
              tapFeedback(context);
              onTap();
            },
            child: Container(
              padding: const EdgeInsets.all(Space.s3),
              child: Row(
                children: [
                  CalendarLeaf(day: day),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // One line: with large text beside the streak chip a long
                        // name (Günlük Bulmaca) shrinks a little instead of wrapping.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l.daily,
                            maxLines: 1,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                            style: GameLook.display(21, color: p.ink),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(subtitle, style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  if (done)
                    AppIcon(AppIconName.check, size: 24, color: p.accent)
                  else if (streak > 0)
                    InfoChip(icon: AppIconName.streak, text: '$streak', highlight: atRisk)
                  else
                    Transform.flip(flipX: true, child: AppIcon(AppIconName.back, color: p.inkMuted, size: 20)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating bottom navigation panel.
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.items});
  final List<(AppIconName, String, VoidCallback)> items;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.s1),
      decoration: GiltPanel.decoration(radius: Radii.xl, fill: const Color(0xFF0B3F3A)),
      child: Row(
        children: [
          for (final (icon, label, onTap) in items)
            Expanded(
              child: Semantics(
                button: true,
                label: label,
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.lg),
                  onTap: () {
                    tapFeedback(context);
                    onTap();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s2),
                    child: Column(
                      children: [
                        AppIcon(icon, color: GameLook.goldPale, size: 26),
                        const SizedBox(height: 4),
                        // One line; long translations (Einstellungen) shrink a little.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                            style: GameLook.display(14, color: p.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
