import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/app_info.dart';
import '../../config/asset_paths.dart';
import '../../core/model/game_state.dart';
import '../../l10n/app_localizations.dart';
import '../../services/ads_service.dart';
import '../components/app_icon.dart';
import '../components/overlays.dart';
import '../components/packs.dart';
import '../components/reward_badges.dart';
import '../components/widgets.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Purchase page (spec 9/12): flat, calm, honest — no timers, no fake
/// discounts, no shadows. Prices come from the store, cached at launch and
/// fetched again on every visit; each pack says what one power-up costs in
/// it, and every purchase says how it went.
class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});
  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  /// Where purchases here come from (analytics).
  static const _entry = 'store';

  /// The free power-up's rewarded call is running.
  bool _earning = false;

  /// Restore is running.
  bool _restoring = false;

  /// A retry after "the store is not available" is running.
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    // Fresh prices for this visit; the ones fetched before show meanwhile.
    unawaited(AppScope.read(context).refreshProducts());
  }

  Future<void> _retry() async {
    final app = AppScope.read(context);
    setState(() => _retrying = true);
    await app.refreshProducts();
    if (mounted) setState(() => _retrying = false);
  }

  Future<void> _restore() async {
    setState(() => _restoring = true);
    await restoreWithFeedback(context);
    if (mounted) setState(() => _restoring = false);
  }

  Future<void> _earn() async {
    if (_earning) return;
    final app = AppScope.read(context);
    final l = L10n.of(context);
    final route = ModalRoute.of(context);
    bool here() => mounted && (route?.isCurrent ?? true);
    // Exactly the type the row named before the tap.
    final t = app.scarcestPowerup;
    setState(() => _earning = true);
    // An ad that loads after the player left the Shop stays unshown.
    final outcome = await app.claimFreePowerup(type: t, stillWanted: here);
    if (!mounted) return;
    setState(() => _earning = false);
    switch (outcome) {
      case RewardOutcome.rewarded:
        showGameToast(context, l.earnedPowerup(powerupName(l, t)), icon: AppIconName.gift);
      case RewardOutcome.unavailable:
        if (here()) showGameToast(context, l.rewardNotReady, icon: AppIconName.info);
      case RewardOutcome.closedEarly:
        break; // closing the ad early is silent
      case null:
        break; // nothing was asked for: today's are used up (the row says so)
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final p = context.palette;
    final supported = app.services.purchases.supported;
    final owned = app.profile.adsRemoved;
    final premiumPrice = app.priceOf(AppInfo.productRemoveAds);
    // Nothing to sell once a fetch has answered: one notice and a retry, no
    // buy buttons. A retry keeps the notice (its button waits) rather than
    // flashing the cards; the first fetch of a visit shows them, waiting.
    final unavailable = app.productsLoaded && app.products.isEmpty && (_retrying || !app.productsLoading);
    // A product the store has answered without is left out, not left
    // waiting.
    final settled = app.productsLoaded && !app.productsLoading;

    return AppScaffold(
      title: l.storeTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s4),
          _Inventory(powerups: app.profile.powerups),
          const SizedBox(height: Space.s5),

          if (!supported)
            _MobileOnlyNote(text: l.storeMobileOnly)
          else ...[
            // ---------------------------------------------- featured
            if (owned || (!unavailable && (premiumPrice != null || !settled)))
              _RemoveAdsCard(
                owned: owned,
                price: premiumPrice,
                busy: app.purchasing == AppInfo.productRemoveAds,
                onBuy: premiumPrice == null || app.purchasing != null
                    ? null
                    : () => unawaited(buyWithFeedback(context, AppInfo.productRemoveAds, entry: _entry)),
              ),

            // ---------------------------------------------- packs
            if (unavailable) ...[
              if (owned) const SizedBox(height: Space.s5),
              _StoreUnavailable(onRetry: _retrying ? null : _retry),
            ] else if (PackRow.hasPacks(app)) ...[
              SectionHeader(l.packsTitle),
              const PackRow(entry: _entry),
            ],
            const SizedBox(height: Space.s3),

            // ---------------------------------------------- free
            // Hidden, never failing, where ads are not allowed. Capped
            // for everyone; once today's are used up it says when more
            // come.
            if (app.rewardOffersVisible)
              _FreeRow(type: app.scarcestPowerup, left: app.freePowerupsLeft, busy: _earning, onTap: _earn),

            const SizedBox(height: Space.s5),
            Center(
              child: QuietButton(label: l.restorePurchases, busy: _restoring, onPressed: _restore),
            ),
          ],
          if (supported) ...[
            const SizedBox(height: Space.s1),
            Text(
              l.storeFootnote,
              textAlign: TextAlign.center,
              style: context.text.bodySmall!.copyWith(color: p.inkMuted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shown instead of the purchase cards where no store exists (web).
class _MobileOnlyNote extends StatelessWidget {
  const _MobileOnlyNote({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(Space.s5),
      decoration: _flat(p),
      child: Column(
        children: [
          ArtIcon(AppIconName.crown, size: 32, artScale: 1.5, color: PremiumColors.goldOnSurface(context)),
          const SizedBox(height: Space.s3),
          Text(text, textAlign: TextAlign.center, style: context.text.bodyLarge),
        ],
      ),
    );
  }
}

/// Flat surface with a hairline border (no shadow).
BoxDecoration _flat(Palette p, {Color? border, double width = 1, Color? color}) => BoxDecoration(
  color: color ?? p.surface,
  borderRadius: BorderRadius.circular(Radii.xl),
  border: Border.all(color: border ?? p.divider, width: width),
);

/// What the player has: each power-up's 3D artwork, its name, what it does
/// and how many. A count that changes (a purchase, a free one) pops in.
class _Inventory extends StatelessWidget {
  const _Inventory({required this.powerups});
  final Map<PowerupType, int> powerups;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final change = context.reduceMotion ? Duration.zero : Motion.settle;
    Widget row(PowerupType t) {
      final n = powerups[t] ?? 0;
      final name = powerupName(l, t);
      final what = powerupDescription(l, t);
      return Semantics(
        label: '${l.a11yPowerup(name, n)}. $what',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s3),
          child: Row(
            children: [
              PowerupArt(t, size: 44),
              const SizedBox(width: Space.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: context.text.labelLarge!.copyWith(fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(what, style: context.text.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: Space.s3),
              AnimatedSwitcher(
                duration: change,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(scale: Tween<double>(begin: 0.6, end: 1).animate(a), child: child),
                ),
                child: Text(
                  '$n',
                  key: ValueKey(n),
                  style: context.text.titleLarge!.copyWith(
                    fontSize: 24,
                    height: 1,
                    color: n == 0 ? p.inkMuted : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, Space.s1),
      decoration: _flat(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            upperUi(context, l.yourPowerups),
            style: context.text.bodySmall!.copyWith(
              letterSpacing: 1.4,
              fontWeight: FontWeight.w800,
              fontSize: 11,
              color: p.inkMuted,
            ),
          ),
          const SizedBox(height: Space.s1),
          for (final (i, t) in PowerupType.values.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: p.divider),
            row(t),
          ],
        ],
      ),
    );
  }
}

/// The Premium card: what it brings and a gold [BuyButton] with the store's
/// price, or, once owned, a thank-you. [onBuy] null: disabled (no price
/// yet, or another purchase is running); [busy]: this purchase is running.
class _RemoveAdsCard extends StatelessWidget {
  const _RemoveAdsCard({required this.owned, required this.price, required this.busy, required this.onBuy});
  final bool owned;
  final String? price;
  final bool busy;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    const white = Colors.white;
    Widget benefit(String text) => Padding(
      padding: const EdgeInsets.only(top: Space.s3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: AppIcon(AppIconName.check, size: 18, color: PremiumColors.gold),
          ),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Text(
              text,
              style: context.text.bodyLarge!.copyWith(fontSize: 15, color: white.withValues(alpha: 0.92)),
            ),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.xl),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [PremiumColors.navy, PremiumColors.navyDeep],
          ),
          borderRadius: BorderRadius.circular(Radii.xl),
          border: Border.all(color: PremiumColors.gold.withValues(alpha: 0.45)),
        ),
        child: Stack(
          children: [
            // Oversized watermark crown.
            Positioned(
              right: -28,
              top: -18,
              child: AppIcon(AppIconName.crown, size: 150, color: PremiumColors.gold.withValues(alpha: 0.06)),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const ArtIcon(AppIconName.crown, size: 22, artScale: 1.6, color: PremiumColors.gold),
                      const SizedBox(width: Space.s2),
                      Text(
                        upperUi(context, l.storePremium),
                        style: context.text.bodySmall!.copyWith(
                          color: PremiumColors.gold,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s3),
                  Text(
                    owned ? l.storeOwnedTitle : l.storeHeroTitle,
                    style: context.text.titleLarge!.copyWith(fontSize: 26, color: white, height: 1.15),
                  ),
                  const SizedBox(height: Space.s1),
                  Text(
                    owned ? l.storeOwnedSub : l.storeHeroSub,
                    style: context.text.bodyLarge!.copyWith(
                      fontSize: 14,
                      color: PremiumColors.goldSoft.withValues(alpha: 0.85),
                    ),
                  ),
                  if (!owned) ...[
                    const SizedBox(height: Space.s2),
                    benefit(l.storeBenefit1),
                    benefit(l.storeBenefit2),
                    benefit(l.storeBenefit3),
                    const SizedBox(height: Space.s5),
                    BuyButton(
                      label: l.buy,
                      price: price,
                      busy: busy,
                      color: PremiumColors.gold,
                      ink: PremiumColors.navyDeep,
                      onTap: onBuy,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The store has nothing to sell right now (offline, not set up): one calm
/// notice and a retry, with no buy button anywhere. [onRetry] null: a retry
/// is running.
class _StoreUnavailable extends StatelessWidget {
  const _StoreUnavailable({required this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(Space.s5),
      decoration: _flat(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: AppIcon(AppIconName.store, size: 32, color: p.inkMuted)),
          const SizedBox(height: Space.s3),
          Text(l.storeUnavailable, textAlign: TextAlign.center, style: context.text.bodyLarge),
          const SizedBox(height: Space.s4),
          SecondaryButton(label: l.retry, onPressed: onRetry),
        ],
      ),
    );
  }
}

/// The opt-in free power-up (karar 34), [left] of today's
/// [AdConfig.freePowerupsPerDay]. While some are left it names what the tap
/// gives ([type], with its artwork) and how many remain, and its CTA carries
/// the ad badge (Premium for owners); [busy] (the rewarded call is running)
/// dims it. With none left it turns quiet and neutral, with no CTA, no badge
/// and no tap, and says when more come; its text keeps the palette's muted
/// contrast instead of fading, as it may stay all day.
class _FreeRow extends StatelessWidget {
  const _FreeRow({required this.type, required this.left, required this.busy, required this.onTap});
  final PowerupType type;
  final int left;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final app = AppScope.of(context);
    final usedUp = left <= 0;
    final enabled = !usedUp && !busy;
    final c = powerupColor(context, PowerupType.hammer); // warm amber
    final subtitle = usedUp ? l.freeBackTomorrow : l.freeSubToday(powerupName(l, type), left);
    final label = '${l.freeTitle}. $subtitle';
    final change = context.reduceMotion ? Duration.zero : Motion.settle;
    Widget gift(Color color) => ArtIcon(AppIconName.gift, size: 30, artScale: 1.4, color: color);
    final art = usedUp
        ? Opacity(key: const ValueKey('usedUp'), opacity: 0.5, child: gift(p.inkMuted))
        : Image.asset(
            AssetPaths.powerupArtwork(powerupIcon(type)),
            key: ValueKey(type),
            width: 40,
            height: 40,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => gift(c),
          );
    void activate() {
      tapFeedback(context);
      onTap();
    }

    return Semantics(
      button: !usedUp,
      enabled: usedUp ? null : enabled,
      // Nothing is paid for once today's are used up: no ad, no badge.
      label: usedUp ? label : rewardSemantics(l, app, label),
      // The InkWell's own action is excluded with its semantics.
      onTap: enabled ? activate : null,
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: Motion.pick,
        opacity: busy ? 0.45 : 1,
        child: AnimatedContainer(
          duration: change,
          decoration: BoxDecoration(
            color: usedUp ? p.surface : c.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(Radii.xl),
            border: Border.all(color: usedUp ? p.divider : c.withValues(alpha: 0.35)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.xl),
              onTap: enabled ? activate : null,
              child: Padding(
                padding: const EdgeInsets.all(Space.s4),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 40,
                      child: AnimatedSwitcher(duration: change, child: art),
                    ),
                    const SizedBox(width: Space.s3),
                    Expanded(
                      // The CTA moves under the text when the two do not fit on
                      // one line (small phones, large text, long translations).
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: Space.s3,
                        runSpacing: Space.s2,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.freeTitle,
                                style: context.text.labelLarge!.copyWith(
                                  fontSize: 16,
                                  color: usedUp ? p.inkMuted : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(subtitle, style: context.text.bodySmall),
                            ],
                          ),
                          if (!usedUp)
                            Container(
                              padding: const EdgeInsets.fromLTRB(Space.s3, 6, Space.s2, 6),
                              decoration: BoxDecoration(
                                color: p.accent,
                                borderRadius: BorderRadius.circular(Radii.pill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    l.freeCtaNoAds,
                                    style: context.text.labelLarge!.copyWith(color: p.onAccent, fontSize: 13),
                                  ),
                                  const SizedBox(width: Space.s2),
                                  rewardTag(app, onAccent: true),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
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
