import 'package:material_ui/material_ui.dart';

import '../../config/asset_paths.dart';
import '../../l10n/app_localizations.dart';
import '../../progress/calendar.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_icon.dart';
import 'game_look.dart';
import 'widgets.dart';

/// Primary action: big accent card with a play mark.
class HeroButton extends StatefulWidget {
  const HeroButton({super.key, required this.title, required this.subtitle, required this.onTap});
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<HeroButton> createState() => _HeroButtonState();
}

class _HeroButtonState extends State<HeroButton> {
  @override
  Widget build(BuildContext context) {
    return GlossyButton(
      semanticsLabel: '${widget.title}. ${widget.subtitle}',
      radius: 26,
      minHeight: 86,
      shine: true,
      padding: const EdgeInsets.fromLTRB(Space.s4, Space.s3, Space.s5, Space.s3),
      onTap: () {
        tapFeedback(context);
        widget.onTap();
      },
      child: Row(
        children: [
          const SizedBox(width: 46, height: 56, child: CustomPaint(painter: _PlayMark(Colors.white))),
          const SizedBox(width: Space.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: OutlinedText(widget.title, size: 32, textAlign: TextAlign.start),
                ),
                const SizedBox(height: 2),
                // Outlined like the title: the ink edge, not the green,
                // is what the white reads against.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  child: OutlinedText(
                    widget.subtitle,
                    size: 15,
                    strokeWidth: 3,
                    maxLines: 2,
                    textAlign: TextAlign.start,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          Transform.flip(flipX: true, child: const AppIcon(AppIconName.back, color: Colors.white, size: 24)),
        ],
      ),
    );
  }
}

class _PlayMark extends CustomPainter {
  const _PlayMark(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.34;
    final path = Path()
      ..moveTo(c.dx - r * 0.75, c.dy - r)
      ..lineTo(c.dx + r * 1.0, c.dy)
      ..lineTo(c.dx - r * 0.75, c.dy + r)
      ..close();
    // Dark outline under a white fill, as the outlined text.
    canvas.drawPath(path.shift(const Offset(0, 3)), Paint()..color = const Color(0xD90B1F1C));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF0B1F1C)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 7,
    );
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PlayMark old) => old.color != color;
}

/// Calendar-leaf date badge (month band + day number).
class CalendarLeaf extends StatelessWidget {
  const CalendarLeaf({super.key, required this.day, this.width = 52, this.height = 58});
  final DayKey day;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = L10n.of(context);
    final band = height * 0.31;
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: p.divider),
      ),
      child: Column(
        children: [
          Container(
            height: band,
            width: double.infinity,
            color: p.accent,
            alignment: Alignment.center,
            child: Text(
              l.monthShort.split(',')[day.month - 1],
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: appFontFamily,
                fontSize: band * 0.55,
                fontWeight: FontWeight.w800,
                color: p.onAccent,
                letterSpacing: 1,
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                '${day.day}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: appFontFamily,
                  fontSize: height * 0.38,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                  height: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
