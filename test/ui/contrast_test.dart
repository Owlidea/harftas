import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/core/model/game_state.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/ui/components/hero.dart';
import 'package:harfblok/ui/components/reward_badges.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:harfblok/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Text in shared colours as it is composited on screen, beyond the
/// palette's own pairs. The Play card and the reward badges are read from
/// the built widgets (the first test).
Map<String, (Color, Color)> _onScreen(Palette p, {required bool dark}) {
  final hammer = powerupColorOf(p, PowerupType.hammer, dark: dark);
  return {
    // Power-up colours double as text on a surface (the gift sheet's amount).
    for (final t in PowerupType.values) 'powerup ${t.name}/surface': (powerupColorOf(p, t, dark: dark), p.surface),
    // The shop's free row: its subtitle on the hammer tint, 10% over the
    // screen's background (store_screen _FreeRow).
    'free row muted/hammer tint': (p.inkMuted, Color.alphaBlend(hammer.withValues(alpha: 0.10), p.background)),
    // On the board (test/ui/word_label_test.dart checks the game draws
    // these): the combo's '×N' over its outline in the board colour, and the
    // drag's '+N' in white on its bubble, as the word pills.
    "'×N' combo/board": (WordLabel.legible(p.highlight, p.board), p.board),
    "drag '+N'/its bubble": (p.onAccent, WordLabel.legible(p.highlight, p.onAccent)),
  };
}

/// Spec 11: text contrast >= 4.5:1 for every theme / mode / CVD palette.
void main() {
  // The power-ups' colours tell them apart (their icons when the art is
  // missing, the missions' rewards, the gift sheet): the theme's accent,
  // which the refresh wears, used to be the hammer's amber in Amber.
  test('the three power-up colours stay apart in hue in every theme, mode and colour-blind palette', () {
    for (final t in ThemeDef.all) {
      for (final dark in [false, true]) {
        for (final cb in [false, true]) {
          final p = t.resolve(dark: dark, colorBlind: cb);
          final at = '${t.id} dark=$dark colorBlind=$cb';
          final c = {for (final type in PowerupType.values) type: powerupColorOf(p, type, dark: dark)};
          for (final (a, b) in [
            (PowerupType.refresh, PowerupType.hammer),
            (PowerupType.refresh, PowerupType.joker),
            (PowerupType.hammer, PowerupType.joker),
          ]) {
            expect(hueGap(c[a]!, c[b]!), greaterThanOrEqualTo(powerupHueGap), reason: '$at ${a.name}/${b.name}');
          }
          // The refresh keeps the theme's accent wherever that is apart.
          final apart = [
            PowerupType.hammer,
            PowerupType.joker,
          ].every((o) => hueGap(p.accent, powerupColorOf(p, o, dark: dark)) >= powerupHueGap);
          if (apart) expect(c[PowerupType.refresh], p.accent, reason: at);
          if (t.id == 'amber' && !cb) expect(c[PowerupType.refresh], isNot(p.accent), reason: at);
        }
      }
    }
  });

  // The Play card and the reward badges as built, on what they are drawn
  // on: a faded subtitle or a dimmer badge cannot come back unnoticed.
  testWidgets('the Play card, the reward badges and the gold marks keep their contrast as drawn', (tester) async {
    for (final t in ThemeDef.all) {
      for (final dark in [false, true]) {
        for (final cb in [false, true]) {
          final p = t.resolve(dark: dark, colorBlind: cb);
          final at = '${t.id} dark=$dark colorBlind=$cb';
          late Color gold;
          await tester.pumpWidget(
            MaterialApp(
              // A fresh app per palette: no theme animation from the last one.
              key: ValueKey(at),
              theme: AppTheme.build(
                palette: p,
                brightness: dark ? Brightness.dark : Brightness.light,
                tileStyle: TileStyle.all.first,
                reduceMotion: true,
              ),
              locale: const Locale('tr'),
              supportedLocales: L10n.supportedLocales,
              localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
              home: Material(
                child: Column(
                  children: [
                    HeroButton(title: 'Oyna', subtitle: 'Yeni oyun', onTap: () {}),
                    // Unfilled: on a surface (sheets, outlined buttons) or on
                    // an accent fill (the shop's CTA pill).
                    const AdBadge(key: ValueKey('ad')),
                    const AdBadge(key: ValueKey('adOnAccent'), onAccent: true),
                    const PremiumBadge(key: ValueKey('premium')),
                    Builder(
                      builder: (context) {
                        gold = PremiumColors.goldOnSurface(context);
                        return const SizedBox();
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
          Finder inBadge(String key, Type type) =>
              find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(type));
          Color ink(Finder text) => tester.widget<Text>(text).style!.color!;
          Color badge(String key) => ink(inBadge(key, Text));
          // The Premium badge brings its own navy capsule.
          final navy =
              (tester.widget<Container>(inBadge('premium', Container).first).decoration! as BoxDecoration).color!;
          // The colour each text is drawn in, and what it is drawn on.
          final shown = <String, (Color, Color)>{
            // Both ends of the card's gradient: the light one is the hard
            // one in light mode, the dark one in dark mode.
            for (final (i, end) in HeroButton.gradient(p, dark: dark).indexed) ...{
              'hero title/gradient $i': (ink(find.text('Oyna')), end),
              'hero subtitle/gradient $i': (ink(find.text('Yeni oyun')), end),
            },
            'AdBadge/surface': (badge('ad'), p.surface),
            'AdBadge on accent/accent': (badge('adOnAccent'), p.accent),
            'PremiumBadge/its fill': (badge('premium'), navy),
          };
          for (final MapEntry(key: what, value: (fg, bg)) in shown.entries) {
            expect(contrast(Color.alphaBlend(fg, bg), bg), greaterThanOrEqualTo(4.5), reason: '$at $what');
          }
          // Crowns and check marks carry no text of their own: 3:1 (WCAG
          // 1.4.11). The light gold is too weak for small text.
          expect(contrast(gold, p.surface), greaterThanOrEqualTo(3), reason: '$at gold mark/surface');
        }
      }
    }
  });

  for (final t in ThemeDef.all) {
    for (final dark in [false, true]) {
      for (final cb in [false, true]) {
        test('${t.id} dark=$dark colorBlind=$cb', () {
          final p = t.resolve(dark: dark, colorBlind: cb);
          final pairs = <String, (Color, Color)>{
            'ink/background': (p.ink, p.background),
            'ink/surface': (p.ink, p.surface),
            'muted/background': (p.inkMuted, p.background),
            'muted/surface': (p.inkMuted, p.surface),
            'onAccent/accent': (p.onAccent, p.accent),
            'tileInk/tile': (p.tileInk, p.tile),
            'tileScore/tile': (p.tileScore, p.tile),
            'tileInk/joker': (p.tileInk, p.joker),
            ..._onScreen(p, dark: dark),
          };
          for (final e in pairs.entries) {
            expect(contrast(e.value.$1, e.value.$2), greaterThanOrEqualTo(4.5), reason: e.key);
          }
          // Empty cells stay visible on the board (no text: a shade apart).
          expect(contrast(p.cellEmpty, p.board), greaterThanOrEqualTo(1.1), reason: 'cellEmpty/board');
        });
      }
    }
  }

  test("Premium's Royal theme is in the list, with its own ground and board in light and dark", () {
    final royal = ThemeDef.byId('royal');
    expect(royal.id, 'royal', reason: 'not the classic fallback');
    expect(ThemeDef.all.last, same(royal), reason: 'after the themes levels and streaks unlock');
    for (final dark in [false, true]) {
      final p = royal.resolve(dark: dark, colorBlind: false);
      final base = ThemeDef.byId('classic').resolve(dark: dark, colorBlind: false);
      expect(p.background, isNot(base.background), reason: 'dark=$dark');
      expect(p.board, isNot(base.board), reason: 'dark=$dark');
      // Its gold also reads as text on its ground (selected labels, links).
      expect(contrast(p.accent, p.background), greaterThanOrEqualTo(4.5), reason: 'accent/background dark=$dark');
    }
  });
}
