import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_model.dart';
import '../../config/app_info.dart';
import '../../config/asset_paths.dart';
import '../../core/model/game_state.dart';
import '../../core/text/turkish_text.dart';
import '../../l10n/app_localizations.dart';
import '../../services/haptics_service.dart';
import '../../core/config/balance_config.dart';
import '../game/tile_renderer.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_icon.dart';
import 'game_look.dart';

void tapFeedback(BuildContext context) {
  final app = AppScope.read(context);
  app.services.haptics.play(HapticKind.button);
  app.services.audio.play(SoundId.button);
}

/// The one main action of a screen.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailing,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppIconName? icon;

  /// A small tag after the label, such as a reward badge; it moves under the
  /// label when both do not fit on one line.
  final Widget? trailing;

  /// What screen readers say instead of [label]. The button hides its
  /// children from them, so a [trailing] badge needs its words here.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return GlossyButton(
      semanticsLabel: semanticsLabel ?? label,
      radius: 20,
      minHeight: 58,
      onTap: enabled
          ? () {
              tapFeedback(context);
              onPressed!();
            }
          : null,
      child: _ButtonContent(
        label: OutlinedText(label, size: 21, maxLines: 2),
        icon: icon == null ? null : AppIcon(icon!, color: Colors.white, size: 22),
        trailing: trailing,
      ),
    );
  }
}

/// Secondary action: outlined, same height.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailing,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppIconName? icon;

  /// See [PrimaryButton.trailing].
  final Widget? trailing;

  /// See [PrimaryButton.semanticsLabel].
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return GlossyButton(
      semanticsLabel: semanticsLabel ?? label,
      face: GameLook.parchment,
      lip: const Color(0xFFC29A57),
      radius: 20,
      minHeight: 52,
      onTap: enabled
          ? () {
              tapFeedback(context);
              onPressed!();
            }
          : null,
      child: _ButtonContent(
        label: Text(label, textAlign: TextAlign.center, style: GameLook.display(18, color: GameLook.brownInk)),
        icon: icon == null ? null : AppIcon(icon!, color: GameLook.brownInk, size: 20),
        trailing: trailing,
      ),
    );
  }
}

/// Icon and label, centred, with an optional [trailing] tag after them.
class _ButtonContent extends StatelessWidget {
  const _ButtonContent({required this.label, this.icon, this.trailing});
  final Widget label;
  final Widget? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final main = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: trailing == null ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: Space.s2)],
        Flexible(child: label),
      ],
    );
    if (trailing == null) return main;
    return LabelWithTag(label: main, tag: trailing!);
  }
}

/// [label] with a small [tag] (a reward badge) after it, centred. The tag
/// drops under the label when the two do not fit on one line, so a long
/// translation or large text wraps cleanly instead of squeezing the label.
class LabelWithTag extends StatelessWidget {
  const LabelWithTag({super.key, required this.label, required this.tag});
  final Widget label;
  final Widget tag;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    runAlignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: Space.s2,
    runSpacing: Space.s1,
    children: [label, tag],
  );
}

/// 44x44 minimum icon button.
class IconBtn extends StatelessWidget {
  const IconBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.badge,
    this.plate = false,
  });

  final AppIconName icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final Widget? badge;

  /// On a round gilt plate (top bars on the game ground).
  final bool plate;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.palette.ink;
    return Semantics(
      button: true,
      // Without [onPressed] it rests: dimmed, and read as unavailable.
      enabled: onPressed == null ? false : null,
      label: label,
      excludeSemantics: true,
      child: _Pressable(
        onTap: onPressed == null
            ? null
            : () {
                tapFeedback(context);
                onPressed!();
              },
        child: SizedBox.square(
          dimension: Space.touch + Space.s1,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (plate)
                Container(
                  width: Space.touch,
                  height: Space.touch,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF1C7A71), Color(0xFF0B3D38)],
                    ),
                    border: Border.fromBorderSide(BorderSide(color: GameLook.gold, width: 2)),
                    boxShadow: [
                      BoxShadow(color: GameLook.ink, spreadRadius: 1.5),
                      BoxShadow(color: Color(0x66000000), offset: Offset(0, 4), blurRadius: 6),
                    ],
                  ),
                ),
              AppIcon(icon, color: onPressed == null ? ink.withValues(alpha: 0.38) : ink, size: plate ? 22 : 24),
              if (badge != null) Positioned(right: 2, top: 2, child: badge!),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scale-down-on-press feedback without ripple clutter.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down && !context.reduceMotion ? 0.96 : 1,
        duration: Motion.pick,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Standard screen frame: background, safe area, centred max width, header.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.title,
    required this.child,
    this.actions = const [],
    this.showBack = true,
    this.scroll = true,
  });

  final String? title;
  final Widget child;
  final List<Widget> actions;
  final bool showBack;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Space.maxContentWidth),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screenGutter),
          child: child,
        ),
      ),
    );
    return Scaffold(
      backgroundColor: context.palette.background,
      body: GameBackdrop(
        child: SafeArea(
        child: Column(
          children: [
            if (title != null || showBack)
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.s2, Space.s2, Space.s2, 0),
                child: Row(
                  children: [
                    if (showBack)
                      IconBtn(
                        icon: AppIconName.back,
                        label: l.back,
                        plate: true,
                        onPressed: () => Navigator.of(context).maybePop(),
                      )
                    else
                      const SizedBox(width: Space.touch),
                    Expanded(
                      child: Semantics(
                        header: true,
                        label: title,
                        excludeSemantics: true,
                        child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(title ?? '', size: 28)),
                      ),
                    ),
                    if (actions.isEmpty) const SizedBox(width: Space.touch) else ...actions,
                  ],
                ),
              ),
            Expanded(
              child: scroll
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.only(top: Space.s1, bottom: Space.s6),
                      child: body,
                    )
                  : body,
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Rounded surface card.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(Space.s4), this.color});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => GiltPanel(padding: padding, fill: color, child: child);
}

/// Upper case by the rules of the UI language: Turkish maps i -> İ, English
/// i -> I (karar 29). Board letters do not go through this.
String upperUi(BuildContext context, String text) =>
    Localizations.localeOf(context).languageCode == 'tr' ? TurkishText.toUpper(text) : text.toUpperCase();

/// One decimal in the UI language's style: 1,5 in Turkish, 1.5 in English.
String decimal1(BuildContext context, double v) {
  final s = v.toStringAsFixed(1);
  return Localizations.localeOf(context).languageCode == 'tr' ? s.replaceAll('.', ',') : s;
}

/// "A, B veya C" / "A, B or C".
String orList(L10n l, List<String> items) =>
    items.length < 2 ? items.join() : '${items.sublist(0, items.length - 1).join(', ')} ${l.orWord} ${items.last}';

/// Lower case by the rules of the UI language (see [upperUi]).
String lowerUi(BuildContext context, String text) =>
    Localizations.localeOf(context).languageCode == 'tr' ? TurkishText.toLower(text) : text.toLowerCase();

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.s1, Space.s6, Space.s1, Space.s2),
    child: Semantics(
      header: true,
      child: Text(
        upperUi(context, text),
        style: GameLook.display(15, color: GameLook.goldPale, letterSpacing: 1.4).copyWith(
          shadows: const [Shadow(color: GameLook.ink, offset: Offset(0, 1.5))],
        ),
      ),
    ),
  );
}

class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this.height = 8});
  final double value;
  final double height;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.pill),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(color: p.surfaceAlt),
            FractionallySizedBox(
              widthFactor: value.clamp(0, 1),
              child: Container(color: p.accent),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip with icon + text.
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.icon, required this.text, this.highlight = false});
  final AppIconName icon;
  final String text;
  final bool highlight;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = highlight ? p.onAccent : p.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s1 + 2),
      decoration: BoxDecoration(
        gradient: highlight
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [GameLook.goldPale, GameLook.gold, GameLook.goldDeep],
              )
            : null,
        color: highlight ? null : const Color(0x59000000),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: highlight ? GameLook.ink : GameLook.gold.withValues(alpha: 0.7), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 16, color: fg),
          const SizedBox(width: Space.s1),
          // Shrinks instead of overflowing where a translation is longer than the slot.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                style: context.text.bodySmall!.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Logo: delivered SVG, or the placeholder built from real game tiles
/// ("HARF" ivory, "TAŞ" accent) that drop in one by one.
class Logo extends StatelessWidget {
  const Logo({super.key, this.height = 72, this.animate = false});
  final double height;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final path = dark ? AssetPaths.logoDark : AssetPaths.logoLight;
    if (AssetIndex.has(path)) {
      return SvgPicture.asset(path, height: height, semanticsLabel: AppInfo.displayName);
    }
    final p = context.palette;
    final style = context.appTheme.tileStyle;
    final scores = BalanceConfig.defaults.letterScores;
    final renderers = [
      TileRenderer(palette: p, style: style, scores: scores),
      TileRenderer(palette: p.accentTiles, style: style, scores: scores),
    ];
    final tile = height * 0.5;
    final gap = tile * 0.1;
    final move = animate && !context.reduceMotion;
    var index = 0;
    return Semantics(
      label: AppInfo.displayName,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var row = 0; row < AppInfo.logoLines.length; row++)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : gap),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final ch in AppInfo.logoLines[row].split(''))
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: gap / 2),
                      child: _LogoTile(
                        letter: ch,
                        size: tile,
                        renderer: renderers[row % 2],
                        delay: move ? index++ * 70 : -1,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LogoTile extends StatelessWidget {
  const _LogoTile({required this.letter, required this.size, required this.renderer, required this.delay});
  final String letter;
  final double size;
  final TileRenderer renderer;

  /// Entrance delay in ms; -1 = no animation.
  final int delay;

  @override
  Widget build(BuildContext context) {
    final tile = CustomPaint(size: Size.square(size), painter: _TilePainter(renderer, letter));
    if (delay < 0) return tile;
    final total = 420 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, (1 - t) * -size * 0.6), child: child),
      ),
      child: tile,
    );
  }
}

class _TilePainter extends CustomPainter {
  _TilePainter(this.renderer, this.letter);
  final TileRenderer renderer;
  final String letter;
  @override
  void paint(Canvas canvas, Size size) => renderer.draw(canvas, Offset.zero & size, letter: letter);
  @override
  bool shouldRepaint(_TilePainter old) => old.letter != letter || old.renderer != renderer;
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.text, this.asset, this.icon = AppIconName.info, this.action});
  final String text;
  final String? asset;
  final AppIconName icon;

  /// Optional call to action under the text (e.g. "Oyna").
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s10, horizontal: Space.s6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (asset != null && AssetIndex.has(asset!))
            SvgPicture.asset(asset!, height: 120)
          else
            AppIcon(icon, size: 56, color: p.accent),
          const SizedBox(height: Space.s5),
          Text(
            text,
            textAlign: TextAlign.center,
            style: context.text.bodyLarge!.copyWith(color: p.inkMuted, height: 1.45),
          ),
          if (action != null) ...[const SizedBox(height: Space.s6), SizedBox(width: 220, child: action)],
        ],
      ),
    );
  }
}

/// Settings-style row with optional trailing widget.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.title, this.subtitle, this.trailing, this.onTap, this.icon});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final AppIconName? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              tapFeedback(context);
              onTap!();
            },
      borderRadius: BorderRadius.circular(Radii.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: Space.s2),
          child: Row(
            children: [
              if (icon != null) ...[AppIcon(icon!, color: p.inkMuted, size: 22), const SizedBox(width: Space.s3)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.bodyLarge),
                    if (subtitle != null) Text(subtitle!, style: context.text.bodySmall),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// One distinct colour per powerup so they read apart at a glance.
Color powerupColor(BuildContext context, PowerupType type) =>
    powerupColorOf(context.palette, type, dark: Theme.of(context).brightness == Brightness.dark);

/// [powerupColor] in palette [p]. Also used as text on a surface (the gift
/// sheet's amount), so each one keeps 4.5:1 there in every theme, and the
/// three stay [powerupHueGap] apart in hue (test/ui/contrast_test.dart).
Color powerupColorOf(Palette p, PowerupType type, {required bool dark}) {
  final joker = dark ? const Color(0xFFC8B6FA) : const Color(0xFF6B4FC8);
  // Light: 5.5:1 on white (the old #B4690E was 4.2:1).
  final hammer = dark ? const Color(0xFFF2B35B) : const Color(0xFF9A5A0C);
  return switch (type) {
    // The theme's accent, unless it is near the hammer's amber or the
    // joker's violet (the game look's gold, Amber, Lavender): then teal.
    PowerupType.refresh =>
      hueGap(p.accent, hammer) >= powerupHueGap && hueGap(p.accent, joker) >= powerupHueGap
          ? p.accent
          : (dark ? const Color(0xFF6FE0D2) : Palettes.light.accent),
    PowerupType.joker => joker,
    PowerupType.hammer => hammer,
  };
}

/// How far apart in hue the power-ups' colours keep, in degrees.
const double powerupHueGap = 30;

/// The distance of [a] and [b] round the colour wheel, in degrees (0 to 180).
double hueGap(Color a, Color b) {
  final d = (HSVColor.fromColor(a).hue - HSVColor.fromColor(b).hue).abs();
  return d > 180 ? 360 - d : d;
}

AppIconName powerupIcon(PowerupType type) => switch (type) {
  PowerupType.refresh => AppIconName.powerupRefresh,
  PowerupType.joker => AppIconName.powerupJoker,
  PowerupType.hammer => AppIconName.powerupHammer,
};

String powerupName(L10n l, PowerupType type) => switch (type) {
  PowerupType.refresh => l.powerupRefresh,
  PowerupType.joker => l.powerupJoker,
  PowerupType.hammer => l.powerupHammer,
};

/// One line on what [type] does.
String powerupDescription(L10n l, PowerupType type) => switch (type) {
  PowerupType.refresh => l.powerupRefreshDesc,
  PowerupType.joker => l.powerupJokerDesc,
  PowerupType.hammer => l.powerupHammerDesc,
};

/// A power-up's full-colour 3D artwork, or its line icon in [color] (default
/// [powerupColor]) where the artwork is missing. Decorative: the label
/// beside it names the power-up.
class PowerupArt extends StatelessWidget {
  const PowerupArt(this.type, {super.key, this.size = 40, this.color});
  final PowerupType type;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final icon = powerupIcon(type);
    return Image.asset(
      AssetPaths.powerupArtwork(icon),
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => SizedBox.square(
        dimension: size,
        child: Center(
          child: AppIcon(icon, size: size * 0.7, color: color ?? powerupColor(context, type)),
        ),
      ),
    );
  }
}

/// A quiet text action below the main ones ("Satın almaları geri yükle"):
/// a muted label with no fill or border, on a 44 pt touch target, 45%
/// opacity while disabled. [busy]: its work is running; a small spinner
/// stands before the label (a still ring with reduce motion) and taps do
/// nothing meanwhile.
class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, required this.onPressed, this.icon, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final AppIconName? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onPressed != null && !busy;
    final lead = busy
        ? SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(
              value: context.reduceMotion ? 0.75 : null,
              strokeWidth: 2,
              color: p.inkMuted,
            ),
          )
        : (icon == null ? null : AppIcon(icon!, size: 18, color: p.inkMuted));
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: _Pressable(
        onTap: enabled
            ? () {
                tapFeedback(context);
                onPressed!();
              }
            : null,
        child: AnimatedOpacity(
          duration: Motion.pick,
          opacity: onPressed == null ? 0.45 : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.touch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (lead != null) ...[lead, const SizedBox(width: Space.s2)],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: context.text.labelLarge!.copyWith(color: p.inkMuted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
