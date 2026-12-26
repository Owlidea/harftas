import 'dart:async';

import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/app_info.dart';
import '../../config/asset_paths.dart';
import '../../core/model/game_state.dart';
import '../../l10n/app_localizations.dart';
import '../../services/purchase_service.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'overlays.dart';
import 'premium.dart';
import 'sprite_anim.dart';
import 'game_look.dart';
import 'widgets.dart';

// Buying, wherever an offer is shown (the Shop, an in-game sheet): honest
// prices straight from the store, what one power-up costs in each pack, a
// best-value tag only when it is true, and a word for every way a purchase
// can end but the player's own cancel. No timers, no fake discounts.

/// What a pack is worth, from the store's live prices.
abstract final class PackValue {
  /// What one power-up costs in [product], a pack of [each] of every kind:
  /// its amount over each × 3. Null without an amount.
  static double? perUnit(StoreProduct? product, int each) {
    final amount = product?.amount;
    if (amount == null || amount <= 0 || each <= 0) return null;
    return amount / (each * PowerupType.values.length);
  }

  /// True only when one power-up in [large] costs at most 90% of one in
  /// [small], both priced in the same currency: only then is the large pack
  /// tagged as the better buy.
  static bool largeIsBetter(StoreProduct? small, StoreProduct? large) {
    final s = perUnit(small, AppInfo.powerupsSmallAmount);
    final l = perUnit(large, AppInfo.powerupsLargeAmount);
    final code = small?.currencyCode;
    if (s == null || l == null || code == null || code != large?.currencyCode) return false;
    return l <= s * 0.9;
  }

  /// [perUnit] in the product's currency, formatted for the UI [locale]
  /// ('tr', 'en', 'de'), e.g. "₺1,67"; null without an amount or currency.
  static String? unitPrice(StoreProduct? product, int each, {required String locale}) {
    final unit = perUnit(product, each);
    final code = product?.currencyCode;
    if (unit == null || code == null) return null;
    try {
      return NumberFormat.simpleCurrency(name: code, locale: locale).format(unit);
    } on Object {
      return null; // a locale or currency the formatter does not know
    }
  }
}

/// The two power-up packs side by side, priced from [AppModel.products] and
/// bought in place through [buyWithFeedback] ([entry]: where the offer was
/// opened, for analytics). Every buy button waits while any purchase runs
/// ([AppModel.purchasing]), or while [enabled] is false. [onPurchased] runs
/// once a pack was bought, just before the player is told (a sheet closes
/// itself). While prices load the buttons show placeholders; once the
/// store has answered, a pack it does not sell is left out. When the store
/// has nothing to sell, show a notice instead of this row.
class PackRow extends StatelessWidget {
  const PackRow({
    super.key,
    required this.entry,
    this.compact = false,
    this.enabled = true,
    this.feedbackContext,
    this.onPurchased,
  });

  final String entry;

  /// Shorter cards, for a sheet.
  final bool compact;

  /// False: the buy buttons wait, as while something else on the same sheet
  /// runs (the ad of a free power-up).
  final bool enabled;

  /// Where the player is told how a purchase went ([buyWithFeedback]): by
  /// default this row's own context. A sheet passes the screen under it,
  /// which outlives the sheet should the player close it meanwhile.
  final BuildContext? feedbackContext;
  final VoidCallback? onPurchased;

  static const _packs = [AppInfo.productPowerupsSmall, AppInfo.productPowerupsLarge];

  /// Whether the store sells pack [id], or may: its prices are still loading.
  static bool offered(AppModel app, String id) =>
      app.productFor(id) != null || !app.productsLoaded || app.productsLoading;

  /// Whether a [PackRow] would show any pack.
  static bool hasPacks(AppModel app) => _packs.any((id) => offered(app, id));

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final small = app.productFor(AppInfo.productPowerupsSmall);
    final large = app.productFor(AppInfo.productPowerupsLarge);
    final best = PackValue.largeIsBetter(small, large);
    final cards = [
      for (final id in _packs)
        if (offered(app, id))
          Expanded(
            child: PackCard(
              title: id == AppInfo.productPowerupsLarge ? l.packLargeShort : l.packSmallShort,
              each: AppInfo.packEach(id)!,
              product: app.productFor(id),
              large: id == AppInfo.productPowerupsLarge,
              tag: id == AppInfo.productPowerupsLarge && best ? l.packBestValue : null,
              compact: compact,
              busy: app.purchasing == id,
              onBuy: !enabled || app.productFor(id) == null || app.purchasing != null ? null : () => _buy(context, id),
            ),
          ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Padding(
      // Room for the best-value tag that sits on the large card's top edge.
      padding: EdgeInsets.only(top: best ? PackCard.tagOverhang : 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, card) in cards.indexed) ...[if (i > 0) const SizedBox(width: Space.s3), card],
          ],
        ),
      ),
    );
  }

  Future<void> _buy(BuildContext context, String id) =>
      buyWithFeedback(feedbackContext ?? context, id, entry: entry, onBought: onPurchased);
}

/// One power-up pack: [each] of every power-up, their 3D artwork on a
/// coloured band, what one power-up costs in it (when the store gives an
/// amount) and a [BuyButton] with the store's price. The large pack is
/// violet so the two read apart; [tag] sits on its top edge, for
/// [PackValue.largeIsBetter] only. Lay it out with a bounded height, as
/// [PackRow] does.
class PackCard extends StatelessWidget {
  const PackCard({
    super.key,
    required this.title,
    required this.each,
    required this.product,
    required this.onBuy,
    this.busy = false,
    this.large = false,
    this.tag,
    this.compact = false,
  });

  /// How far [tag] stands out above the card.
  static const double tagOverhang = _Tag.height / 2;

  final String title;
  final int each;

  /// The store's product; null while prices load, or when the store does
  /// not sell it.
  final StoreProduct? product;

  /// Null: disabled (no price yet, or another purchase is running).
  final VoidCallback? onBuy;

  /// This pack's purchase is running.
  final bool busy;
  final bool large;
  final String? tag;

  /// Shorter, for a sheet.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Small pack: theme accent. Large pack: violet, so the two read apart.
    final base = large ? (dark ? GameLook.purple : const Color(0xFF5B3FC0)) : (dark ? GameLook.teal : p.accent);
    final band = [Color.lerp(base, Colors.white, 0.12)!, Color.lerp(base, Colors.black, 0.22)!];
    const onBand = Colors.white;
    final unit = PackValue.unitPrice(product, each, locale: Localizations.localeOf(context).toString());
    final price = product?.price;
    final pad = compact ? Space.s3 : Space.s4;

    final card = Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.xl),
        border: Border.all(color: large ? GameLook.gold : GameLook.gold.withValues(alpha: 0.55), width: 2),
        boxShadow: const [
          BoxShadow(color: GameLook.ink, spreadRadius: 1.5),
          BoxShadow(color: Color(0x66000000), offset: Offset(0, 6), blurRadius: 10),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Decorative: the lines below say what the pack holds.
          ExcludeSemantics(
            child: Container(
              height: compact ? 76 : 104,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: band),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: pad,
                    top: compact ? Space.s2 : Space.s3,
                    child: Row(
                      children: [
                        for (final t in PowerupType.values)
                          Padding(
                            padding: const EdgeInsets.only(right: Space.s1),
                            child: PowerupArt(t, size: compact ? 24 : 30, color: onBand),
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: pad,
                    bottom: compact ? Space.s2 : Space.s3,
                    child: Text(
                      '×${each * PowerupType.values.length}',
                      style: context.text.titleLarge!.copyWith(color: onBand, fontSize: compact ? 26 : 34, height: 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    container: true,
                    label: [title, l.packEachShort(each), if (unit != null) l.packPerUnit(unit), ?tag].join(', '),
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: context.text.labelLarge!.copyWith(fontSize: compact ? 15 : 16)),
                        const SizedBox(height: 2),
                        Text(l.packEachShort(each), style: context.text.bodySmall),
                        // What one costs, so the two packs compare honestly.
                        if (unit != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            l.packPerUnit(unit),
                            style: context.text.bodySmall!.copyWith(
                              color: p.inkMuted,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Spacer(),
                  SizedBox(height: pad),
                  BuyButton(
                    price: price,
                    busy: busy,
                    color: base,
                    ink: Colors.white,
                    height: compact ? 44 : 50,
                    semanticsLabel: price == null ? '$title, ${l.buy}' : '$title, ${l.buy}, $price',
                    onTap: onBuy,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (tag == null) return card;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        card,
        Positioned(
          top: -tagOverhang,
          left: Space.s2,
          right: Space.s2,
          child: Center(
            child: _Tag(text: tag!, color: base),
          ),
        ),
      ],
    );
  }
}

/// "EN AVANTAJLI" on the large pack's top edge: white capitals on the pack's
/// violet (at least 7.2:1 light, 5.4:1 dark), ringed in the page colour so
/// it stands off the band; at least 11 pt and growing a little with large
/// text, it shrinks rather than clips on a narrow card.
class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});
  static const double height = 24;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: Space.s3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: context.palette.background, width: 2),
      ),
      // As wide as its text, centred over the card.
      child: Center(
        widthFactor: 1,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            upperUi(context, text),
            maxLines: 1,
            softWrap: false,
            textScaler: MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1, maxScaleFactor: 1.15),
            style: context.text.bodySmall!.copyWith(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              height: 1,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Flat filled buy button (no glow, no shadow) with the store's [price],
/// after [label] when given ("Satın al · ₺49,99"). Until the price is known
/// a static rounded placeholder stands in for it. [onTap] null: disabled,
/// at 45% and with no ink. [busy]: this purchase is running; a spinner, at
/// full strength.
class BuyButton extends StatelessWidget {
  const BuyButton({
    super.key,
    required this.price,
    required this.color,
    required this.ink,
    required this.onTap,
    this.label,
    this.busy = false,
    this.height = 50,
    this.semanticsLabel,
  });

  final String? price;
  final Color color;
  final Color ink;
  final VoidCallback? onTap;
  final String? label;
  final bool busy;
  final double height;

  /// What screen readers say; by default [label] (or "Satın al") and the
  /// price.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final enabled = onTap != null && !busy;
    final size = height < 50 ? 17.0 : 19.0;
    // Light words on a coloured face are outlined, as on every game button;
    // dark words (on gold) stay plain.
    final lightInk = ink.computeLuminance() > 0.5;
    final style = GameLook.display(size, color: ink);
    Widget words(String t) =>
        lightInk ? OutlinedText(t, size: size) : Text(t, textAlign: TextAlign.center, style: style);
    final Widget content;
    if (busy) {
      content = SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(value: context.reduceMotion ? 0.75 : null, strokeWidth: 2.5, color: ink),
      );
    } else if (price != null) {
      content = FittedBox(fit: BoxFit.scaleDown, child: words(label == null ? price! : '$label · $price'));
    } else {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null) Flexible(child: Text('$label · ', style: style)),
          _PriceSkeleton(color: ink),
        ],
      );
    }
    // Dimmed while it waits (another purchase runs); a busy one stays lit.
    return AnimatedOpacity(
      duration: Motion.pick,
      opacity: onTap == null ? 0.45 : 1,
      child: GlossyButton(
        semanticsLabel: semanticsLabel ?? [label ?? l.buy, ?price].join(', '),
        face: color,
        lip: Color.lerp(color, Colors.black, 0.45)!,
        radius: Radii.lg + 2,
        minHeight: height,
        padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2),
        onTap: enabled
            ? () {
                tapFeedback(context);
                onTap!();
              }
            : null,
        child: content,
      ),
    );
  }
}

/// Where a price goes while it loads: a still rounded bar (nothing moves).
class _PriceSkeleton extends StatelessWidget {
  const _PriceSkeleton({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.textScalerOf(context).scale(12);
    return Container(
      width: h * 4.5,
      height: h,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(Radii.pill)),
    );
  }
}

/// Buys [id] ([AppModel.buy], logged with [entry]) and tells the player how
/// it went: for Premium the "Premium sende" sheet with its perks, and the
/// crown toast of its welcome gift when that was just given; for a pack the
/// gift box opens and "Paket eklendi: her birinden +3"; a payment waiting
/// for approval says it will arrive then; a failure says the store is not
/// available. A cancel by the player is silent. Pass a [context] that
/// outlives the purchase, the screen's or the sheet's rather than the
/// button's (a bought Premium card turns into its owned state). [onBought]
/// runs once it was bought, before the player is told: a sheet that sold
/// it closes there, so Premium's own sheet opens over the game, not over it.
Future<PurchaseOutcome> buyWithFeedback(
  BuildContext context,
  String id, {
  required String entry,
  VoidCallback? onBought,
}) async {
  final app = AppScope.read(context);
  final l = L10n.of(context);
  final outcome = await app.buy(id, entry: entry);
  if (outcome == PurchaseOutcome.purchased) onBought?.call();
  if (!context.mounted) return outcome;
  switch (outcome) {
    case PurchaseOutcome.purchased:
      app.services.audio.play(SoundId.missionDone);
      final each = AppInfo.packEach(id);
      if (each == null) {
        // Premium is on by now (AppModel.buy): its welcome gift too, unless
        // given before or still waiting for the saved game (Home says it then).
        final welcome = app.takePremiumWelcome();
        unawaited(showPremiumSheet(context));
        // The sheet opens a gift box of its own.
        if (welcome) showPremiumWelcome(context, quiet: true);
      } else {
        openGiftFx(context);
        showGameToast(context, l.packGranted(each), icon: AppIconName.gift);
      }
    case PurchaseOutcome.pending:
      showGameToast(context, l.purchasePending, icon: AppIconName.info);
    case PurchaseOutcome.failed:
      showGameToast(context, l.storeUnavailable, icon: AppIconName.info);
    case PurchaseOutcome.cancelled:
      break; // the player closed the store's sheet: nothing to say
  }
  return outcome;
}

/// Restores purchases ([AppModel.restorePurchases]) and says what came of
/// it: "Satın almalar kontrol edildi." (with a crown when Premium is
/// active; the gift box and Premium's welcome toast instead when its gift
/// was just given), or that the store could not be reached.
Future<RestoreOutcome> restoreWithFeedback(BuildContext context) async {
  final app = AppScope.read(context);
  final l = L10n.of(context);
  final outcome = await app.restorePurchases();
  if (!context.mounted) return outcome;
  switch (outcome) {
    case RestoreOutcome.premium:
      if (app.takePremiumWelcome()) {
        showPremiumWelcome(context);
      } else {
        showGameToast(context, l.restoreDone, icon: AppIconName.crown);
      }
    case RestoreOutcome.none:
      showGameToast(context, l.restoreDone);
    case RestoreOutcome.failed:
      showGameToast(context, l.storeUnavailable, icon: AppIconName.info);
  }
  return outcome;
}

/// Says Premium's welcome gift has just been given, once, for whoever took
/// [AppModel.takePremiumWelcome]: the crown toast "Premium hoş geldin
/// hediyen: her güçlendiriciden 5" over the gift box opening, with a chime.
/// [quiet]: the toast alone (over a game or a sheet, so nothing large moves
/// over a board).
void showPremiumWelcome(BuildContext context, {bool quiet = false}) {
  if (!quiet) {
    AppScope.read(context).services.audio.play(SoundId.missionDone);
    openGiftFx(context);
  }
  showGameToast(context, L10n.of(context).premiumWelcome(PremiumPerks.welcomeEach), icon: AppIconName.crown);
}

/// The gift box opens once over the screen, under a toast that says what
/// came (a pack bought here or arriving later); nothing with reduce motion
/// or without the animation.
void openGiftFx(BuildContext context) {
  if (context.reduceMotion || !SpriteAnim.available(AssetPaths.fxGiftOpen)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  var removed = false;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: const Alignment(0, -0.56),
          child: SpriteAnim(
            AssetPaths.fxGiftOpen,
            size: 170,
            onDone: () {
              if (removed) return;
              removed = true;
              entry.remove();
            },
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
}
