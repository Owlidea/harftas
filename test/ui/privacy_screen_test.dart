// Reporting an ad (Apple 2.5.18). Wherever the app has ads, Settings →
// Gizlilik offers 'Uygunsuz bir reklamı bildir': a mail draft to support with
// only its subject filled in (what it is, the app, its version and platform;
// nothing about the player). Where there are no ads (the web build) the row
// is not there. Screen readers activate it like a tap. When no mail app
// opens, the support address is copied and a toast says so.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/consent_service.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/info_screens.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../helpers/app_rig.dart';

/// Consent where the law asks for it (EEA, UK, Switzerland): the privacy
/// screen offers the consent options row.
class _ConsentWithOptions implements ConsentService {
  @override
  Future<bool> gather() async => true;
  @override
  Future<bool> get privacyOptionsRequired async => true;
  @override
  Future<void> showPrivacyOptions() async {}
}

/// A privacy row is read as '{title}. {subtitle}'.
RegExp _rowLabel(String title) => RegExp('^${RegExp.escape(title)}\\. ');

void main() {
  setUpAll(() async {
    await loadAppFonts(); // the test font's square glyphs would overflow
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  /// Every URL the screen asked to open; [opens] decides what the platform
  /// answers (false: nothing opened, as on an iPhone without Mail).
  final launched = <Uri>[];
  late Future<bool> Function(Uri url) opens;
  setUp(() {
    launched.clear();
    opens = (_) async => true;
    PrivacyScreen.launch = (url, {mode = LaunchMode.platformDefault}) {
      launched.add(url);
      return opens(url);
    };
  });
  tearDown(() => PrivacyScreen.launch = launchUrl);

  /// The privacy screen in [lang], over [ads] and [consent]; [owner] has Premium.
  Future<AppModel> privacy(
    WidgetTester tester,
    AdsService ads, {
    String lang = 'tr',
    bool owner = false,
    ConsentService? consent,
  }) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = (await tester.runAsync(() => buildTestApp(ads: ads, consent: consent)))!;
    m.profile
      ..tutorialDone = true
      ..introSeen = true
      ..adsRemoved = owner;
    await tester.pumpWidget(HarfBlokApp(model: m, locale: Locale(lang)));
    await tester.pump(const Duration(milliseconds: 1500));
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(PrivacyScreen), findsOneWidget);
    return m;
  }

  /// The one semantics node of the row titled [title].
  Finder row(String title) => find.bySemanticsLabel(_rowLabel(title));

  Future<void> tapRow(WidgetTester tester, String title) async {
    await tester.ensureVisible(find.text(title));
    await tester.pump();
    await tester.tap(find.text(title));
    await tester.pump();
  }

  /// Lets a toast run out, so no timer outlives the test.
  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  for (final (lang, subject) in const [('tr', 'Reklam bildirimi'), ('en', 'Ad report'), ('de', 'Werbung melden')]) {
    testWidgets('$lang: with ads, the report row opens a mail to support with only the subject', (tester) async {
      final l = lookupL10n(Locale(lang));
      await privacy(tester, FakeAdsService(), lang: lang);
      expect(find.text(l.reportAd), findsOneWidget);
      expect(find.text(l.reportAdSub), findsOneWidget);

      await tapRow(tester, l.reportAd);
      expect(launched, hasLength(1));
      final mail = launched.single;
      expect(mail.scheme, 'mailto');
      expect(mail.path, AppInfo.supportEmail);
      // Only a subject: no body, no recipient besides support, nothing about the player.
      expect(mail.queryParameters.keys, ['subject']);
      // Tests run as Android.
      expect(mail.queryParameters['subject'], '$subject · Harf Kombo ${AppInfo.version} · Android');
      expect(PrivacyScreen.reportAdSubject(l), mail.queryParameters['subject']);
      // Spaces travel as %20: mail apps show a '+' literally.
      expect(mail.query, isNot(contains('+')));
      expect(mail.query, contains('%20'));
      // The mail opened: no toast.
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(l.supportEmailCopied(AppInfo.supportEmail)), findsNothing);
      await drain(tester);
    });
  }

  testWidgets('the report row sits under the consent options, above the policy and support rows', (tester) async {
    final l = lookupL10n(const Locale('tr'));
    await privacy(tester, FakeAdsService(), consent: _ConsentWithOptions());
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final report = top(l.reportAd);
    expect(report, greaterThan(top(l.privacyOptions)));
    expect(report, lessThan(top(l.privacyFullPolicy)));
    expect(report, lessThan(top(l.supportTitle)));
  });

  testWidgets('screen readers hear the row as a button and can open it', (tester) async {
    final semantics = tester.ensureSemantics();
    final l = lookupL10n(const Locale('tr'));
    await privacy(tester, FakeAdsService());
    await tester.ensureVisible(find.text(l.reportAd));
    await tester.pump();

    final node = tester.getSemantics(row(l.reportAd));
    expect(
      node,
      isSemantics(label: '${l.reportAd}. ${l.reportAdSub}', isButton: true, isLink: true, hasTapAction: true),
    );
    tester.semantics.tap(find.semantics.byLabel(_rowLabel(l.reportAd)));
    await tester.pump();
    expect(launched.single.queryParameters['subject'], PrivacyScreen.reportAdSubject(l));

    // The other rows too: the support row is a link screen readers can open.
    final support = tester.getSemantics(row(l.supportTitle));
    expect(support, isSemantics(isButton: true, isLink: true, hasTapAction: true));
    tester.semantics.tap(find.semantics.byLabel(_rowLabel(l.supportTitle)));
    await tester.pump();
    expect(launched.last, Uri(scheme: 'mailto', path: AppInfo.supportEmail));
    await drain(tester);
    semantics.dispose();
  });

  testWidgets('without ads (web): no report row; support is still there', (tester) async {
    final l = lookupL10n(const Locale('tr'));
    await privacy(tester, NoAdsService());
    expect(find.text(l.reportAd), findsNothing);
    expect(find.text(l.reportAdSub), findsNothing);
    expect(find.text(l.supportTitle), findsOneWidget);
    expect(find.text(l.privacyFullPolicy), findsOneWidget);
  });

  testWidgets('a Premium owner who saw ads before buying can still report one', (tester) async {
    final l = lookupL10n(const Locale('tr'));
    await privacy(tester, FakeAdsService(), owner: true);
    expect(find.text(l.reportAd), findsOneWidget);
  });

  group('no mail app', () {
    String? clipboard;
    setUp(() {
      clipboard = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String?;
          return null;
        },
      );
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    for (final (platform, answer) in [
      ('iOS: launch answers false', () async => false),
      (
        'Android: launch throws ACTIVITY_NOT_FOUND',
        () async => throw PlatformException(code: 'ACTIVITY_NOT_FOUND', message: 'No Activity found'),
      ),
    ]) {
      testWidgets('$platform → the address is copied and a toast says so', (tester) async {
        final l = lookupL10n(const Locale('tr'));
        opens = (_) => answer();
        await privacy(tester, FakeAdsService());

        await tapRow(tester, l.reportAd);
        await tester.pump(const Duration(milliseconds: 300));
        expect(launched, hasLength(1));
        expect(clipboard, AppInfo.supportEmail);
        expect(find.text(l.supportEmailCopied(AppInfo.supportEmail)), findsOneWidget);
        expect(tester.takeException(), isNull);
        await drain(tester);

        // The support row behaves the same.
        clipboard = null;
        await tapRow(tester, l.supportTitle);
        await tester.pump(const Duration(milliseconds: 300));
        expect(clipboard, AppInfo.supportEmail);
        expect(find.text(l.supportEmailCopied(AppInfo.supportEmail)), findsOneWidget);
        await drain(tester);
      });
    }
  });
}
