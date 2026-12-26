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
/// moment, so the way out is right here, one tap away (1.3, after Passenger
/// Pop's "one more chance"). One clear order, top to bottom:
///
/// - A red ribbon says what happened; one line says what is at stake.
/// - The rescue: Yenile, the surest way out, on a parchment card.
/// - One main button: use it (owned), or "+1" with the ad medal (an opt-in
///   ad on that tap only; at once with Premium's crown), used as soon as it
///   is given. Under it, one pack with its price.
/// - The other two power-ups as small pills; an empty one opens the refill
///   sheet, as its slot does.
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
    // Fresh prices for the pack; the ones fetched before show meanwhile.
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

  /// The pack the panel offers: the small one (the easier yes in a hard
  /// moment), or the large one when only that is on sale.
  static String? _packOf(AppModel app) {
    for (final id in const [AppInfo.productPowerupsSmall, AppInfo.productPowerupsLarge]) {
      if (PackRow.offered(app, id)) return id;
    }
    return null;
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

  /// The other power-ups' pills: one owned is used; an empty one is given
  /// at once to a Premium owner with free ones left, or opens the refill
  /// sheet (the controller asks the screen, as for an empty slot).
  VoidCallback? _otherTap(AppModel app, PowerupType t) {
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
    final pack = heroCount == 0 && app.services.purchases.supported ? _packOf(app) : null;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RibbonBanner(l.stuckTitle, size: 28),
        const SizedBox(height: Space.s2),
        _Stake(stake),
        const SizedBox(height: Space.s5),
        _HeroCard(type: hero, name: heroName, description: powerupDescription(l, hero)),
        const SizedBox(height: Space.s5),
        if (heroCount > 0)
          GlossyButton(
            minHeight: 64,
            radius: 22,
            shine: true,
            semanticsLabel: '${l.stuckUse(heroName)}. ${l.a11yPowerup(heroName, heroCount)}',
            onTap: () => c.tapPowerup(hero),
            child: _ButtonWords(type: hero, text: l.stuckUse(heroName)),
          )
        else if (free)
          _FreeButton(
            type: hero,
            left: app.freePowerupsLeft,
            busy: _claiming,
            onTap: app.purchasing != null ? null : () => unawaited(_claim(hero)),
          ),
        if (pack != null) ...[
          SizedBox(height: free ? Space.s3 : 0),
          _PackButton(id: pack, host: widget.host, enabled: !_claiming),
        ],
        const SizedBox(height: Space.s5),
        Row(
          children: [
            for (final (i, t) in others.indexed) ...[
              if (i > 0) const SizedBox(width: Space.s3),
              Expanded(
                child: _OtherPill(
                  type: t,
                  count: s.powerup(t),
                  premiumFree: s.powerup(t) == 0 && app.profile.adsRemoved && app.freePowerupOffered(inGame: true),
                  onTap: _claiming ? null : _otherTap(app, t),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: Space.s3),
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
                  filter: ImageFilter.blur(sigmaX: 8 * t, sigmaY: 8 * t),
                  child: ColoredBox(color: GameLook.emeraldDeep.withValues(alpha: 0.82 * t)),
                ),
              ),
            ),
            Opacity(
              opacity: t,
              child: Transform.scale(scale: context.reduceMotion ? 1 : 0.96 + 0.04 * t, child: child),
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
                    constraints: const BoxConstraints(maxWidth: 400),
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

/// What ending now would cost, in one quiet gold line with a flame.
class _Stake extends StatelessWidget {
  const _Stake(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const AppIcon(AppIconName.streak, size: 18, color: Color(0xFFFF9F43)),
      const SizedBox(width: Space.s2),
      Flexible(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GameLook.display(17, color: GameLook.goldPale),
        ),
      ),
    ],
  );
}

/// The rescue: the power-up's 3D art on a gilt parchment card, its name and
/// what it does.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.type, required this.name, required this.description});
  final PowerupType type;
  final String name;
  final String description;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: 120,
      height: 120,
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
          BoxShadow(color: Color(0x66000000), offset: Offset(0, 10), blurRadius: 18),
        ],
      ),
      alignment: Alignment.center,
      child: PowerupArt(type, size: 84),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (context.reduceMotion)
          card
        else
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.8, end: 1),
            duration: const Duration(milliseconds: 480),
            curve: Curves.easeOutBack,
            builder: (_, k, child) => Transform.scale(scale: k, child: child),
            child: card,
          ),
        const SizedBox(height: Space.s4),
        OutlinedText(name, size: 26),
        const SizedBox(height: 2),
        Text(
          description,
          textAlign: TextAlign.center,
          style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.8)),
        ),
      ],
    );
  }
}

/// A main button's words: the power-up's art and an outlined label, and
/// what follows the label ([trailing], e.g. the ad medal).
class _ButtonWords extends StatelessWidget {
  const _ButtonWords({required this.type, required this.text, this.trailing});
  final PowerupType type;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      PowerupArt(type, size: 32),
      const SizedBox(width: Space.s2),
      Flexible(
        child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(text, size: 24)),
      ),
      if (trailing != null) ...[const SizedBox(width: Space.s2), trailing!],
    ],
  );
}

/// "+1 Yenile" with the ad medal: a red glossy button that starts an opt-in
/// ad on its own tap (gold, with the crown and no ad, for a Premium owner),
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
      minHeight: 68,
      radius: 22,
      shine: !busy,
      semanticsLabel: '${rewardSemantics(l, app, title)}. ${l.refillFreeLeft(left)}',
      onTap: busy ? null : onTap,
      child: busy
          ? const SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ButtonWords(
                  type: type,
                  text: title,
                  trailing: rewardTag(app, ink: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  l.refillFreeLeft(left),
                  style: context.text.bodySmall!.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
    );
  }
}

/// One pack, plainly: the three power-ups, how many in all, and the store's
/// price, on a teal glossy button.
class _PackButton extends StatelessWidget {
  const _PackButton({required this.id, required this.host, required this.enabled});
  final String id;
  final BuildContext host;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final product = app.productFor(id);
    final each = AppInfo.packEach(id)!;
    final total = each * PowerupType.values.length;
    final name = id == AppInfo.productPowerupsLarge ? l.packLargeShort : l.packSmallShort;
    final price = product?.price;
    return GlossyButton(
      face: GameLook.teal,
      lip: GameLook.tealLip,
      radius: 20,
      minHeight: 56,
      padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
      semanticsLabel: [name, l.packEachShort(each), ?price].join(', '),
      onTap: !enabled || product == null || app.purchasing != null
          ? null
          : () => unawaited(buyWithFeedback(host, id, entry: 'stuck_panel')),
      child: app.purchasing == id
          ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final t in PowerupType.values) PowerupArt(t, size: 22),
                const SizedBox(width: Space.s2),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: OutlinedText('${l.packTotal(total)} · ${price ?? '…'}', size: 19),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Another power-up as a quiet pill: its art, name and how many are left
/// ("+" when the refill sheet can bring more, the crown's "+1" for a
/// Premium owner).
class _OtherPill extends StatelessWidget {
  const _OtherPill({required this.type, required this.count, required this.premiumFree, required this.onTap});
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
    final (mark, markColor) = count > 0
        ? ('×$count', GameLook.goldPale)
        : onTap != null
        ? (premiumFree ? '+1' : '+', const Color(0xFF8BE0A4))
        : ('0', Colors.white54);
    void tap() {
      tapFeedback(context);
      onTap!();
    }

    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap == null ? null : tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null ? null : tap,
        child: AnimatedOpacity(
          duration: Motion.pick,
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: Space.s3),
            decoration: BoxDecoration(
              color: const Color(0x4D000000),
              borderRadius: BorderRadius.circular(Radii.pill),
              border: Border.all(color: GameLook.gold.withValues(alpha: 0.45), width: 1.4),
            ),
            child: Row(
              children: [
                PowerupArt(type, size: 30),
                const SizedBox(width: Space.s2),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(name, style: GameLook.display(16)),
                  ),
                ),
                const SizedBox(width: Space.s1),
                Text(mark, style: GameLook.display(15, color: markColor)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
