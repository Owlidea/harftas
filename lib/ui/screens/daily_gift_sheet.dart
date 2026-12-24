import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/asset_paths.dart';
import '../../core/core.dart';
import '../../l10n/app_localizations.dart';
import '../../services/ads_service.dart';
import '../components/app_icon.dart';
import '../components/overlays.dart';
import '../components/reward_badges.dart';
import '../components/sprite_anim.dart';
import '../components/widgets.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Opens today's free gift and offers a second one for an opt-in rewarded
/// ad. A Premium owner's box holds two already ([AppModel.dailyGiftCount]):
/// no offer, the Premium badge instead. Call only when
/// [AppModel.dailyGiftAvailable] is true.
Future<void> showDailyGiftSheet(BuildContext context) =>
    showGameSheet<void>(context, builder: (_) => const _DailyGiftSheet());

class _DailyGiftSheet extends StatefulWidget {
  const _DailyGiftSheet();
  @override
  State<_DailyGiftSheet> createState() => _DailyGiftSheetState();
}

class _DailyGiftSheetState extends State<_DailyGiftSheet> {
  PowerupType? _gift;
  int _count = 0;

  /// Premium doubled the box itself ([AppModel.dailyGiftCount]).
  bool _premium = false;
  bool _opened = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Opening the gift changes the profile, which notifies the app scope:
    // that must not happen while this sheet is still being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _opened) return;
      final app = AppScope.read(context);
      // The gift is taken the moment the box opens; nothing is lost if the
      // sheet is dismissed mid-animation.
      final count = app.dailyGiftCount;
      final gift = app.openDailyGift();
      if (gift != null) app.services.audio.play(SoundId.missionDone);
      setState(() {
        _opened = true;
        _gift = gift;
        _count = gift == null ? 0 : count;
        _premium = gift != null && count > 1;
      });
    });
  }

  Future<void> _double() async {
    final gift = _gift;
    if (gift == null || _busy) return;
    final app = AppScope.read(context);
    final l = L10n.of(context);
    final sheet = ModalRoute.of(context);
    setState(() => _busy = true);
    // An ad that loads after the sheet was closed stays unshown.
    final outcome = await app.doubleDailyGift(gift, stillWanted: () => mounted && (sheet?.isCurrent ?? true));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (outcome == RewardOutcome.rewarded) _count = 2;
    });
    // Only to a player still on the sheet (not one closing it). Closing the
    // ad early is silent; the offer stays for another try.
    if (outcome == RewardOutcome.unavailable && (sheet?.isCurrent ?? true)) {
      showGameToast(context, l.rewardNotReady, icon: AppIconName.info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final p = context.palette;
    final app = AppScope.of(context);
    final gift = _gift;
    final canDouble = gift != null && _count == 1 && app.rewardOffersVisible;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.giftTitle,
          textAlign: TextAlign.center,
          style: context.text.headlineSmall!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: Space.s2),
        SizedBox(
          height: 170,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // What was inside: appears as the lid comes off.
              if (gift != null)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 1250),
                  curve: const Interval(0.62, 1, curve: Curves.easeOutBack),
                  builder: (_, t, child) => Opacity(
                    opacity: t.clamp(0, 1).toDouble(),
                    child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
                  ),
                  child: Image.asset(
                    AssetPaths.powerupArtwork(powerupIcon(gift)),
                    width: 88,
                    height: 88,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => AppIcon(powerupIcon(gift), size: 56, color: powerupColor(context, gift)),
                  ),
                ),
              if (SpriteAnim.available(AssetPaths.fxGiftOpen)) const SpriteAnim(AssetPaths.fxGiftOpen, size: 170),
            ],
          ),
        ),
        const SizedBox(height: Space.s2),
        if (gift != null)
          AnimatedSwitcher(
            duration: Motion.settle,
            child: Text(
              l.giftGot(_count, powerupName(l, gift)),
              key: ValueKey(_count),
              textAlign: TextAlign.center,
              style: context.text.titleLarge!.copyWith(fontWeight: FontWeight.w800, color: powerupColor(context, gift)),
            ),
          ),
        // Premium doubled the box itself: said under the amount, with its badge.
        if (_premium) ...[
          const SizedBox(height: Space.s1),
          LabelWithTag(
            label: Text(
              l.giftPremiumDouble,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
            ),
            tag: const PremiumBadge(),
          ),
        ],
        const SizedBox(height: Space.s1),
        Text(
          l.giftTomorrow,
          textAlign: TextAlign.center,
          style: context.text.bodySmall!.copyWith(color: p.inkMuted),
        ),
        const SizedBox(height: Space.s5),
        // Taking the free gift and leaving is the main path; the second one
        // is an opt-in extra that says what it costs (karar 34).
        PrimaryButton(label: l.ok, onPressed: () => Navigator.pop(context)),
        if (canDouble) ...[
          const SizedBox(height: Space.s3),
          SecondaryButton(
            label: l.giftDoubleFree,
            icon: AppIconName.gift,
            trailing: rewardTag(app),
            semanticsLabel: rewardSemantics(l, app, l.giftDoubleFree),
            onPressed: _busy ? null : _double,
          ),
        ],
      ],
    );
  }
}
