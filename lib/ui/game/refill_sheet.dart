import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/app_info.dart';
import '../../config/asset_paths.dart';
import '../../core/core.dart';
import '../../l10n/app_localizations.dart';
import '../../services/ads_service.dart';
import '../../services/analytics.dart';
import '../components/game_look.dart';
import '../components/app_icon.dart';
import '../components/overlays.dart';
import '../components/packs.dart';
import '../components/reward_badges.dart';
import '../components/widgets.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'game_controller.dart';

// The in-game refill (karar 34): what a player who ran out of a power-up can
// do about it, right where they are. It opens only on their own tap on that
// power-up (its empty slot, or its row on the stuck panel), never by itself
// and never over a move. Everything on it is taken or bought in place and
// reaches the running game at once (AppModel.inventoryVersion): today's
// gift, one of today's free power-ups (an ad that starts only on that row's
// tap; at once for Premium owners), the two packs and Premium. No timers, no
// fake discounts.

/// Whether [showRefillSheet] has anything to offer for [type]: today's
/// gift, a free power-up or the store. Where it has nothing (the web build,
/// say), an empty power-up only says none are left.
bool refillOffered(AppModel app, {PowerupType? type}) =>
    app.dailyGiftAvailable ||
    (type != null && app.freePowerupOffered(inGame: true)) ||
    app.services.purchases.supported;

/// Opens the refill sheet over [controller]'s game for [type], the power-up
/// the player has none of; null asks for none in particular (packs for the
/// next run, once a game is over). [entry] says where it was opened
/// ('empty_slot', 'stuck'), for analytics and the purchase log. [context]
/// is the game screen's: it outlives the sheet, so whatever was taken or
/// bought is told over the game once the sheet has closed. Never during a
/// move ([GameController.inputLocked] while it resolves): only a tap opens
/// it.
Future<void> showRefillSheet(
  BuildContext context, {
  required GameController controller,
  PowerupType? type,
  required String entry,
}) async {
  if (controller.inputLocked && controller.phase != UiPhase.over) return;
  final app = AppScope.read(context);
  app.services.analytics.log(AnalyticsEvent.offerOpened, {'entry': entry, if (type != null) 'type': type.name});
  // Fresh prices for this offer; the ones fetched before show meanwhile.
  if (app.services.purchases.supported) unawaited(app.refreshProducts());
  await showGameSheet<void>(
    context,
    builder: (_) => _RefillSheet(host: context, type: type, entry: entry),
  );
}

class _RefillSheet extends StatefulWidget {
  const _RefillSheet({required this.host, required this.type, required this.entry});

  /// The game screen under the sheet: purchases and grants are told there.
  final BuildContext host;
  final PowerupType? type;
  final String entry;

  @override
  State<_RefillSheet> createState() => _RefillSheetState();
}

class _RefillSheetState extends State<_RefillSheet> {
  /// The free power-up's call is running (its ad, for a free player).
  bool _claiming = false;

  /// Closes the sheet once; a second call, or one after the player has
  /// closed it, does nothing.
  void _close() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).removeRoute(route);
    }
  }

  /// Told over the game, which outlives the sheet.
  void _toast(String text, AppIconName icon) {
    if (widget.host.mounted) showGameToast(widget.host, text, icon: icon);
  }

  /// Today's gift, opened right here: no second sheet and no offer to
  /// double it (an owner's box holds two already). Its power-up reaches the
  /// game at once. When it is the one this sheet is about, nothing is
  /// missing any more and the sheet closes; otherwise it stays open.
  void _openGift() {
    final app = AppScope.read(context);
    final l = L10n.of(context);
    final n = app.dailyGiftCount;
    final gift = app.openDailyGift();
    if (gift == null) return;
    app.services.audio.play(SoundId.missionDone);
    _toast(l.giftGot(n, powerupName(l, gift)), AppIconName.gift);
    if (gift == widget.type) _close();
  }

  /// One of today's free power-ups, of this sheet's type: an opt-in ad for
  /// a free player, started by this tap only; at once for Premium owners.
  /// Only a rewarded outcome grants it; an ad that could not open says so
  /// to a player still here; closing it early is silent.
  Future<void> _claim() async {
    final type = widget.type;
    if (type == null || _claiming) return;
    final app = AppScope.read(context);
    final l = L10n.of(context);
    final route = ModalRoute.of(context);
    bool here() => mounted && (route?.isCurrent ?? true);
    setState(() => _claiming = true);
    // An ad that loads after the sheet was closed stays unshown.
    final outcome = await app.claimFreePowerup(type: type, inGame: true, stillWanted: here);
    if (mounted) setState(() => _claiming = false);
    switch (outcome) {
      case RewardOutcome.rewarded:
        _toast(l.earnedPowerup(powerupName(l, type)), AppIconName.gift);
        _close();
      case RewardOutcome.unavailable:
        if (here()) _toast(l.rewardNotReady, AppIconName.info);
      case RewardOutcome.closedEarly:
        break; // closing the ad early is silent; the row stays for another try
      case null:
        break; // nothing was asked for: today's are used up (the row is gone)
    }
  }

  /// Premium, bought right here rather than in the Shop. The sheet closes
  /// as soon as it is bought, so Premium's own sheet opens over the game;
  /// its welcome gift reaches this game (AppModel.inventoryVersion).
  void _buyPremium() =>
      unawaited(buyWithFeedback(widget.host, AppInfo.productRemoveAds, entry: widget.entry, onBought: _close));

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final p = context.palette;
    final type = widget.type;
    final supported = app.services.purchases.supported;
    final owned = app.profile.adsRemoved;
    final buying = app.purchasing != null;
    final busy = _claiming || buying;
    final gift = app.dailyGiftAvailable;
    final free = type != null && app.freePowerupOffered(inGame: true);
    final premiumPrice = app.priceOf(AppInfo.productRemoveAds);
    // Left out once the store has answered without it, and once today's
    // free power-ups are used: its line is about those, and Premium adds
    // none.
    final premium =
        supported &&
        !owned &&
        app.freePowerupsLeft > 0 &&
        (premiumPrice != null || !app.productsLoaded || app.productsLoading);

    return AnimatedSize(
      duration: context.reduceMotion ? Duration.zero : Motion.settle,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(type: type),
          const SizedBox(height: Space.s5),
          if (gift) ...[
            PrimaryButton(
              label: l.refillGift(app.dailyGiftCount, powerupName(l, app.dailyGiftType)),
              icon: AppIconName.gift,
              onPressed: busy ? null : _openGift,
            ),
            const SizedBox(height: Space.s3),
          ],
          if (free) ...[
            _FreeRow(
              type: type,
              left: app.freePowerupsLeft,
              busy: _claiming,
              onTap: buying ? null : () => unawaited(_claim()),
            ),
            const SizedBox(height: Space.s3),
          ],
          if (supported) ...[
            if (PackRow.hasPacks(app))
              PackRow(
                entry: widget.entry,
                compact: true,
                enabled: !_claiming,
                feedbackContext: widget.host,
                onPurchased: _close,
              )
            else if (app.products.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s2),
                child: Text(
                  l.storeUnavailable,
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall!.copyWith(color: p.inkMuted),
                ),
              ),
            if (premium) ...[
              const SizedBox(height: Space.s3),
              RefillPremiumRow(
                price: premiumPrice,
                busy: app.purchasing == AppInfo.productRemoveAds,
                onBuy: premiumPrice == null || busy ? null : _buyPremium,
              ),
            ],
          ],
          const SizedBox(height: Space.s2),
          Center(
            child: QuietButton(label: l.close, onPressed: _close),
          ),
        ],
      ),
    );
  }
}

/// The power-up in 3D (all three when the sheet is about none in
/// particular), what ran out and what it does.
class _Header extends StatelessWidget {
  const _Header({required this.type});
  final PowerupType? type;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final t = type;
    final art = t == null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (final each in PowerupType.values) PowerupArt(each, size: 56)],
          )
        : PowerupArt(t, size: 72);
    return Column(
      children: [
        // Settles in with a small spring; simply there with reduce motion.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.82, end: 1),
          duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
          builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
          child: art,
        ),
        const SizedBox(height: Space.s3),
        Semantics(
          header: true,
          child: Text(
            t == null ? l.packsTitle : l.refillTitle(powerupName(l, t)),
            textAlign: TextAlign.center,
            style: context.text.headlineSmall!.copyWith(letterSpacing: -0.3),
          ),
        ),
        if (t != null) ...[
          const SizedBox(height: Space.s1),
          Text(
            powerupDescription(l, t),
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(color: p.inkMuted),
          ),
        ],
      ],
    );
  }
}

/// "+1 Çekiç" with its badge (the ad badge for a free player, Premium's
/// crown for an owner) and how many of today's free power-ups are [left].
class _FreeRow extends StatelessWidget {
  const _FreeRow({required this.type, required this.left, required this.busy, required this.onTap});
  final PowerupType type;
  final int left;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final title = l.earnedPowerup(powerupName(l, type));
    final subtitle = l.refillFreeLeft(left);
    return PowerupRow(
      type: type,
      title: title,
      subtitle: subtitle,
      tag: rewardTag(app, compact: true),
      semanticsLabel: '${rewardSemantics(l, app, title)}. $subtitle',
      busy: busy,
      onTap: onTap,
    );
  }
}

/// Harf Kombo Premium in one slim navy row: the crown, what it brings in a
/// line and the store's price, bought right here. On a narrow sheet or with
/// large text the buy button goes under the line. Its text keeps 4.5:1 on
/// both ends of the navy (test/ui/contrast_test.dart).
class RefillPremiumRow extends StatelessWidget {
  const RefillPremiumRow({super.key, required this.price, required this.busy, required this.onBuy});
  final String? price;
  final bool busy;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final pitch = Text(
      l.refillPremium(AdConfig.freePowerupsPerDay),
      style: context.text.bodyMedium!.copyWith(
        color: Colors.white.withValues(alpha: 0.92),
        fontWeight: FontWeight.w600,
        fontSize: 14,
        height: 1.3,
      ),
    );
    final button = BuyButton(
      price: price,
      busy: busy,
      color: PremiumColors.gold,
      ink: PremiumColors.navyDeep,
      height: 44,
      semanticsLabel: [l.storePremium, l.buy, ?price].join(', '),
      onTap: onBuy,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s3, Space.s3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [PremiumColors.navy, PremiumColors.navyDeep],
        ),
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: PremiumColors.gold.withValues(alpha: 0.45)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final line = Row(
            children: [
              const ArtIcon(AppIconName.crown, size: 26, artScale: 1.5, color: PremiumColors.gold),
              const SizedBox(width: Space.s3),
              Expanded(child: pitch),
            ],
          );
          final stacked = box.maxWidth < 280 || MediaQuery.textScalerOf(context).scale(1) > 1.15;
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                line,
                const SizedBox(height: Space.s3),
                button,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: line),
              const SizedBox(width: Space.s3),
              button,
            ],
          );
        },
      ),
    );
  }
}

/// A power-up as one tappable row, outlined like [SecondaryButton]: its 3D
/// art, [title] with an optional [tag] after it (a reward badge), and
/// [subtitle] under it. Screen readers read [semanticsLabel] as one button.
/// [onTap] null: disabled, at 45%. [busy]: its work is running; 45% too,
/// and taps wait. [faded]: none are left, so the art is dimmed, as on the
/// power-up bar.
class PowerupRow extends StatelessWidget {
  const PowerupRow({
    super.key,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.semanticsLabel,
    required this.onTap,
    this.tag,
    this.busy = false,
    this.faded = false,
  });

  final PowerupType type;
  final String title;
  final String subtitle;
  final String semanticsLabel;
  final VoidCallback? onTap;
  final Widget? tag;
  final bool busy;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onTap != null && !busy;
    void tap() {
      tapFeedback(context);
      onTap!();
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticsLabel,
      excludeSemantics: true,
      // Its own tap: the InkWell's is hidden with the children.
      onTap: enabled ? tap : null,
      child: AnimatedOpacity(
        duration: Motion.pick,
        opacity: enabled ? 1 : 0.45,
        child: Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.lg),
            side: BorderSide(color: GameLook.gold.withValues(alpha: 0.7), width: 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.lg),
            onTap: enabled ? tap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2 + 2),
                child: Row(
                  children: [
                    Opacity(opacity: faded ? 0.55 : 1, child: PowerupArt(type, size: 40)),
                    const SizedBox(width: Space.s3),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: Space.s2,
                            runSpacing: Space.s1,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(title, style: context.text.labelLarge),
                              ?tag,
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(subtitle, style: context.text.bodySmall!.copyWith(color: p.inkMuted)),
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
