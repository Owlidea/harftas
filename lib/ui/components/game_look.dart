import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The game look (1.3): an emerald ground under warm light, gilt frames,
/// glossy raised buttons and an outlined display face. One place for its
/// colours and pieces, so every screen draws them the same way.
abstract final class GameLook {
  /// Paytone One (pubspec `fonts:`), for titles, buttons and the score.
  static const displayFamily = 'HarfDisplay';

  /// Outline of buttons, frames and display text.
  static const ink = Color(0xFF0B1F1C);

  static const emeraldTop = Color(0xFF13605A);
  static const emerald = Color(0xFF0D4843);
  static const emeraldDeep = Color(0xFF062420);

  static const gold = Color(0xFFF5C542);
  static const goldDeep = Color(0xFFB98516);
  static const goldPale = Color(0xFFFFE9A6);

  static const parchment = Color(0xFFFFF4DA);
  static const parchmentDeep = Color(0xFFE9D3A4);
  static const brownInk = Color(0xFF4A2C12);

  /// Button faces and their darker lips.
  static const green = Color(0xFF55B33B);
  static const greenLip = Color(0xFF2D7420);
  static const teal = Color(0xFF17A291);
  static const tealLip = Color(0xFF0A5D53);
  static const purple = Color(0xFF7A55DA);
  static const purpleLip = Color(0xFF432A91);
  static const red = Color(0xFFD9483C);
  static const redLip = Color(0xFF8C2620);

  static TextStyle display(double size, {Color color = Colors.white, double letterSpacing = 0.4}) => TextStyle(
    fontFamily: displayFamily,
    fontSize: size,
    height: 1.1,
    color: color,
    letterSpacing: letterSpacing,
    fontWeight: FontWeight.w400,
  );
}

/// Outlined game text: dark stroke, light fill, a drop shadow under it.
/// Screen readers read it once.
class OutlinedText extends StatelessWidget {
  const OutlinedText(
    this.text, {
    super.key,
    required this.size,
    this.color = Colors.white,
    this.stroke = GameLook.ink,
    this.strokeWidth,
    this.letterSpacing = 0.4,
    this.maxLines = 1,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final double size;
  final Color color;
  final Color stroke;
  final double? strokeWidth;
  final double letterSpacing;
  final int maxLines;
  final TextAlign textAlign;

  // One Paint per stroke: a fresh Paint each build reads as a style change
  // and relays the text out.
  static final _paints = <(int, double), Paint>{};
  static Paint _strokePaint(Color color, double width) => _paints[(color.toARGB32(), width)] ??= Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  @override
  Widget build(BuildContext context) {
    final base = GameLook.display(size, letterSpacing: letterSpacing);
    // Large display words are big already: they grow at most 15% with the
    // system text size, so titles and buttons keep their place.
    final scaler = size >= 20
        ? MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15)
        : MediaQuery.textScalerOf(context);
    return Stack(
      children: [
        // The outline is a bare RichText laid out like the Text over it, so
        // the label is one Text to find and to read.
        ExcludeSemantics(
          child: RichText(
            maxLines: maxLines,
            textAlign: textAlign,
            overflow: TextOverflow.visible,
            textScaler: scaler,
            text: TextSpan(
              text: text,
              style: DefaultTextStyle.of(context).style
                  .merge(base)
                  .copyWith(foreground: _strokePaint(stroke, strokeWidth ?? size * 0.22)),
            ),
          ),
        ),
        Text(
          text,
          maxLines: maxLines,
          textAlign: textAlign,
          overflow: TextOverflow.visible,
          textScaler: scaler,
          style: base.copyWith(
            color: color,
            shadows: [Shadow(color: stroke.withValues(alpha: 0.85), offset: Offset(0, size * 0.09))],
          ),
        ),
      ],
    );
  }
}

/// A raised glossy button face: dark outline, colour that deepens downward,
/// glass on its top half and a dark lip under it. Pressed, the face sinks
/// into the lip. [shine] sends a light band across it every few seconds.
class GlossyButton extends StatefulWidget {
  const GlossyButton({
    super.key,
    required this.child,
    required this.onTap,
    this.face = GameLook.green,
    this.lip = GameLook.greenLip,
    this.radius,
    this.minHeight = 58,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
    this.shine = false,
    this.semanticsLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color face;
  final Color lip;

  /// Corner radius; a pill when null.
  final double? radius;
  final double minHeight;
  final EdgeInsets padding;
  final bool shine;
  final String? semanticsLabel;

  /// How far the lip shows under the face.
  static double lipDepth(double height) => (height * 0.085).clamp(3.0, 6.0);

  @override
  State<GlossyButton> createState() => _GlossyButtonState();
}

class _GlossyButtonState extends State<GlossyButton> with TickerProviderStateMixin {
  bool _down = false;
  AnimationController? _gleam;
  Timer? _gleamTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncGleam();
  }

  @override
  void didUpdateWidget(GlossyButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncGleam();
  }

  void _syncGleam() {
    final want = widget.shine && widget.onTap != null && !context.reduceMotion;
    if (want && _gleam == null) {
      _gleam = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
      _gleamTimer = Timer.periodic(const Duration(milliseconds: 3400), (_) {
        if (mounted) _gleam?.forward(from: 0);
      });
    } else if (!want && _gleam != null) {
      _gleamTimer?.cancel();
      _gleamTimer = null;
      _gleam!.dispose();
      _gleam = null;
    }
  }

  @override
  void dispose() {
    _gleamTimer?.cancel();
    _gleam?.dispose();
    super.dispose();
  }

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    // No LayoutBuilder here: pack cards size their rows with IntrinsicHeight.
    final depth = GlossyButton.lipDepth(widget.minHeight);
    final sink = _down ? depth * 0.7 : 0.0;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticsLabel,
      excludeSemantics: widget.semanticsLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Padding(
            padding: EdgeInsets.only(bottom: depth),
            child: CustomPaint(
              painter: _GlossyPainter(
                face: enabled ? widget.face : Color.lerp(widget.face, const Color(0xFF8C9592), 0.7)!,
                lip: enabled ? widget.lip : const Color(0xFF4E5654),
                sink: sink,
                depth: depth,
                radius: widget.radius,
              ),
              foregroundPainter: _gleam == null ? null : _GleamPainter(_gleam!, sink: sink, radius: widget.radius),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.minHeight),
                child: Padding(
                  padding: widget.padding,
                  child: Transform.translate(
                    offset: Offset(0, sink),
                    child: Center(widthFactor: 1, heightFactor: 1, child: widget.child),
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

class _GlossyPainter extends CustomPainter {
  _GlossyPainter({required this.face, required this.lip, required this.sink, required this.depth, this.radius});
  final Color face, lip;
  final double sink, depth;
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(radius ?? size.height / 2);
    final box = RRect.fromRectAndRadius(Offset.zero & size, r);
    // Drop shadow and the dark lip the face sinks into.
    canvas.drawRRect(
      box.shift(Offset(0, depth + 4)),
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawRRect(box.shift(Offset(0, depth)), Paint()..color = GameLook.ink);
    canvas.drawRRect(box.shift(Offset(0, depth)).deflate(2.5), Paint()..color = lip);
    final body = box.shift(Offset(0, sink));
    canvas.drawRRect(body, Paint()..color = GameLook.ink);
    final fill = body.deflate(2.5);
    canvas.drawRRect(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(face, Colors.white, 0.26)!, face, Color.lerp(face, Colors.black, 0.18)!],
          stops: const [0, 0.5, 1],
        ).createShader(fill.outerRect),
    );
    // Glass on the top half.
    final inset = math.min(fill.height * 0.22, fill.width * 0.08);
    final gloss = Rect.fromLTRB(fill.left + inset, fill.top + 2, fill.right - inset, fill.top + fill.height * 0.46);
    if (gloss.width > 0 && gloss.height > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(gloss, Radius.circular(math.min(gloss.height / 2, (radius ?? 999) * 0.8))),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x70FFFFFF), Color(0x08FFFFFF)],
          ).createShader(gloss),
      );
    }
    // Thin inner light line.
    canvas.drawRRect(
      fill.deflate(0.75),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x80FFFFFF), Color(0x00FFFFFF), Color(0x30000000)],
        ).createShader(fill.outerRect),
    );
  }

  @override
  bool shouldRepaint(_GlossyPainter old) =>
      old.face != face || old.lip != lip || old.sink != sink || old.depth != depth || old.radius != radius;
}

/// A light band that crosses the button.
class _GleamPainter extends CustomPainter {
  _GleamPainter(this.animation, {required this.sink, this.radius}) : super(repaint: animation);
  final Animation<double> animation;
  final double sink;
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0 || t >= 1) return;
    final box = RRect.fromRectAndRadius(
      Offset(0, sink) & size,
      Radius.circular(radius ?? size.height / 2),
    ).deflate(2.5);
    canvas.save();
    canvas.clipRRect(box);
    final band = size.height * 0.7;
    final slant = size.height * 0.6;
    final x = -band - slant + (size.width + band + slant) * t;
    final path = Path()
      ..moveTo(x, box.bottom)
      ..lineTo(x + band, box.bottom)
      ..lineTo(x + band + slant, box.top)
      ..lineTo(x + slant, box.top)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x8CFFFFFF), Color(0x00FFFFFF)])
            .createShader(Rect.fromLTRB(x, box.top, x + band + slant, box.bottom)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GleamPainter old) => old.sink != sink || old.radius != radius;
}

/// The emerald ground every screen stands on: deep at the foot, lighter at
/// the head, a warm light from above, faint letter tiles drifting in it and
/// darker corners.
class GameBackdrop extends StatelessWidget {
  const GameBackdrop({super.key, this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const RepaintBoundary(child: CustomPaint(painter: _BackdropPainter())),
      ?child,
    ],
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GameLook.emeraldTop, GameLook.emerald, GameLook.emeraldDeep],
          stops: [0, 0.45, 1],
        ).createShader(rect),
    );
    // Warm light from above.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1.05),
          radius: 0.95,
          colors: [const Color(0xFFD9FFF0).withValues(alpha: 0.22), const Color(0xFFD9FFF0).withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.75)),
    );
    // Faint tiles drifting in the ground (fixed positions: no flicker).
    final rnd = math.Random(7);
    final tile = Paint()..color = const Color(0x09FFFFFF);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x0DFFFFFF);
    for (var i = 0; i < 12; i++) {
      final s = size.shortestSide * (0.07 + rnd.nextDouble() * 0.07);
      final c = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate((rnd.nextDouble() - 0.5) * 0.9);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: s, height: s),
        Radius.circular(s * 0.2),
      );
      canvas.drawRRect(r, tile);
      canvas.drawRRect(r, edge);
      canvas.restore();
    }
    // Darker corners.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          radius: 1.05,
          colors: [Color(0x00000000), Color(0x00000000), Color(0x8C000000)],
          stops: [0, 0.6, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}

/// A gilt-edged panel: deep emerald glass inside a gold rim with a dark
/// outline, lifted off the ground by a shadow.
class GiltPanel extends StatelessWidget {
  const GiltPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.fill,
    this.width = double.infinity,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  /// The panel's colour; deep emerald when null.
  final Color? fill;
  final double? width;

  static BoxDecoration decoration({double radius = 20, Color? fill}) {
    final f = fill ?? const Color(0xFF0F4F49);
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(f, Colors.white, 0.08)!, f, Color.lerp(f, Colors.black, 0.22)!],
        stops: const [0, 0.4, 1],
      ),
      border: Border.all(color: GameLook.gold, width: 2.2),
      boxShadow: const [
        BoxShadow(color: GameLook.ink, spreadRadius: 1.6),
        BoxShadow(color: Color(0x73000000), offset: Offset(0, 8), blurRadius: 14),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: padding,
    decoration: decoration(radius: radius, fill: fill),
    child: child,
  );
}

/// A cream parchment card with a dark outline and a pressed-paper edge
/// (list rows, offers).
BoxDecoration parchmentDecoration({double radius = 18}) => BoxDecoration(
  color: GameLook.parchment,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: GameLook.ink, width: 2),
  boxShadow: const [
    BoxShadow(color: GameLook.parchmentDeep, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x59000000), offset: Offset(0, 8), blurRadius: 12),
  ],
);

/// A red cloth ribbon with gilt edges and folded tails, carrying a screen's
/// big outlined title ("Yer kalmadı", "Bir şans daha"). Read as a header.
class RibbonBanner extends StatelessWidget {
  const RibbonBanner(this.text, {super.key, this.size = 30});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: SizedBox(
        height: size * 2.6,
        width: double.infinity,
        child: CustomPaint(
          painter: const _RibbonPainter(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(54, 4, 54, size * 0.62),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: OutlinedText(text, size: size),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();

  static const _cloth = Color(0xFFD9483C);
  static const _clothDark = Color(0xFF9E2A22);
  static const _fold = Color(0xFF5E1712);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bandTop = h * 0.04;
    final bandBottom = h * 0.74;
    const inset = 30.0; // band's ends, from the edges
    const tail = 50.0; // a tail's width
    final tailTop = h * 0.26;
    final tailBottom = h * 0.97;

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = GameLook.ink
      ..strokeJoin = StrokeJoin.round;
    final gilt = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = GameLook.gold;

    // Tails behind the band, each with a V notch at its outer end.
    for (final left in [true, false]) {
      final x0 = left ? 0.0 : w;
      final x1 = left ? tail : w - tail;
      final notch = left ? tail * 0.34 : w - tail * 0.34;
      final path = Path()
        ..moveTo(x0, tailTop)
        ..lineTo(x1, tailTop)
        ..lineTo(x1, tailBottom)
        ..lineTo(x0, tailBottom)
        ..lineTo(notch, (tailTop + tailBottom) / 2)
        ..close();
      canvas.drawPath(path.shift(const Offset(0, 4)), Paint()..color = const Color(0x55000000));
      canvas.drawPath(path, Paint()..color = _clothDark);
      canvas.drawPath(path, outline);
      // The fold where the tail goes under the band.
      final bx = left ? inset : w - inset;
      final fold = Path()
        ..moveTo(bx, bandBottom - 1)
        ..lineTo(x1, bandBottom - 1)
        ..lineTo(x1, tailBottom)
        ..close();
      canvas.drawPath(fold, Paint()..color = _fold);
      canvas.drawPath(fold, outline);
    }

    // The band: lit cloth with a gloss, a gilt edge and an ink outline.
    final band = RRect.fromLTRBR(inset, bandTop, w - inset, bandBottom, const Radius.circular(10));
    canvas.drawRRect(band.shift(const Offset(0, 5)), Paint()..color = const Color(0x66000000));
    canvas.drawRRect(
      band,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF06A57), _cloth, _clothDark],
          stops: [0, 0.45, 1],
        ).createShader(band.outerRect),
    );
    final gloss = RRect.fromLTRBR(
      inset + 8,
      bandTop + 4,
      w - inset - 8,
      bandTop + (bandBottom - bandTop) * 0.42,
      const Radius.circular(8),
    );
    canvas.drawRRect(gloss, Paint()..color = const Color(0x2EFFFFFF));
    canvas.drawRRect(band.deflate(4), gilt);
    canvas.drawRRect(band, outline);
  }

  @override
  bool shouldRepaint(covariant _RibbonPainter oldDelegate) => false;
}

/// Soft golden rays turning slowly behind a reward (still with reduce
/// motion). Paints only; give it a size.
class SunburstRays extends StatefulWidget {
  const SunburstRays({super.key, this.color = GameLook.gold, this.rays = 14});
  final Color color;
  final int rays;

  @override
  State<SunburstRays> createState() => _SunburstRaysState();
}

class _SunburstRaysState extends State<SunburstRays> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 40));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      unawaited(_spin.repeat());
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: IgnorePointer(
      child: CustomPaint(painter: _RaysPainter(_spin, widget.color, widget.rays), size: Size.infinite),
    ),
  );
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.spin, this.color, this.rays) : super(repaint: spin);
  final Animation<double> spin;
  final Color color;
  final int rays;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.longestSide / 2;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.2), color.withValues(alpha: 0)],
        stops: const [0, 0.6, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    final step = 2 * math.pi / rays;
    final start = spin.value * 2 * math.pi;
    for (var i = 0; i < rays; i++) {
      final a = start + i * step;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * math.cos(a - step * 0.22), c.dy + r * math.sin(a - step * 0.22))
        ..lineTo(c.dx + r * math.cos(a + step * 0.22), c.dy + r * math.sin(a + step * 0.22))
        ..close();
      canvas.drawPath(path, paint);
    }
    // A warm glow at the heart.
    canvas.drawCircle(
      c,
      r * 0.62,
      Paint()
        ..shader = RadialGradient(colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: r * 0.62)),
    );
  }

  @override
  bool shouldRepaint(covariant _RaysPainter oldDelegate) => oldDelegate.color != color || oldDelegate.rays != rays;
}

/// A small round count badge (×3, +, 0) with an ink rim.
class CountBadge extends StatelessWidget {
  const CountBadge(this.text, {super.key, this.color = GameLook.red, this.size = 30});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size),
        border: Border.all(color: GameLook.ink, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x59000000), offset: Offset(0, 2), blurRadius: 3)],
      ),
      alignment: Alignment.center,
      child: Text(text, style: GameLook.display(size * 0.46).copyWith(height: 1)),
    ),
  );
}
