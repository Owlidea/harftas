// No forced ads (karar 34): an ad only ever starts after the player taps an
// optional reward. 1.0 and 1.1 showed a full-screen ad on the way out of every
// third finished classic game (after the third session); it is gone together
// with its ad units, rules and profile counter, and this file keeps it gone.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);

/// Ad formats that open by themselves or sit on screen, and the old entry
/// point. The rewarded ad, shown only from a reward the player tapped, is the
/// one format the app uses.
final _banned = [
  // InterstitialAd, RewardedInterstitialAd, showInterstitial, unit ids, notes.
  RegExp('interstitial', caseSensitive: false),
  RegExp('AppOpenAd'),
  RegExp('BannerAd'), // also AdManagerBannerAd
  RegExp('NativeAd'),
  RegExp(r'\bAdWidget\b'), // the inline view that banner and native ads need
];

/// Well past the first three sessions, which the removed rule kept ad-free.
const _pastOldAdFreeSessions = 10;

List<String> _adEvents(MemoryAnalytics a) => [
  for (final (name, params) in a.events)
    if (name == AnalyticsEvent.adShown || name == AnalyticsEvent.adRewarded) '$name $params',
];

void main() {
  test('lib/ holds no ad format that can open without a tap', () {
    final files = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart')) f,
    ];
    expect(files.length, greaterThan(50), reason: 'runs from the package root');
    final hits = <String>[];
    for (final f in files) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_banned.any((p) => p.hasMatch(lines[i]))) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(
      hits,
      isEmpty,
      reason:
          'Only opt-in rewarded ads (karar 34): no interstitial, rewarded interstitial, '
          'app-open, banner or native ad.',
    );
  });

  test('leaving five finished classic games in a row shows no ad', () async {
    final ads = FakeAdsService();
    final analytics = MemoryAnalytics();
    final m = await buildTestApp(ads: ads, analytics: analytics, clock: () => _now);
    m.profile.sessions = _pastOldAdFreeSessions;
    final games = m.profile.totalGames;
    for (var seed = 1; seed <= 5; seed++) {
      final c = GameController(
        app: m,
        state: finishedClassicGame(m, seed: seed),
      );
      expect(c.phase, UiPhase.over);
      await c.leaveFinishedGame();
      expect(c.endRecorded, isTrue);
      c.dispose();
    }
    expect(ads.rewardedShown, 0);
    expect(_adEvents(analytics), isEmpty);
    expect(m.profile.totalGames, games + 5, reason: 'every result is still recorded');
    m.dispose();
  });

  group('game over screen', () {
    setUpAll(() async {
      await loadAppFonts(); // the test font's square glyphs would overflow
      await AssetIndex.load();
      var fakeMs = 1e9;
      GameController.debugNow = () => fakeMs += 1000;
    });
    tearDownAll(() => GameController.debugNow = null);

    testWidgets('Tekrar Oyna, Ana menü and system back open nothing', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final ads = FakeAdsService();
      final analytics = MemoryAnalytics();
      final m = (await tester.runAsync(() => buildTestApp(ads: ads, analytics: analytics, clock: () => _now)))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true
        ..sessions = _pastOldAdFreeSessions;
      final games = m.profile.totalGames;
      const locale = Locale('tr');
      final l = lookupL10n(locale);
      await tester.pumpWidget(HarfBlokApp(model: m, locale: locale));
      await tester.pump(const Duration(milliseconds: 1500));
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);

      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      Future<void> systemBack() async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.navigation.name,
          SystemChannels.navigation.codec.encodeMethodCall(const MethodCall('popRoute')),
          (_) {},
        );
        await settle();
      }

      Future<void> finishedGame(int seed) async {
        nav.push(GameScreen.route(finishedClassicGame(m, seed: seed)));
        await settle();
        expect(find.text(l.playAgain), findsOneWidget, reason: 'game over sheet of game $seed');
      }

      // Three in a row, one per exit: the removed rule ended every third game
      // with an ad, and on system back it opened over Home.
      await finishedGame(1);
      await tester.tap(find.text(l.mainMenu));
      await settle();
      expect(find.byType(GameScreen), findsNothing, reason: 'Ana menü leads Home');

      await finishedGame(2);
      await systemBack();
      expect(find.byType(GameScreen), findsNothing, reason: 'system back leads Home');

      await finishedGame(3);
      await tester.tap(find.text(l.playAgain));
      await settle();
      expect(find.text(l.playAgain), findsNothing, reason: 'Tekrar Oyna starts a new game in place');
      await systemBack(); // leaving the new, unfinished game opens nothing either
      expect(find.byType(GameScreen), findsNothing);

      expect(tester.takeException(), isNull);
      expect(ads.rewardedShown, 0);
      expect(_adEvents(analytics), isEmpty);
      expect(m.profile.totalGames, games + 3, reason: 'every result is still recorded');
      m.dispose();
    });
  });
}
