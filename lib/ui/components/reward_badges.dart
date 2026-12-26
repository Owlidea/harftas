import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/asset_paths.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_icon.dart';
import 'game_look.dart';
import 'widgets.dart';

// Disclosure on every rewarded control (karar 34). The control's own label
// names the reward ("Devam Et", "2× XP", "+1 Çekiç"); the mark beside it
// says what comes with it: a short ad (1.3: a round play medal and no words,
// as in Passenger Pop), or nothing for Premium owners (PREMIUM). Never a
// verb such as 'izle / watch / ansehen' (test/ui/ad_wording_test.dart).
// Both marks are hidden from screen readers: the control reads
// [rewardSemantics] instead ('…, reklam gösterilir').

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
/// spinner while no ad is loaded ([AppModel.rewardedReady]). [ink]: the
/// control is a coloured game button (the medal turns white there).
Widget rewardTag(AppModel app, {bool compact = false, Color? ink}) => app.profile.adsRemoved
    ? PremiumBadge(compact: compact)
    : ValueListenableBuilder<bool>(
        valueListenable: app.rewardedReady,
        builder: (_, ready, _) => AdBadge(compact: compact, loading: !ready, onButton: ink != null),
      );

/// What a screen reader says for a rewarded control: its [label] plus how
/// it is paid for, e.g. 'Devam Et, reklam gösterilir' or 'Devam Et, Premium
/// ile anında'. Pair it with [rewardTag].
String rewardSemantics(L10n l, AppModel app, String label) =>
    '$label, ${app.profile.adsRemoved ? l.premiumA11y : l.adA11y}';

/// "Tapping this shows an ad", with no words: a round medal with a play
/// mark. A red medal with a white mark on surfaces; on a coloured game
/// button ([onButton]) a white one with a red mark. Its mark keeps 3:1 on
/// its disc (WCAG 1.4.11; test/ui/contrast_test.dart).
class AdBadge extends StatelessWidget {
  const AdBadge({super.key, this.compact = false, this.loading = false, this.onButton = false});

  /// On a coloured game button (white on red) instead of a surface.
  final bool onButton;

  /// 18 pt across instead of 22.
  final bool compact;

  /// No ad is loaded yet: a small spinner in the mark's place (a still,
  /// open ring with reduce motion: offline it may stay for long). A tap
  /// then waits a few seconds for the ad.
  final bool loading;

  /// The medal's disc.
  Color get disc => onButton ? Colors.white : GameLook.red;

  /// Its play mark (or spinner).
  Color get mark => onButton ? GameLook.red : Colors.white;

  @override
  Widget build(BuildContext context) {
    final d = compact ? 18.0 : 22.0;
    return ExcludeSemantics(
      child: Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: disc,
          shape: BoxShape.circle,
          border: Border.all(color: GameLook.ink, width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 1.5), blurRadius: 2)],
        ),
        child: loading
            ? SizedBox.square(
                dimension: d * 0.46,
                child: CircularProgressIndicator(
                  value: context.reduceMotion ? 0.75 : null,
                  strokeWidth: 1.6,
                  color: mark,
                ),
              )
            : CustomPaint(size: Size.square(d * 0.5), painter: _PlayMark(mark)),
      ),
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

/// A rounded play triangle, a touch right of centre (it looks centred so).
class _PlayMark extends CustomPainter {
  _PlayMark(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.3, h * 0.16)
        ..lineTo(w * 0.86, h * 0.5)
        ..lineTo(w * 0.3, h * 0.84)
        ..close(),
      Paint()
        ..color = color
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = w * 0.1
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_PlayMark old) => old.color != color;
}
