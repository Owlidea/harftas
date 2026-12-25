import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_model.dart';
import '../../config/app_info.dart';
import '../../l10n/app_localizations.dart';
import '../../config/asset_paths.dart';
import '../components/app_icon.dart';
import '../components/overlays.dart';
import '../components/widgets.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return AppScaffold(
      title: l.aboutTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s6),
          const Center(child: Logo(height: 72)),
          const SizedBox(height: Space.s3),
          Text(l.aboutVersion(AppInfo.version), textAlign: TextAlign.center, style: context.text.bodySmall),
          const SizedBox(height: Space.s6),
          Panel(child: Text(l.aboutDictionary, style: context.text.bodyLarge)),
          const SizedBox(height: Space.s3),
          Panel(child: Text(l.aboutDictionaryEn, style: context.text.bodyLarge)),
          const SizedBox(height: Space.s3),
          Panel(child: Text(l.aboutDictionaryDe, style: context.text.bodyLarge)),
          const SizedBox(height: Space.s4),
          SecondaryButton(
            label: l.aboutLicenses,
            onPressed: () => showLicensePage(
              context: context,
              applicationName: AppInfo.displayName,
              applicationVersion: AppInfo.version,
            ),
          ),
        ],
      ),
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  /// Opens a web page or a mail draft outside the app; true when something
  /// opened. Tests replace it.
  @visibleForTesting
  static Future<bool> Function(Uri url, {LaunchMode mode}) launch = launchUrl;

  /// Subject of the report-an-ad mail: what it is, then the app, its version
  /// and platform, for a support inbox shared by the studio's games. Nothing
  /// about the player.
  static String reportAdSubject(L10n l) {
    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => ' · iOS',
      TargetPlatform.android => ' · Android',
      _ => '',
    };
    return '${l.reportAdSubject} · ${AppInfo.displayName} ${AppInfo.version}$platform';
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final app = AppScope.of(context);
    final p = context.palette;
    return AppScaffold(
      title: l.privacy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s6),
          const Center(child: _ShieldBadge()),
          const SizedBox(height: Space.s5),
          Text(
            l.privacyHeadline,
            textAlign: TextAlign.center,
            style: context.text.headlineSmall!.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
          ),
          const SizedBox(height: Space.s2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s6),
            child: Text(
              l.privacyIntro,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(color: p.inkMuted, height: 1.4),
            ),
          ),
          const SizedBox(height: Space.s8),
          _InfoGroup(
            children: [
              _FactRow(icon: AppIconName.lock, title: l.privacyFactAccountTitle, body: l.privacyFactAccountBody),
              _FactRow(icon: AppIconName.tiles, title: l.privacyFactLocalTitle, body: l.privacyFactLocalBody),
              _FactRow(icon: AppIconName.info, title: l.privacyFactAdsTitle, body: l.privacyFactAdsBody),
              _FactRow(icon: AppIconName.store, title: l.privacyFactPurchasesTitle, body: l.privacyFactPurchasesBody),
            ],
          ),
          const SizedBox(height: Space.s6),
          Padding(
            padding: const EdgeInsets.only(left: Space.s1, bottom: Space.s2),
            child: Text(
              upperUi(context, l.privacyManage),
              style: context.text.labelSmall!.copyWith(color: p.inkMuted, letterSpacing: 1.2),
            ),
          ),
          FutureBuilder<bool>(
            future: app.services.consent.privacyOptionsRequired,
            builder: (context, snap) => _InfoGroup(
              children: [
                if (snap.data == true)
                  _LinkRow(
                    icon: AppIconName.settings,
                    title: l.privacyOptions,
                    subtitle: l.privacyOptionsSub,
                    onTap: app.services.consent.showPrivacyOptions,
                  ),
                // Apple 2.5.18: a way to report an inappropriate ad, wherever
                // the app has ads. A mail to support with only the subject
                // filled in.
                if (app.services.ads.supported)
                  _LinkRow(
                    icon: AppIconName.info,
                    title: l.reportAd,
                    subtitle: l.reportAdSub,
                    external: true,
                    onTap: () => unawaited(_mailSupport(context, subject: reportAdSubject(l))),
                  ),
                _LinkRow(
                  icon: AppIconName.book,
                  title: l.privacyFullPolicy,
                  subtitle: l.privacyFullPolicySub,
                  external: true,
                  onTap: () => unawaited(launch(Uri.parse(AppInfo.privacyUrl), mode: LaunchMode.externalApplication)),
                ),
                _LinkRow(
                  icon: AppIconName.share,
                  title: l.supportTitle,
                  subtitle: AppInfo.supportEmail,
                  external: true,
                  onTap: () => unawaited(_mailSupport(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens a mail draft to support, its [subject] filled in when given. Where no
/// mail app opens (none installed, or none set up), the address is copied and
/// a toast says so: the tap never does nothing.
Future<void> _mailSupport(BuildContext context, {String? subject}) async {
  final l = L10n.of(context);
  final mail = Uri(
    scheme: 'mailto',
    path: AppInfo.supportEmail,
    // encodeComponent: spaces reach the mail app as %20; a query map would send '+'.
    query: subject == null ? null : 'subject=${Uri.encodeComponent(subject)}',
  );
  var opened = false;
  try {
    opened = await PrivacyScreen.launch(mail);
  } on PlatformException {
    // No app handles mailto: copy the address below.
  }
  if (opened || !context.mounted) return;
  await Clipboard.setData(const ClipboardData(text: AppInfo.supportEmail));
  if (context.mounted) showGameToast(context, l.supportEmailCopied(AppInfo.supportEmail), icon: AppIconName.info);
}

/// Plain accent lock above the headline.
class _ShieldBadge extends StatelessWidget {
  const _ShieldBadge();

  @override
  Widget build(BuildContext context) =>
      ArtIcon(AppIconName.lock, size: 56, artScale: 1.2, color: context.palette.accent);
}

/// One surface, rows split by inset hairlines.
class _InfoGroup extends StatelessWidget {
  const _InfoGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.xl),
        border: Border.all(color: p.divider),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 60, color: p.divider),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _IconChip extends StatelessWidget {
  const _IconChip(this.icon);
  final AppIconName icon;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 28, child: AppIcon(icon, size: 22, color: context.palette.accent));
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.icon, required this.title, required this.body});
  final AppIconName icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(Space.s4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconChip(icon),
          const SizedBox(width: Space.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(body, style: context.text.bodySmall!.copyWith(color: p.inkMuted, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.external = false,
  });
  final AppIconName icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool external;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    void tap() {
      tapFeedback(context);
      onTap();
    }

    return Semantics(
      button: true,
      link: external,
      label: '$title. $subtitle',
      // excludeSemantics drops the InkWell's tap action: screen readers
      // activate the row through this one.
      onTap: tap,
      excludeSemantics: true,
      child: InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s3),
          child: Row(
            children: [
              _IconChip(icon),
              const SizedBox(width: Space.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w600)),
                    // Wraps rather than cut a sentence short at large text.
                    Text(subtitle, style: context.text.bodySmall!.copyWith(color: p.inkMuted)),
                  ],
                ),
              ),
              const SizedBox(width: Space.s2),
              Transform.rotate(
                angle: 3.1416, // back chevron turned to point right
                child: AppIcon(AppIconName.back, size: 16, color: p.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
