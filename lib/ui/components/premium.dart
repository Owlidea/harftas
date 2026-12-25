import 'package:material_ui/material_ui.dart';

import '../../config/app_info.dart';
import '../../config/asset_paths.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_icon.dart';
import 'overlays.dart';
import 'reward_badges.dart';
import 'sprite_anim.dart';
import 'widgets.dart';

// Harf Kombo Premium (PremiumPerks): what it brings, on the Shop's navy card
// and on the sheet that follows its purchase. Calm and honest: the perks,
// the price, nothing that counts down.

/// The four things Premium brings, one line each after a gold check: selling
/// points on the Shop's card, or perks that are on once owned ([active]),
/// each check in a filled gold disc.
class PremiumBenefits extends StatelessWidget {
  const PremiumBenefits({super.key, this.onNavy = false, this.active = false});

  /// On the navy Premium card, in white, rather than on the app's surface.
  final bool onNavy;

  /// The player owns Premium: every perk is on.
  final bool active;

  /// The perks, in order.
  static List<String> lines(L10n l) => [
    l.storeBenefit1,
    l.storeBenefit2,
    l.storeBenefit3(AdConfig.freePowerupsPerDay),
    l.storeBenefit4(PremiumPerks.welcomeEach),
  ];

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    // Gold on navy, a deeper gold on a light surface (PremiumColors).
    final gold = onNavy ? PremiumColors.gold : PremiumColors.goldOnSurface(context);
    final ink = onNavy ? Colors.white.withValues(alpha: 0.92) : context.palette.ink;
    final mark = active
        ? Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: gold, shape: BoxShape.circle),
            child: Center(
              child: AppIcon(
                AppIconName.check,
                size: 12,
                color: gold == PremiumColors.gold ? PremiumColors.navyDeep : Colors.white,
              ),
            ),
          )
        : AppIcon(AppIconName.check, size: 18, color: gold);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, text) in lines(l).indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : Space.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 1), child: mark),
                const SizedBox(width: Space.s3),
                Expanded(
                  child: Text(text, style: context.text.bodyLarge!.copyWith(fontSize: 15, color: ink)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Right after Premium was bought (buyWithFeedback): the gift box opens on
/// a crown, "Premium sende" and the four perks, now on, and one button that
/// closes it. With reduce motion the crown is simply there.
Future<void> showPremiumSheet(BuildContext context) =>
    showGameSheet<void>(context, builder: (_) => const _PremiumSheet());

class _PremiumSheet extends StatelessWidget {
  const _PremiumSheet();

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    const art = 136.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: art,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The crown rises as the lid comes off.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 1250),
                curve: const Interval(0.62, 1, curve: Curves.easeOutBack),
                builder: (_, t, child) => Opacity(
                  opacity: t.clamp(0, 1).toDouble(),
                  child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
                ),
                child: ArtIcon(
                  AppIconName.crown,
                  size: 72,
                  artScale: 1.25,
                  color: PremiumColors.goldOnSurface(context),
                ),
              ),
              if (SpriteAnim.available(AssetPaths.fxGiftOpen)) const SpriteAnim(AssetPaths.fxGiftOpen, size: art),
            ],
          ),
        ),
        const SizedBox(height: Space.s2),
        Text(
          l.storeOwnedTitle,
          textAlign: TextAlign.center,
          style: context.text.headlineSmall!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: Space.s1),
        Text(
          l.storeOwnedSub,
          textAlign: TextAlign.center,
          style: context.text.bodyMedium!.copyWith(color: p.inkMuted),
        ),
        const SizedBox(height: Space.s5),
        const PremiumBenefits(active: true),
        const SizedBox(height: Space.s6),
        PrimaryButton(label: l.ok, onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}
