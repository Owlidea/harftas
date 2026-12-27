// Premium store cards: the raw store shots (docs/magaza-ham, from
// screens_test.dart "store shots") framed for the stores, in many caption
// languages. Everything is drawn by the game's own code and art: its emerald
// ground, its letter tiles, its display face. No generated imagery.
//
//   STORE_PREMIUM=1 PREMIUM_LANGS=en,tr STORE_FONTS=<dir> \
//     flutter test test_screens/store_premium_test.dart
//
// Captions: docs/store/captions.json ({lang: {tagline, cards: [[title, sub]]}}).
// STORE_FONTS is a folder with OFL faces for the scripts the display face
// lacks: Rubik-var.ttf (Cyrillic, Hebrew), NotoSansJP/KR/TC-var.ttf (CJK,
// Greek). Output: docs/magaza-premium/<lang>/<device>/NN-<shot>.png, plus
// header, search and Play feature pictures in docs/magaza-premium/<lang>/.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/game_look.dart';
import 'package:harfblok/ui/game/tile_art.dart';
import 'package:harfblok/ui/game/tile_renderer.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:harfblok/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Raw shot per card, in store order.
const _shots = ['2_oyun', '3_kombo', '4_gunluk_bulmaca', '5_gorevler', '6_kelime_defteri', '7_temalar', '1_ana_ekran'];

/// Short words spelled by the tiles that break out of each card's phone, per
/// word language (the board's language).
const _popWords = {
  'en': ['POP', 'WOW', 'DAY', 'WIN', 'BOOK', 'JOY', 'PLAY'],
  'tr': ['HARF', 'VAY', 'GÜN', 'ÖDÜL', 'SÖZ', 'RENK', 'OYNA'],
  'de': ['WORT', 'JA', 'TAG', 'SIEG', 'BUCH', 'STIL', 'LOS'],
};

/// The board's word language for a caption language.
String _wordLang(String lang) => lang.startsWith('tr') ? 'tr' : (lang.startsWith('de') ? 'de' : 'en');

const _cyrillic = {'ru', 'uk', 'bg', 'sr', 'mk', 'be', 'kk', 'ky', 'mn'};

/// Font for a caption language: the game's display face where it has the
/// glyphs, an OFL face of the same weight class where it does not.
(String family, List<ui.FontVariation> vars) _captionFont(String lang) {
  final base = lang.split('-').first;
  if (_cyrillic.contains(base) || {'he', 'ar', 'fa'}.contains(base)) return ('CapRubik', const [ui.FontVariation('wght', 800)]);
  if (base == 'ja' || base == 'el') return ('CapJP', const [ui.FontVariation('wght', 900)]);
  if (base == 'ko') return ('CapKR', const [ui.FontVariation('wght', 900)]);
  if (base == 'zh') return ('CapTC', const [ui.FontVariation('wght', 900)]);
  return (displayFontFamily, const []);
}

(String family, List<ui.FontVariation> vars) _subFont(String lang) {
  final (f, v) = _captionFont(lang);
  if (f == displayFontFamily) return (appFontFamily, const []);
  return (f, [ui.FontVariation('wght', f == 'CapRubik' ? 700 : 800)]);
}

TextDirection _dir(String lang) => {'he', 'ar', 'fa', 'ur'}.contains(lang.split('-').first) ? TextDirection.rtl : TextDirection.ltr;

/// Largest size (<= [max]) at which [text] fits [maxW] x [maxH] in at most
/// [lines] lines without breaking a word; long one-liners are split where
/// the two lines come out most even.
(String, double) _fitTitle(String text, TextStyle style, double max, double maxW, double maxH, int lines, TextDirection dir) {
  TextPainter lay(String t, double s, {double? w}) => TextPainter(
    text: TextSpan(text: t, style: style.copyWith(fontSize: s)),
    textDirection: dir,
    textAlign: TextAlign.center,
    maxLines: lines,
  )..layout(maxWidth: w ?? maxW);

  final words = text.split(' ');
  // No spaces (Japanese, Chinese): split between characters, never before
  // small kana or punctuation, preferably right after a particle or comma.
  final cjk = words.length == 1 && text.runes.length > 5 && text.runes.any((r) => r >= 0x3000);
  const noStart = '、。，！？・ーっゃゅょァィゥェォッャュョ）」』!?,.';
  const goodEnd = 'をでにがはのやともへ、，';
  for (var s = max; s > 10; s -= 0.5) {
    // Every word must fit on its own line at this size.
    if (!cjk && words.any((w) => lay(w, s, w: double.infinity).width > maxW)) continue;
    final one = lay(text, s, w: double.infinity);
    if (one.width <= maxW && one.height <= maxH) return (text, s);
    if (lines < 2) continue;
    // Two lines: the split with the shortest longer line.
    String? best;
    var bestW = double.infinity;
    if (cjk) {
      final chars = text.characters.toList();
      for (var i = 2; i < chars.length - 1; i++) {
        if (noStart.contains(chars[i])) continue;
        final a = chars.sublist(0, i).join(), b = chars.sublist(i).join();
        final m = math.max(lay(a, s, w: double.infinity).width, lay(b, s, w: double.infinity).width);
        final score = goodEnd.contains(chars[i - 1]) ? m * 0.7 : m;
        if (m <= maxW && score < bestW) {
          bestW = score;
          best = '$a\n$b';
        }
      }
    } else if (words.length > 1 && !text.contains('\n')) {
      for (var i = 1; i < words.length; i++) {
        final a = words.sublist(0, i).join(' '), b = words.sublist(i).join(' ');
        final wa = lay(a, s, w: double.infinity).width, wb = lay(b, s, w: double.infinity).width;
        final m = math.max(wa, wb);
        if (m < bestW) {
          bestW = m;
          best = '$a\n$b';
        }
      }
    } else {
      // No spaces (Thai): let the line breaker split it.
      final p = lay(text, s);
      if (!p.didExceedMaxLines && p.height <= maxH) return (text, s);
      continue;
    }
    if (best != null && bestW <= maxW && lay(best, s).height <= maxH) return (best, s);
  }
  return (text, 10);
}

/// A title in the display face: dark outline, a white-to-gold face and a
/// soft drop shadow, like the game's own banners.
class _GiltTitle extends StatelessWidget {
  const _GiltTitle(this.text, {required this.size, required this.family, required this.vars, required this.dir});
  final String text;
  final double size;
  final String family;
  final List<ui.FontVariation> vars;
  final TextDirection dir;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontFamily: family, fontVariations: vars, fontSize: size, height: 1.08, letterSpacing: 0.2);
    Widget t(TextStyle s) => Text(text, textAlign: TextAlign.center, textDirection: dir, maxLines: 2, style: s);
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.translate(
          offset: Offset(0, size * 0.07),
          child: t(
            base.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size * 0.22
                ..strokeJoin = StrokeJoin.round
                ..color = const Color(0x88000000)
                ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.06),
            ),
          ),
        ),
        t(
          base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.2
              ..strokeJoin = StrokeJoin.round
              ..color = GameLook.ink,
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFFFF6D6), GameLook.goldPale, GameLook.gold],
            stops: [0, 0.45, 0.62, 1],
          ).createShader(r),
          child: t(base.copyWith(color: Colors.white)),
        ),
      ],
    );
  }
}

/// The emerald ground with depth: a light from above, soft rays, a gold glow
/// where the phone stands and darker edges.
class _GroundPainter extends CustomPainter {
  const _GroundPainter({required this.glow});
  final Offset glow;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF17736B), GameLook.emeraldTop, GameLook.emerald, GameLook.emeraldDeep],
          stops: [0, 0.3, 0.68, 1],
        ).createShader(r),
    );
    // Rays from the top left.
    final w = size.width, h = size.height;
    for (final (x0, x1, a) in const [(0.05, 0.32, 0.075), (0.42, 0.62, 0.05), (0.78, 0.95, 0.04)]) {
      final path = Path()
        ..moveTo(w * x0, -h * 0.02)
        ..lineTo(w * (x0 + 0.08), -h * 0.02)
        ..lineTo(w * (x1 + 0.35), h * 0.95)
        ..lineTo(w * (x1 + 0.12), h * 0.95)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, h * 0.9), [
            Colors.white.withValues(alpha: a),
            Colors.white.withValues(alpha: 0),
          ])
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.02),
      );
    }
    // Gold glow behind the phone.
    canvas.drawCircle(
      glow,
      w * 0.75,
      Paint()
        ..shader = ui.Gradient.radial(glow, w * 0.75, [
          GameLook.goldPale.withValues(alpha: 0.22),
          GameLook.gold.withValues(alpha: 0.06),
          GameLook.gold.withValues(alpha: 0),
        ], [0, 0.45, 1]),
    );
    // Vignette.
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.radial(Offset(w / 2, h * 0.45), h * 0.75, [
          Colors.transparent,
          Colors.transparent,
          Colors.black.withValues(alpha: 0.38),
        ], [0, 0.55, 1]),
    );
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.glow != glow;
}

/// One of the game's letter tiles, turned and dropped on the card.
class _TilePainter extends CustomPainter {
  _TilePainter(this.renderer, this.letter, this.angle);
  final TileRenderer renderer;
  final String letter;
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(angle)
      ..translate(-c.dx, -c.dy);
    renderer.draw(canvas, Offset.zero & size, letter: letter);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TilePainter old) => false;
}

Widget _tile(TileRenderer r, String letter, double size, double angle, {double blur = 0, double opacity = 1}) {
  Widget w = CustomPaint(size: Size.square(size), painter: _TilePainter(r, letter, angle));
  if (blur > 0) w = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: w);
  if (opacity < 1) w = Opacity(opacity: opacity, child: w);
  return w;
}

/// The screenshot as the stores show it. App Store pictures: in an iPhone
/// drawn by code (black titanium band, thin black border, side buttons,
/// Dynamic Island, status bar, home indicator); the shot was taken with an
/// iPhone's safe areas so nothing sits under them. Play pictures and the
/// preview video: no device at all, the screen alone on a rounded card.
class _Phone extends StatelessWidget {
  const _Phone({required this.shot, required this.width, this.iphone = false});
  final ui.Image shot;
  final double width;
  final bool iphone;

  static const _bezel = 0.03, _band = 0.013;

  /// From the device's outer edge to its glass.
  static double margin(double w, bool iphone) => iphone ? w * (_bezel + _band) : 0;

  /// Corner radius of the glass.
  static double screenRadius(double w, bool iphone) => w * (iphone ? 0.135 : 0.075);

  @override
  Widget build(BuildContext context) {
    final height = width * shot.height / shot.width;
    final screenR = screenRadius(width, iphone);
    final glass = ClipRRect(
      borderRadius: BorderRadius.circular(screenR),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RawImage(image: shot, fit: BoxFit.cover, filterQuality: FilterQuality.high),
          if (iphone) ...[
            Positioned(left: 0, right: 0, top: 0, height: width * 0.155, child: CustomPaint(painter: _StatusBarPainter())),
            Positioned(
              top: width * 0.027,
              left: (width - width * 0.313) / 2,
              width: width * 0.313,
              height: width * 0.092,
              child: const DecoratedBox(decoration: ShapeDecoration(color: Colors.black, shape: StadiumBorder())),
            ),
            Positioned(
              bottom: width * 0.022,
              left: (width - width * 0.36) / 2,
              width: width * 0.36,
              height: width * 0.013,
              child: DecoratedBox(decoration: ShapeDecoration(color: Colors.white.withValues(alpha: 0.85), shape: const StadiumBorder())),
            ),
          ],
          // A faint gloss across the glass.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(-1, -1),
                end: const Alignment(0.2, 0.1),
                colors: [Colors.white.withValues(alpha: 0.06), Colors.white.withValues(alpha: 0)],
              ),
            ),
          ),
        ],
      ),
    );
    final shadow = BoxShadow(color: Colors.black.withValues(alpha: 0.55), blurRadius: width * 0.12, offset: Offset(0, width * 0.06));
    if (!iphone) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(screenR), boxShadow: [shadow]),
        child: Stack(
          fit: StackFit.expand,
          children: [
            glass,
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(screenR),
                border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: width * 0.004),
              ),
            ),
          ],
        ),
      );
    }
    final bz = width * _bezel, bd = width * _band;
    final bodyW = width + 2 * (bz + bd), bodyH = height + 2 * (bz + bd);
    final bodyR = screenR + bz + bd;
    Widget button(double top, double len, {required bool left, double thick = 1}) => Positioned(
      top: bodyH * top,
      height: bodyH * len,
      left: left ? -bd * 0.55 : null,
      right: left ? null : -bd * 0.55,
      width: bd * 1.2 * thick,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(bd),
          gradient: LinearGradient(
            begin: left ? Alignment.centerLeft : Alignment.centerRight,
            end: left ? Alignment.centerRight : Alignment.centerLeft,
            colors: const [Color(0xFF77756F), Color(0xFF2B2A28)],
          ),
        ),
      ),
    );
    return SizedBox(
      width: bodyW,
      height: bodyH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          button(0.165, 0.036, left: true), // Action button
          button(0.232, 0.066, left: true), // volume up
          button(0.315, 0.066, left: true), // volume down
          button(0.262, 0.105, left: false), // side button
          button(0.56, 0.062, left: false, thick: 0.75), // Camera Control
          // Titanium band.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(bodyR),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF9C9A95), Color(0xFF45443F), Color(0xFF262523), Color(0xFF45443F), Color(0xFFA9A7A2)],
                  stops: [0, 0.22, 0.5, 0.78, 1],
                ),
                boxShadow: [shadow],
              ),
            ),
          ),
          // The black border around the glass.
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(bd),
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFF040405), borderRadius: BorderRadius.circular(bodyR - bd)),
              ),
            ),
          ),
          Positioned(left: bz + bd, top: bz + bd, width: width, height: height, child: glass),
        ],
      ),
    );
  }
}

/// iPhone status bar over the shot's top safe area: 9:41, signal, Wi-Fi and
/// a full battery, in white (the game's ground is dark).
class _StatusBarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cy = w * 0.073; // level with the Dynamic Island's middle
    final white = Paint()..color = Colors.white;
    final time = TextPainter(
      text: TextSpan(
        text: '9:41',
        style: TextStyle(fontFamily: appFontFamily, fontWeight: FontWeight.w800, fontSize: w * 0.044, color: Colors.white, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    time.paint(canvas, Offset(w * 0.165 - time.width / 2, cy - time.height / 2));
    // Signal: four rising bars.
    final bw = w * 0.0095, gap = w * 0.004;
    var x = w * 0.705;
    for (var i = 0; i < 4; i++) {
      final bh = w * (0.012 + i * 0.0055);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, cy + w * 0.016 - bh, bw, bh), Radius.circular(bw * 0.35)), white);
      x += bw + gap;
    }
    // Wi-Fi: three arcs and a dot.
    final wc = Offset(w * 0.792, cy + w * 0.015);
    final arc = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.0062
      ..strokeCap = StrokeCap.round;
    for (final r in [w * 0.0115, w * 0.0215]) {
      canvas.drawArc(Rect.fromCircle(center: wc, radius: r), -math.pi * 0.75, math.pi * 0.5, false, arc);
    }
    final outer = Path()
      ..moveTo(wc.dx, wc.dy)
      ..arcTo(Rect.fromCircle(center: wc, radius: w * 0.0315), -math.pi * 0.75, math.pi * 0.5, false)
      ..close();
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        outer,
        Path()..addOval(Rect.fromCircle(center: wc, radius: w * 0.026)),
      ),
      white,
    );
    canvas.drawCircle(wc.translate(0, -w * 0.0035), w * 0.0045, white);
    // Battery.
    final br = Rect.fromLTWH(w * 0.835, cy - w * 0.0145, w * 0.062, w * 0.029);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(br, Radius.circular(w * 0.009)),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.0028,
      )
      ..drawRRect(RRect.fromRectAndRadius(br.deflate(w * 0.004), Radius.circular(w * 0.006)), white)
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(br.right + w * 0.003, cy - w * 0.005, w * 0.004, w * 0.01), Radius.circular(w * 0.002)),
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
  }

  @override
  bool shouldRepaint(_StatusBarPainter old) => false;
}

/// One store card.
class _PremiumCard extends StatelessWidget {
  const _PremiumCard({
    required this.shot,
    required this.title,
    required this.subtitle,
    required this.lang,
    required this.index,
    required this.tiles,
    required this.accent,
    this.iphone = false,
  });

  final ui.Image shot;
  final String title;
  final String subtitle;
  final String lang;
  final int index;
  final bool iphone;
  final TileRenderer tiles;
  final TileRenderer accent;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width, h = size.height;
    final dir = _dir(lang);
    final (fam, vars) = _captionFont(lang);
    final (subFam, subVars) = _subFont(lang);
    final aspect = shot.width / shot.height;

    // Caption block.
    final top = h * 0.045;
    final titleMaxH = h * 0.135;
    final (titleText, titleSize) = _fitTitle(
      title,
      TextStyle(fontFamily: fam, fontVariations: vars, height: 1.08, letterSpacing: 0.2),
      w * 0.105,
      w * 0.86,
      titleMaxH,
      2,
      dir,
    );
    final titleLines = '\n'.allMatches(titleText).length + 1;
    final titleH = titleSize * 1.08 * math.max(titleLines, 1) + titleSize * 0.2;
    final subSize = w * 0.04;
    final subH = subtitle.isEmpty ? 0.0 : subSize * 2.3;
    final captionBottom = top + titleH + (subtitle.isEmpty ? 0 : h * 0.014 + subH);

    // Phone under it, as large as the rest of the card allows.
    final avail = h - captionBottom - h * 0.05 - h * 0.035;
    var pw = avail * aspect;
    if (pw > w * 0.78) pw = w * 0.78;
    final ph = pw / aspect;
    final px = (w - pw) / 2, py = captionBottom + h * 0.035 + (avail - ph) / 2;
    final glow = Offset(w / 2, py + ph * 0.45);

    final word = _popWords[_wordLang(lang)]![index];
    final letters = word.split('');
    final t = w * 0.15;
    final rnd = math.Random(index * 7 + 3);
    final bgLetters = 'AEIKLMNORSTU';

    return Directionality(
      textDirection: dir,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(child: CustomPaint(painter: _GroundPainter(glow: glow))),
          // Out-of-focus tiles behind everything, for depth.
          for (final (i, (x, y, s)) in const [
            (-0.06, 0.26, 0.22),
            (0.86, 0.16, 0.18),
            (0.82, 0.74, 0.24),
            (-0.04, 0.84, 0.2),
            (0.42, 0.97, 0.16),
          ].indexed)
            Positioned(
              left: w * x,
              top: h * y,
              child: _tile(
                i.isEven ? tiles : accent,
                bgLetters[(rnd.nextInt(bgLetters.length))],
                w * s,
                (rnd.nextDouble() - 0.5) * 0.9,
                blur: w * 0.012,
                opacity: 0.5,
              ),
            ),
          // Caption.
          Positioned(
            left: w * 0.05,
            right: w * 0.05,
            top: top,
            height: titleH,
            child: Center(
              child: _GiltTitle(titleText, size: titleSize, family: fam, vars: vars, dir: dir),
            ),
          ),
          if (subtitle.isNotEmpty)
            Positioned(
              left: w * 0.04,
              right: w * 0.04,
              top: top + titleH + h * 0.014,
              height: subH,
              child: Center(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: subSize * 1.0, vertical: subSize * 0.38),
                  decoration: BoxDecoration(
                    color: GameLook.ink.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(subH),
                    border: Border.all(color: GameLook.gold.withValues(alpha: 0.85), width: w * 0.004),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      textDirection: dir,
                      style: TextStyle(
                        fontFamily: subFam,
                        fontVariations: subVars,
                        fontWeight: FontWeight.w800,
                        fontSize: subSize,
                        height: 1.15,
                        color: GameLook.goldPale,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(left: px - _Phone.margin(pw, iphone), top: py - _Phone.margin(pw, iphone), child: _Phone(shot: shot, width: pw, iphone: iphone)),
          // Tiles breaking out over the phone's lower corner: a short word
          // on a gentle arc, off to the right on even cards, the left on odd.
          for (final (i, l) in letters.indexed)
            Positioned(
              left: index.isEven
                  ? px + pw - t * (letters.length - i) * 0.98 + t * 0.45
                  : px - t * 0.45 + i * t * 0.98,
              top: py + ph - t * 0.62 + (index.isEven ? (letters.length - 1 - i) : i) * -t * 0.16,
              child: _tile(i.isEven ? tiles : accent, l, t, (i.isEven ? -1 : 1) * (0.07 + 0.04 * (i % 2))),
            ),
        ],
      ),
    );
  }
}

/// Header, search and feature pictures: logo-less, the tagline in the gilt
/// face between phones, tiles spelling the game's name.
class _PremiumBanner extends StatelessWidget {
  const _PremiumBanner({
    required this.shots,
    required this.tagline,
    required this.lang,
    required this.kind,
    required this.tiles,
    required this.accent,
  });
  final List<ui.Image> shots;
  final String tagline;
  final String lang;
  final String kind;
  final TileRenderer tiles;
  final TileRenderer accent;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width, h = size.height;
    final dir = _dir(lang);
    final (fam, vars) = _captionFont(lang);
    final search = kind == 'search';
    final narrow = kind == 'feature';
    // "HARF" and "KOMBO" in game tiles: the name, as the app's logo spells it.
    final t = search ? h * 0.11 : (narrow ? h * 0.15 : h * 0.13);
    Widget row(String word, TileRenderer r, double angle) => Row(
      textDirection: TextDirection.ltr,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, l) in word.split('').indexed)
          Padding(padding: EdgeInsets.symmetric(horizontal: t * 0.04), child: _tile(r, l, t, angle * (i.isEven ? 1 : -1))),
      ],
    );
    final maxTitleW = search ? w * 0.8 : (narrow ? w * 0.4 : w * 0.42);
    final (tt, ts) = _fitTitle(
      tagline,
      TextStyle(fontFamily: fam, fontVariations: vars, height: 1.08),
      search ? h * 0.075 : h * 0.085,
      maxTitleW,
      h * 0.22,
      2,
      dir,
    );
    final title = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row('HARF', tiles, 0.05),
        SizedBox(height: t * 0.12),
        row('KOMBO', accent, 0.05),
        SizedBox(height: h * 0.04),
        _GiltTitle(tt, size: ts, family: fam, vars: vars, dir: dir),
      ],
    );
    final glow = Offset(w / 2, search ? h * 0.6 : h * 0.5);
    if (!search) {
      final ph = h * 1.0;
      final pw = ph * shots[0].width / shots[0].height;
      return Directionality(
        textDirection: dir,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(child: CustomPaint(painter: _GroundPainter(glow: glow))),
            Positioned(left: w * (narrow ? 0.02 : 0.06), top: h * 0.12, child: Transform.rotate(angle: -0.06, child: _Phone(shot: shots[0], width: pw, iphone: !narrow))),
            Positioned(right: w * (narrow ? 0.02 : 0.06), top: h * 0.18, child: Transform.rotate(angle: 0.06, child: _Phone(shot: shots[1], width: pw, iphone: !narrow))),
            Center(child: title),
          ],
        ),
      );
    }
    final ph = h * 0.72;
    final pw = ph * shots[0].width / shots[0].height;
    return Directionality(
      textDirection: dir,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(child: CustomPaint(painter: _GroundPainter(glow: glow))),
          Positioned(left: 0, right: 0, top: h * 0.04, child: Center(child: title)),
          Positioned(
            left: 0,
            right: 0,
            top: h * 0.5,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, s) in shots.indexed) ...[
                  if (i > 0) SizedBox(width: w * 0.035),
                  Padding(
                    padding: EdgeInsets.only(top: i == 1 ? 0 : h * 0.05),
                    child: _Phone(shot: s, width: pw, iphone: true),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// App Preview layers, 443x960 logical at 2x (886x1920): the ground with the
/// phone whose glass is cut out (the footage plays through it), a caption
/// layer per scene, and the opening and closing cards.
abstract final class _VideoLayout {
  static const size = Size(443, 960);
  static const footageAspect = 886 / 1920;
  static double get captionTop => size.height * 0.05;
  static double get captionH => size.height * 0.15;
  static Rect get screen {
    final w = size.width, h = size.height;
    final top = captionTop + captionH + h * 0.02;
    final avail = h - top - h * 0.05;
    var pw = avail * footageAspect;
    if (pw > w * 0.8) pw = w * 0.8;
    final ph = pw / footageAspect;
    return Rect.fromLTWH((w - pw) / 2, top + (avail - ph) / 2, pw, ph);
  }
}

class _HolePainter extends CustomPainter {
  const _HolePainter(this.rect);
  final Rect rect;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(_Phone.screenRadius(rect.width, false))),
    Paint()..blendMode = BlendMode.clear,
  );

  @override
  bool shouldRepaint(_HolePainter old) => old.rect != rect;
}

class _VideoGround extends StatelessWidget {
  const _VideoGround({required this.blank, required this.word, required this.tiles, required this.accent});
  final ui.Image blank;
  final String word;
  final TileRenderer tiles;
  final TileRenderer accent;

  @override
  Widget build(BuildContext context) {
    final w = _VideoLayout.size.width, h = _VideoLayout.size.height;
    final s = _VideoLayout.screen;
    final t = w * 0.14;
    final letters = word.split('');
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fill(child: CustomPaint(painter: _GroundPainter(glow: s.center))),
        for (final (i, (x, y, z, l, a)) in const [
          (-0.07, 0.3, 0.22, 'E', -0.3),
          (0.86, 0.22, 0.18, 'K', 0.35),
          (0.83, 0.78, 0.22, 'R', -0.2),
          (-0.05, 0.86, 0.2, 'A', 0.25),
        ].indexed)
          Positioned(
            left: w * x,
            top: h * y,
            child: _tile(i.isEven ? tiles : accent, l, w * z, a, blur: w * 0.012, opacity: 0.5),
          ),
        Positioned(left: s.left, top: s.top, child: _Phone(shot: blank, width: s.width)),
        Positioned.fill(child: CustomPaint(painter: _HolePainter(s))),
        for (final (i, l) in letters.indexed)
          Positioned(
            left: s.right - t * (letters.length - i) * 0.98 + t * 0.5,
            top: s.bottom - t * 0.55 - (letters.length - 1 - i) * t * 0.16,
            child: _tile(i.isEven ? tiles : accent, l, t, (i.isEven ? -1 : 1) * (0.07 + 0.04 * (i % 2))),
          ),
      ],
    );
  }
}

class _VideoCaption extends StatelessWidget {
  const _VideoCaption({required this.text, required this.lang});
  final String text;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final w = _VideoLayout.size.width;
    final dir = _dir(lang);
    final (fam, vars) = _captionFont(lang);
    final (tt, ts) = _fitTitle(
      text,
      TextStyle(fontFamily: fam, fontVariations: vars, height: 1.08, letterSpacing: 0.2),
      w * 0.1,
      w * 0.88,
      _VideoLayout.captionH,
      2,
      dir,
    );
    return Directionality(
      textDirection: dir,
      child: Stack(
        children: [
          Positioned(
            left: w * 0.04,
            right: w * 0.04,
            top: _VideoLayout.captionTop,
            height: _VideoLayout.captionH,
            child: Center(child: _GiltTitle(tt, size: ts, family: fam, vars: vars, dir: dir)),
          ),
        ],
      ),
    );
  }
}

/// Opening and closing card: the name in game tiles and the tagline; the
/// closing one adds the languages line.
class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.tagline, required this.lang, required this.tiles, required this.accent, this.note});
  final String tagline;
  final String lang;
  final String? note;
  final TileRenderer tiles;
  final TileRenderer accent;

  @override
  Widget build(BuildContext context) {
    final w = _VideoLayout.size.width, h = _VideoLayout.size.height;
    final dir = _dir(lang);
    final (fam, vars) = _captionFont(lang);
    final (subFam, subVars) = _subFont(lang);
    final (tt, ts) = _fitTitle(
      tagline,
      TextStyle(fontFamily: fam, fontVariations: vars, height: 1.08),
      w * 0.1,
      w * 0.86,
      h * 0.16,
      2,
      dir,
    );
    final t = w * 0.15;
    Widget row(String word, TileRenderer r) => Row(
      textDirection: TextDirection.ltr,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, l) in word.split('').indexed)
          Padding(padding: EdgeInsets.symmetric(horizontal: t * 0.04), child: _tile(r, l, t, 0.05 * (i.isEven ? 1 : -1))),
      ],
    );
    return Directionality(
      textDirection: dir,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _GroundPainter(glow: Offset(w / 2, h * 0.45)))),
          for (final (i, (x, y, z, l, a)) in const [
            (-0.07, 0.12, 0.24, 'W', -0.3),
            (0.84, 0.2, 0.2, 'O', 0.35),
            (0.8, 0.8, 0.24, 'R', -0.2),
            (-0.05, 0.84, 0.22, 'D', 0.25),
          ].indexed)
            Positioned(
              left: w * x,
              top: h * y,
              child: _tile(i.isEven ? tiles : accent, l, w * z, a, blur: w * 0.012, opacity: 0.5),
            ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row('HARF', tiles),
                SizedBox(height: t * 0.14),
                row('KOMBO', accent),
                SizedBox(height: h * 0.045),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: w * 0.06),
                  child: _GiltTitle(tt, size: ts, family: fam, vars: vars, dir: dir),
                ),
                if (note != null) ...[
                  SizedBox(height: h * 0.03),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: w * 0.045, vertical: w * 0.018),
                    margin: EdgeInsets.symmetric(horizontal: w * 0.05),
                    decoration: BoxDecoration(
                      color: GameLook.ink.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(w),
                      border: Border.all(color: GameLook.gold.withValues(alpha: 0.85), width: w * 0.004),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        note!,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: subFam,
                          fontVariations: subVars,
                          fontWeight: FontWeight.w800,
                          fontSize: w * 0.042,
                          color: GameLook.goldPale,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  final on = Platform.environment['STORE_PREMIUM'] == '1';
  final videoLayers = Platform.environment['PREMIUM_VIDEO'] == '1';
  final langs = (Platform.environment['PREMIUM_LANGS'] ?? 'en,tr').split(',');
  final devices = (Platform.environment['PREMIUM_DEVICES'] ?? 'iphone-6.9,iphone-6.3,play-telefon').split(',');
  final banners = Platform.environment['PREMIUM_BANNERS'] != '0';
  final fontsDir = Platform.environment['STORE_FONTS'];
  final captionsPath = Platform.environment['CAPTIONS_JSON'] ?? 'docs/store/captions.json';

  late Map<String, dynamic> captions;
  late Map<String, int> allScores;

  setUpAll(() async {
    if (!on) return;
    await loadAppFonts();
    await AssetIndex.load();
    await TileArt.load();
    if (fontsDir != null) {
      for (final (family, file) in const [
        ('CapRubik', 'Rubik-var.ttf'),
        ('CapJP', 'NotoSansJP-var.ttf'),
        ('CapKR', 'NotoSansKR-var.ttf'),
        ('CapTC', 'NotoSansTC-var.ttf'),
      ]) {
        final f = File('$fontsDir/$file');
        if (!f.existsSync()) continue;
        final bytes = f.readAsBytesSync();
        await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
      }
    }
    captions = jsonDecode(File(captionsPath).readAsStringSync()) as Map<String, dynamic>;
    allScores = {
      for (final code in ['de', 'en', 'tr']) ...BalanceConfig.defaultsFor(WordLanguage.byCode(code)!).letterScores,
    };
  });

  TileRenderer renderers(Palette p) => TileRenderer(palette: p, style: TileStyle.byId('classic'), scores: allScores);

  Future<ui.Image> load(WidgetTester tester, String path) async => (await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
    return (await codec.getNextFrame()).image;
  }))!;

  Future<void> render(WidgetTester tester, Size logical, double dpr, Widget child, String outPath) async {
    tester.view.physicalSize = logical * dpr;
    tester.view.devicePixelRatio = dpr;
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MediaQuery(
          data: MediaQueryData(size: logical, devicePixelRatio: dpr),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: DefaultTextStyle(style: const TextStyle(fontFamily: appFontFamily), child: child),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: dpr);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(outPath)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
      img.dispose();
    });
  }

  // App Preview layers per caption language, into build/premium_video/<lang>/:
  // ground.png (glass cut out), cap_0..3.png, intro.png, outro.png and
  // layout.json; tool/store/premium_video.py lays the footage under them.
  for (final lang in langs) {
    testWidgets('premium video layers $lang', skip: !on || !videoLayers, (tester) async {
      addTearDown(tester.view.reset);
      final cap = captions[lang] as Map<String, dynamic>;
      final cards = [for (final c in cap['cards'] as List) (c[0] as String, c[1] as String)];
      final tiles = renderers(Palettes.light), accent = renderers(Palettes.light.accentTiles);
      final out = 'build/premium_video/$lang';
      const dpr = 2.0;
      final blank = (await tester.runAsync(() async {
        final rec = ui.PictureRecorder();
        Canvas(rec);
        return rec.endRecording().toImage(886, 1920);
      }))!;
      final word = _popWords[_wordLang(lang)]![0];
      await render(tester, _VideoLayout.size, dpr, _VideoGround(blank: blank, word: word, tiles: tiles, accent: accent), '$out/ground.png');
      for (final (i, text) in [cards[0].$1, cards[1].$2, cards[2].$1, cards[4].$1].indexed) {
        await render(tester, _VideoLayout.size, dpr, _VideoCaption(text: text, lang: lang), '$out/cap_$i.png');
      }
      final tagline = cap['tagline'] as String;
      await render(tester, _VideoLayout.size, dpr, _VideoCard(tagline: tagline, lang: lang, tiles: tiles, accent: accent), '$out/intro.png');
      await render(
        tester,
        _VideoLayout.size,
        dpr,
        _VideoCard(tagline: tagline, lang: lang, tiles: tiles, accent: accent, note: cards[6].$2),
        '$out/outro.png',
      );
      final r = _VideoLayout.screen;
      File('$out/layout.json').writeAsStringSync(
        jsonEncode({
          'size': [886, 1920],
          'screen': [r.left * dpr, r.top * dpr, r.width * dpr, r.height * dpr],
          'word_lang': _wordLang(lang),
        }),
      );
      blank.dispose();
    });
  }

  for (final lang in langs) {
    testWidgets('premium cards $lang', skip: !on, timeout: const Timeout(Duration(minutes: 10)), (tester) async {
      addTearDown(tester.view.reset);
      final cap = captions[lang] as Map<String, dynamic>?;
      if (cap == null) fail('no captions for $lang in $captionsPath');
      final cards = [for (final c in cap['cards'] as List) (c[0] as String, c[1] as String)];
      final wl = _wordLang(lang);
      final tiles = renderers(Palettes.light), accent = renderers(Palettes.light.accentTiles);
      for (final (device, logical, dpr) in const [
        ('iphone-6.9', Size(440, 956), 3.0),
        ('iphone-6.3', Size(402, 874), 3.0),
        ('play-telefon', Size(414, 736), 3.0),
      ]) {
        if (!devices.contains(device)) continue;
        for (final (i, shotName) in _shots.indexed) {
          final shot = await load(tester, 'docs/magaza-ham/$wl/$device/$shotName.png');
          final (title, sub) = cards[i];
          await render(
            tester,
            logical,
            dpr,
            _PremiumCard(shot: shot, title: title, subtitle: sub, lang: lang, index: i, tiles: tiles, accent: accent, iphone: device.startsWith('iphone')),
            'docs/magaza-premium/$lang/$device/${(i + 1).toString().padLeft(2, '0')}-$shotName.png',
          );
          shot.dispose();
        }
      }
      if (!banners) return;
      final kinds = (Platform.environment['PREMIUM_BANNER_KINDS'] ?? 'header,search,feature').split(',');
      for (final (kind, logical, name) in const [
        ('header', Size(1280, 1646 / 3), '08-urun-sayfasi-baslik-3840x1646'),
        ('search', Size(1280, 2560 / 3), '09-arama-sonucu-3840x2560'),
        ('feature', Size(1024 / 3, 500 / 3), '10-play-one-cikan-gorsel-1024x500'),
      ]) {
        if (!kinds.contains(kind)) continue;
        final shots = [
          for (final s in kind == 'search' ? ['4_gunluk_bulmaca', '2_oyun', '3_kombo'] : ['2_oyun', '3_kombo'])
            await load(tester, 'docs/magaza-ham/$wl/iphone-6.9/$s.png'),
        ];
        await render(
          tester,
          logical,
          3,
          _PremiumBanner(shots: shots, tagline: cap['tagline'] as String, lang: lang, kind: kind, tiles: tiles, accent: accent),
          'docs/magaza-premium/$lang/$name.png',
        );
        for (final s in shots) {
          s.dispose();
        }
      }
    });
  }
}
