import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/app_info.dart';
import '../../config/asset_paths.dart';
import '../../core/core.dart';
import '../../l10n/app_localizations.dart';
import '../../services/ads_service.dart';
import '../../services/analytics.dart';
import '../components/app_icon.dart';
import '../components/game_look.dart';
import '../components/overlays.dart';
import '../components/packs.dart';
import '../components/reward_badges.dart';
import '../components/widgets.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'game_controller.dart';
import 'refill_sheet.dart';

/// No piece fits, but a power-up can help (spec 14): the game's hardest
/// moment, so everything that can save the run is right here, one tap
/// away (1.3, after Passenger Pop's "one more chance").
///
/// - A red ribbon says what happened; a pill says what is at stake (the
///   record within reach, or the new record the run is carrying).
/// - The rescue: Yenile, the surest way out, large on golden rays. One the
///   player has is used with one tap. With none left, "+1 Yenile" with the
///   ad badge starts an opt-in ad on that tap only (at once with Premium's
///   crown) and uses the power-up it gives; the two packs sit under it.
/// - "or" the other two power-ups, used from here; an empty one opens the
///   refill sheet, as its slot does.
/// - "Oyunu bitir" ends the game; nothing here ever opens by itself.
class StuckPanel extends StatefulWidget {
  const StuckPanel({super.key, required this.controller, required this.host});
  final GameController controller;

  /// The game screen, which outlives this panel: purchases and grants are
  /// told there.
  final BuildContext host;

  @override
  State<StuckPanel> createState() => _StuckPanelState();
}

class _StuckPanelState extends State<StuckPanel> {
  /// A free power-up's call is running (its ad, for a free player).
  bool _claiming = false;

  GameController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    // Fresh prices for the packs; the ones fetched before show meanwhile.
    if (app.services.purchases.supported) unawaited(app.refreshProducts());
    final hero = _heroOf(app, c.state);
    if (c.state.powerup(hero) == 0) {
      app.services.analytics.log(AnalyticsEvent.offerOpened, {'entry': 'stuck_panel', 'type': hero.name});
    }
  }

  /// The power-up the panel puts first: Yenile, the surest rescue, unless
  /// there is no way to it here (none left and nothing on offer) while
  /// another is still owned.
  static PowerupType _heroOf(AppModel app, GameState s) {
    const order = [PowerupType.refresh, PowerupType.hammer, PowerupType.joker];
    if (s.powerup(PowerupType.refresh) > 0 || refillOffered(app, type: PowerupType.refresh)) {
      return PowerupType.refresh;
    }
    return order.firstWhere((t) => s.powerup(t) > 0, orElse: () => PowerupType.refresh);
  }

  void _toast(String text, AppIconName icon) {
    if (widget.host.mounted) showGameToast(widget.host, text, icon: icon);
  }

  /// One of today's free power-ups of type [t]: an opt-in ad for a free
  /// player, started by this tap only; at once for Premium owners. Once
  /// given it is used right away, the reason the player asked for it.
  Future<void> _claim(PowerupType t) async {
    if (_claiming) return;
    final app = AppScope.read(context);
    final l = L10n.of(context);
    setState(() => _claiming = true);
    final outcome = await app.claimFreePowerup(
      type: t,
      inGame: true,
      stillWanted: () => mounted && c.phase == UiPhase.stuck,
    );
    if (mounted) setState(() => _claiming = false);
    switch (outcome) {
      case RewardOutcome.rewarded:
        _toast(l.earnedPowerup(powerupName(l, t)), AppIconName.gift);
        if (c.phase == UiPhase.stuck && c.state.powerup(t) > 0) c.tapPowerup(t);
      case RewardOutcome.unavailable:
        if (mounted && c.phase == UiPhase.stuck) _toast(l.rewardNotReady, AppIconName.info);
      case RewardOutcome.closedEarly:
      case null:
        break; // closing the ad early is silent; the button stays for another try
    }
  }

  /// The other power-ups' tiles: one owned is used; an empty one is given
  /// at once to a Premium owner with free ones left, or opens the refill
  /// sheet (the controller asks the screen, as for an empty slot).
  VoidCallback? _tileTap(AppModel app, PowerupType t) {
    if (c.state.powerup(t) > 0) return () => c.tapPowerup(t);
    if (app.profile.adsRemoved && app.freePowerupOffered(inGame: true)) return () => unawaited(_claim(t));
    if (refillOffered(app, type: t)) return () => c.tapPowerup(t);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final s = c.state;
    final hero = _heroOf(app, s);
    final heroName = powerupName(l, hero);
    final heroCount = s.powerup(hero);
    final others = [
      for (final t in const [PowerupType.hammer, PowerupType.joker, PowerupType.refresh])
        if (t != hero) t,
    ];

    final best = app.profile.bestScoreFor(s.language);
    final stake = best <= 0
        ? l.stuckStakeScore(s.score)
        : s.score < best
        ? l.nextGoalRecord(best - s.score)
        : l.stuckStakeNew(s.score);

    final free = heroCount == 0 && app.freePowerupOffered(inGame: true);
    final packs = heroCount == 0 && app.services.purchases.supported && PackRow.hasPacks(app);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RibbonBanner(l.stuckTitle, size: 30),
        const SizedBox(height: Space.s2),
        _StakePill(stake),
        const SizedBox(height: Space.s3),
        _HeroCard(type: hero, count: heroCount, name: heroName, description: powerupDescription(l, hero)),
        if (best > 0 && s.score < best) ...[const SizedBox(height: Space.s3), _RecordBar(score: s.score, best: best)],
        const SizedBox(height: Space.s4),
        if (heroCount > 0)
          GlossyButton(
            minHeight: 66,
            radius: 22,
            shine: true,
            semanticsLabel: '${l.stuckUse(heroName)}. ${l.a11yPowerup(heroName, heroCount)}',
            onTap: () => c.tapPowerup(hero),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PowerupArt(hero, size: 34),
                const SizedBox(width: Space.s2),
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(l.stuckUse(heroName), size: 24)),
                ),
                const SizedBox(width: Space.s2),
                CountBadge('×$heroCount', color: GameLook.ink.withValues(alpha: 0.55), size: 30),
              ],
            ),
          )
        else if (free)
          _FreeButton(
            type: hero,
            left: app.freePowerupsLeft,
            busy: _claiming,
            onTap: app.purchasing != null ? null : () => unawaited(_claim(hero)),
          ),
        if (packs) ...[SizedBox(height: free ? Space.s3 : 0), _PackStrip(host: widget.host, enabled: !_claiming)],
        const SizedBox(height: Space.s4),
        _OrDivider(l.stuckOr),
        const SizedBox(height: Space.s3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, t) in others.indexed) ...[
              if (i > 0) const SizedBox(width: Space.s3),
              Expanded(
                child: _PowerupTile(
                  type: t,
                  count: s.powerup(t),
                  premiumFree: s.powerup(t) == 0 && app.profile.adsRemoved && app.freePowerupOffered(inGame: true),
                  onTap: _claiming ? null : _tileTap(app, t),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: Space.s2),
        QuietButton(label: l.endGame, onPressed: c.endGame),
      ],
    );

    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: context.reduceMotion ? Duration.zero : Motion.screen,
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Stack(
          children: [
            Positioned.fill(
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6 * t, sigmaY: 6 * t),
                  child: ColoredBox(color: GameLook.emeraldDeep.withValues(alpha: 0.74 * t)),
                ),
              ),
            ),
            Opacity(
              opacity: t,
              child: Transform.scale(scale: context.reduceMotion ? 1 : 0.94 + 0.06 * t, child: child),
            ),
          ],
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s5, vertical: Space.s4),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What ending now would cost: a dark capsule with a flame and gold rim.
class _StakePill extends StatelessWidget {
  const _StakePill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
    decoration: BoxDecoration(
      color: const Color(0x80000000),
      borderRadius: BorderRadius.circular(Radii.pill),
      border: Border.all(color: GameLook.gold.withValues(alpha: 0.75), width: 1.6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIcon(AppIconName.streak, size: 18, color: Color(0xFFFF9F43)),
        const SizedBox(width: Space.s2),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: GameLook.display(16, color: GameLook.goldPale),
          ),
        ),
      ],
    ),
  );
}

/// The rescue, large: the power-up's 3D art on a gilt parchment card over
/// slowly turning rays, how many are left, its name and what it does.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.type, required this.count, required this.name, required this.description});
  final PowerupType type;
  final int count;
  final String name;
  final String description;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: 132,
      height: 132,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GameLook.parchment, GameLook.parchmentDeep],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: GameLook.gold, width: 3),
        boxShadow: const [
          BoxShadow(color: GameLook.ink, spreadRadius: 2.4),
          BoxShadow(color: Color(0x80000000), offset: Offset(0, 10), blurRadius: 16),
        ],
      ),
      alignment: Alignment.center,
      child: PowerupArt(type, size: 92),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 320,
          height: 172,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              const Positioned.fill(child: SunburstRays()),
              context.reduceMotion
                  ? card
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.7, end: 1),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutBack,
                      builder: (_, k, child) => Transform.scale(scale: k, child: child),
                      child: card,
                    ),
              Positioned(
                right: 84,
                top: 10,
                child: CountBadge(
                  count > 0 ? '×$count' : '0',
                  color: count > 0 ? GameLook.red : const Color(0xFF3B4A47),
                  size: 34,
                ),
              ),
            ],
          ),
        ),
        OutlinedText(name, size: 26),
        const SizedBox(height: 2),
        Text(
          description,
          textAlign: TextAlign.center,
          style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.85)),
        ),
      ],
    );
  }
}

/// How close the record is: "Skor 33 / Rekor 45" over a gold bar.
class _RecordBar extends StatelessWidget {
  const _RecordBar({required this.score, required this.best});
  final int score;
  final int best;

  @override
  Widget build(BuildContext context) {
    final f = (score / best).clamp(0.04, 1.0);
    return Semantics(
      container: true,
      child: Column(
        children: [
          Text(L10n.of(context).stuckScoreLine(score, best), style: GameLook.display(14, color: GameLook.goldPale)),
          const SizedBox(height: Space.s1),
          ExcludeSemantics(
            child: Container(
              height: 16,
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: const Color(0x73000000),
                borderRadius: BorderRadius.circular(Radii.pill),
                border: Border.all(color: GameLook.ink, width: 1.6),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: f,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [GameLook.goldPale, GameLook.gold, GameLook.goldDeep],
                      ),
                      borderRadius: BorderRadius.circular(Radii.pill),
                    ),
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

/// "+1 Yenile" with its badge: a red glossy button that starts an opt-in ad
/// on its own tap (gold, with the crown and no ad, for a Premium owner),
/// and how many of today's free power-ups are [left].
class _FreeButton extends StatelessWidget {
  const _FreeButton({required this.type, required this.left, required this.busy, required this.onTap});
  final PowerupType type;
  final int left;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final owner = app.profile.adsRemoved;
    final title = l.earnedPowerup(powerupName(l, type));
    return GlossyButton(
      face: owner ? GameLook.gold : GameLook.red,
      lip: owner ? GameLook.goldDeep : GameLook.redLip,
      minHeight: 70,
      radius: 22,
      shine: !busy,
      semanticsLabel: '${rewardSemantics(l, app, title)}. ${l.refillFreeLeft(left)}',
      onTap: busy ? null : onTap,
      child: busy
          ? const SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PowerupArt(type, size: 30),
                    const SizedBox(width: Space.s2),
                    Flexible(
                      child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(title, size: 24)),
                    ),
                    const SizedBox(width: Space.s2),
                    rewardTag(app, ink: Colors.white),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  l.refillFreeLeft(left),
                  style: context.text.bodySmall!.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
    );
  }
}

/// The two packs as slim glossy buttons: the three power-ups, how many of
/// each, and the store's price; the large one tagged when it is truly the
/// better buy ([PackValue.largeIsBetter]).
class _PackStrip extends StatelessWidget {
  const _PackStrip({required this.host, required this.enabled});
  final BuildContext host;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final small = app.productFor(AppInfo.productPowerupsSmall);
    final large = app.productFor(AppInfo.productPowerupsLarge);
    final best = PackValue.largeIsBetter(small, large);
    Widget chip(String id) {
      final product = app.productFor(id);
      final isLarge = id == AppInfo.productPowerupsLarge;
      final each = AppInfo.packEach(id)!;
      final total = each * PowerupType.values.length;
      final name = isLarge ? l.packLargeShort : l.packSmallShort;
      final price = product?.price;
      final button = GlossyButton(
        face: isLarge ? GameLook.purple : GameLook.teal,
        lip: isLarge ? GameLook.purpleLip : GameLook.tealLip,
        radius: 18,
        minHeight: 62,
        padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: Space.s1),
        semanticsLabel: [name, l.packEachShort(each), ?price, if (isLarge && best) l.packBestValue].join(', '),
        onTap: !enabled || product == null || app.purchasing != null
            ? null
            : () => unawaited(buyWithFeedback(host, id, entry: 'stuck_panel')),
        child: app.purchasing == id
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (final t in PowerupType.values) PowerupArt(t, size: 20)],
                  ),
                  FittedBox(fit: BoxFit.scaleDown, child: OutlinedText('×$total  ${price ?? '…'}', size: 18)),
                ],
              ),
      );
      if (!(isLarge && best)) return button;
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          button,
          Positioned(
            top: -11,
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: 2),
                decoration: BoxDecoration(
                  color: GameLook.gold,
                  borderRadius: BorderRadius.circular(Radii.pill),
                  border: Border.all(color: GameLook.ink, width: 1.6),
                ),
                child: Text(
                  upperUi(context, l.packBestValue),
                  style: GameLook.display(11, color: GameLook.brownInk, letterSpacing: 0.8),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final ids = [
      for (final id in const [AppInfo.productPowerupsSmall, AppInfo.productPowerupsLarge])
        if (PackRow.offered(app, id)) id,
    ];
    return Padding(
      padding: EdgeInsets.only(top: best ? Space.s2 : 0),
      child: Row(
        children: [
          for (final (i, id) in ids.indexed) ...[if (i > 0) const SizedBox(width: Space.s3), Expanded(child: chip(id))],
        ],
      ),
    );
  }
}

/// A thin gold line with a word in the middle ("ya da").
class _OrDivider extends StatelessWidget {
  const _OrDivider(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1.4, color: GameLook.gold.withValues(alpha: 0.45)));
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s3),
          child: Text(
            upperUi(context, text),
            style: GameLook.display(13, color: GameLook.goldPale, letterSpacing: 1.2),
          ),
        ),
        line,
      ],
    );
  }
}

/// Another power-up, on a teal plate: its art, name and count badge (green
/// "+" when the store or a free one can refill it, the crown's "+1" for a
/// Premium owner).
class _PowerupTile extends StatelessWidget {
  const _PowerupTile({required this.type, required this.count, required this.premiumFree, required this.onTap});
  final PowerupType type;
  final int count;
  final bool premiumFree;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final name = powerupName(l, type);
    final desc = powerupDescription(l, type);
    final label = count > 0
        ? '${l.a11yPowerup(name, count)}. $desc'
        : premiumFree
        ? '${rewardSemantics(l, app, l.earnedPowerup(name))}. $desc'
        : '${l.a11yPowerupEmpty(name)} $desc';
    final badge = count > 0
        ? CountBadge('×$count', size: 28)
        : onTap != null
        ? CountBadge(premiumFree ? '+1' : '+', color: premiumFree ? PremiumColors.navy : GameLook.green, size: 28)
        : const CountBadge('0', color: Color(0xFF3B4A47), size: 28);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedOpacity(
          duration: Motion.pick,
          opacity: onTap == null ? 0.5 : 1,
          child: GlossyButton(
            face: const Color(0xFF1C7A71),
            lip: const Color(0xFF0B3D38),
            radius: 18,
            minHeight: 60,
            padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s1),
            semanticsLabel: label,
            onTap: onTap,
            child: Row(
              children: [
                Opacity(opacity: count > 0 ? 1 : 0.6, child: PowerupArt(type, size: 36)),
                const SizedBox(width: Space.s2),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: OutlinedText(name, size: 19),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(right: -6, top: -8, child: badge),
      ],
    );
  }
}
