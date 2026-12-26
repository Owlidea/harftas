import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/asset_paths.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_icon.dart';
import 'widgets.dart';

// Disclosure on every rewarded control (karar 34). The control's own label
// names the reward ("Devam Et", "2× XP", "+1 Çekiç"); the badge beside it
// names what comes with it: an ad (REKLAM / AD / WERBUNG), or nothing for
// Premium owners (PREMIUM). Never a verb such as 'izle / watch / ansehen'
// (test/ui/ad_wording_test.dart). Both badges are hidden from screen
// readers: the control reads [rewardSemantics] instead.

/// Navy and champagne gold of Harf Kombo Premium, the same in light and dark.
abstract final class PremiumColors {
  /// Text and marks on [navy] (6.9:1).
  static const Color gold = Color(0xFFE9B949);

  /// Quiet secondary text on navy.
  static const Color goldSoft = Color(0xFFF6DFA4);

  /// The Premium badge, and the top of the Premium card's gradient.
  static const Color navy = Color(0xFF233259);

  /// The bottom of the Premium card's gradient.
  static const Color navyDeep = Color(0xFF131C33);

  /// Gold for a mark on the app's own surfaces: [gold] in dark mode, a
  /// deeper gold in light mode.
  static Color goldOnSurface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? gold : const Color(0xFFB07D12);
}

/// The badge of a rewarded control: [PremiumBadge] for Premium owners, who
/// get the reward at once, otherwise [AdBadge], whose glyph turns into a
/// spinner while no ad is loaded ([AppModel.rewardedReady]). [onAccent]:
/// the control is accent-filled.
Widget rewardTag(AppModel app, {bool onAccent = false, bool compact = false, Color? ink}) => app.profile.adsRemoved
    ? PremiumBadge(compact: compact)
    : ValueListenableBuilder<bool>(
        valueListenable: app.rewardedReady,
        builder: (_, ready, _) => AdBadge(onAccent: onAccent, compact: compact, loading: !ready, ink: ink),
      );

/// What a screen reader says for a rewarded control: its [label] plus how
/// it is paid for, e.g. 'Devam Et, reklam gösterilir' or 'Devam Et, Premium
/// ile anında'. Pair it with [rewardTag].
String rewardSemantics(L10n l, AppModel app, String label) =>
    '$label, ${app.profile.adsRemoved ? l.premiumA11y : l.adA11y}';

/// "Tapping this shows an ad": an unfilled capsule with a small
/// screen-and-play glyph and the noun REKLAM / AD / WERBUNG. Unfilled, so its
/// contrast is the palette's own inkMuted/surface or onAccent/accent pair
/// (test/ui/contrast_test.dart). The glyph never appears without the noun.
class AdBadge extends StatelessWidget {
  const AdBadge({super.key, this.onAccent = false, this.compact = false, this.loading = false, this.ink});

  /// On an accent-filled control instead of a surface.
  final bool onAccent;

  /// Its ink on a coloured game button (white on red); null: the palette's.
  final Color? ink;

  /// 16 pt tall instead of 18.
  final bool compact;

  /// No ad is loaded yet: a 9 pt spinner in the glyph's place, same ink,
  /// while the noun stays (a still, open ring with reduce motion: offline
  /// it may stay for long). A tap then waits a few seconds for the ad.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = this.ink ?? (onAccent ? p.onAccent : p.inkMuted);
    return _Capsule(
      compact: compact,
      border: ink.withValues(alpha: onAccent ? 0.6 : 0.5),
      // Both marks are 9 pt wide: the capsule keeps its size as one becomes
      // the other.
      mark: loading
          ? SizedBox.square(
              dimension: 9,
              child: CircularProgressIndicator(value: context.reduceMotion ? 0.75 : null, strokeWidth: 1.4, color: ink),
            )
          : CustomPaint(size: const Size(9, 7), painter: _AdGlyph(ink)),
      text: upperUi(context, L10n.of(context).adTag),
      color: ink,
    );
  }
}

/// The Premium owner's badge on a rewarded control: the reward comes at once,
/// with no ad. A navy capsule with a gold crown and PREMIUM.
class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key, this.compact = false});

  /// 16 pt tall instead of 18.
  final bool compact;

  @override
  Widget build(BuildContext context) => _Capsule(
    compact: compact,
    fill: PremiumColors.navy,
    // Keeps the capsule's edge visible on the dark theme's navy surfaces.
    border: PremiumColors.gold.withValues(alpha: 0.45),
    mark: const AppIcon(AppIconName.crown, size: 12, color: PremiumColors.gold),
    text: upperUi(context, L10n.of(context).premiumTag),
    color: PremiumColors.gold,
  );
}

class _Capsule extends StatelessWidget {
  const _Capsule({
    required this.compact,
    required this.border,
    required this.mark,
    required this.text,
    required this.color,
    this.fill,
  });

  final bool compact;
  final Color border;
  final Widget mark;
  final String text;
  final Color color;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      // Shrinks rather than clips in a slot narrower than the badge: the
      // noun must stay readable.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          height: compact ? 16 : 18,
          // The letter spacing also trails the last letter: 0.6 less on the right.
          padding: const EdgeInsets.only(left: 6, right: 5.4),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(Radii.pill),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              mark,
              const SizedBox(width: 3),
              Text(
                text,
                maxLines: 1,
                softWrap: false,
                // Never smaller than 10.5 pt; grows a little with large text.
                textScaler: MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1, maxScaleFactor: 1.2),
                style: context.text.bodySmall!.copyWith(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  height: 1,
                  // Centres the capitals, not the font's descender room.
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A 9×7 rounded screen outline with a play mark inside.
class _AdGlyph extends CustomPainter {
  _AdGlyph(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 1.2;
    final w = size.width, h = size.height;
    canvas.drawRRect(
      RRect.fromLTRBR(stroke / 2, stroke / 2, w - stroke / 2, h - stroke / 2, const Radius.circular(1.8)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.39, h * 0.29)
        ..lineTo(w * 0.68, h * 0.5)
        ..lineTo(w * 0.39, h * 0.71)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_AdGlyph old) => old.color != color;
}
