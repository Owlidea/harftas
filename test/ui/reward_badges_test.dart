// Every rewarded control names its reward and carries the ad badge (karar 34):
// a free player sees "Devam Et" with the ad medal and a screen reader hears
// "Devam Et, reklam gösterilir"; only the "2× XP" pill starts an ad, never
// the "+NN" figure next to it; a Premium owner sees the Premium badge
// instead, hears "Premium ile anında" and never gets an ad.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/reward_badges.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/daily_screen.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/screens/store_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);
const _tr = Locale('tr');
final _l = lookupL10n(_tr);

/// The XP figure on the game-over sheet ("+98").
final _xpFigure = find.byWidgetPredicate((w) => w is Text && RegExp(r'^\+\d+$').hasMatch(w.data ?? ''));

void main() {
  setUpAll(() async {
    await loadAppFonts(); // the test font's square glyphs would overflow
    await AssetIndex.load();
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  /// The app in Turkish on its home screen, over [ads]; [owner] has Premium.
  Future<AppModel> home(WidgetTester tester, FakeAdsService ads, {bool owner = false}) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = (await tester.runAsync(() => buildTestApp(ads: ads, clock: () => _now)))!;
    m.profile
      ..tutorialDone = true
      ..introSeen = true
      ..adsRemoved = owner;
    await tester.pumpWidget(HarfBlokApp(model: m, locale: _tr));
    await tester.pump(const Duration(milliseconds: 1500));
    return m;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> push(WidgetTester tester, Route<void> route) async {
    tester.state<NavigatorState>(find.byType(Navigator).first).push(route);
    await settle(tester);
  }

  /// The ad or Premium badge inside the button labelled [label].
  Finder badgeIn<T extends Widget>(String label, Type badge) =>
      find.descendant(of: find.widgetWithText(T, label), matching: find.byType(badge));

  group('game over', () {
    testWidgets('free player: Devam Et and 2× XP carry the ad medal; only the pill starts an ad', (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads);
      await push(tester, GameScreen.route(finishedClassicGame(m)));

      expect(find.text('Devam Et'), findsOneWidget);
      expect(find.byType(AdBadge), findsNWidgets(2), reason: 'one medal on Devam Et, one under 2× XP');
      expect(find.text('REKLAM'), findsNothing, reason: 'no words on the ad mark (1.3)');
      expect(find.byType(PremiumBadge), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'^Devam Et, reklam gösterilir\. ')), findsOneWidget);
      expect(find.bySemanticsLabel("XP'yi ikiye katla, reklam gösterilir"), findsOneWidget);

      // The earned XP is a number to read, not a button.
      await tester.tap(_xpFigure);
      await settle(tester);
      expect(ads.rewardedShown, 0);
      expect(find.text('2× XP'), findsOneWidget);

      await tester.tap(find.text('2× XP'));
      await settle(tester);
      expect(ads.rewardedShown, 1);
      expect(find.text('2× XP'), findsNothing, reason: 'XP doubles once a game');
      expect(find.text(_l.xpDoubledLabel), findsOneWidget);
      expect(find.byType(AdBadge), findsOneWidget, reason: 'Devam Et keeps its medal');

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('Premium owner: the Premium badge replaces the ad medal and no ad plays', (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads, owner: true);
      await push(tester, GameScreen.route(finishedClassicGame(m)));

      expect(find.text('Devam Et'), findsOneWidget);
      expect(find.byType(PremiumBadge), findsNWidgets(2), reason: 'Devam Et and 2× XP');
      expect(find.byType(AdBadge), findsNothing);
      expect(find.text('REKLAM'), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'^Devam Et, Premium ile anında\. ')), findsOneWidget);
      expect(find.bySemanticsLabel("XP'yi ikiye katla, Premium ile anında"), findsOneWidget);

      await tester.tap(find.text('2× XP'));
      await settle(tester);
      expect(find.text(_l.xpDoubledLabel), findsOneWidget, reason: 'the reward comes at once');
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });
  });

  group('outside the game', () {
    testWidgets('daily gift: Tamam first, then the badged extra', (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads);
      final gift = m.dailyGiftType;
      final before = m.profile.powerups[gift]!;

      await tester.tap(find.text(_l.giftChip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(m.profile.powerups[gift], before + 1, reason: 'the gift itself is free');

      expect(find.widgetWithText(PrimaryButton, 'Tamam'), findsOneWidget);
      expect(badgeIn<SecondaryButton>('Bir tane daha al', AdBadge), findsOneWidget);
      expect(
        tester.getCenter(find.text('Tamam')).dy,
        lessThan(tester.getCenter(find.text('Bir tane daha al')).dy),
        reason: 'taking the gift and leaving is the main path',
      );
      expect(find.bySemanticsLabel('Bir tane daha al, reklam gösterilir'), findsOneWidget);
      expect(ads.rewardedShown, 0, reason: 'opening the gift shows no ad');

      await tester.tap(find.text('Bir tane daha al'));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(ads.rewardedShown, 1);
      expect(m.profile.powerups[gift], before + 2);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('daily gift for a Premium owner: two at once under the Premium badge, no extra', (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads, owner: true);
      final gift = m.dailyGiftType;
      final before = m.profile.powerups[gift]!;

      await tester.tap(find.text(_l.giftChip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(m.profile.powerups[gift], before + 2);
      expect(find.text(_l.giftGot(2, powerupName(_l, gift))), findsOneWidget);
      expect(
        find.descendant(of: find.widgetWithText(LabelWithTag, 'Premium: iki kat'), matching: find.byType(PremiumBadge)),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Premium: iki kat'), findsOneWidget, reason: 'the badge itself is not read');
      expect(find.text(_l.giftDoubleFree), findsNothing);
      expect(find.byType(AdBadge), findsNothing);
      expect(find.widgetWithText(PrimaryButton, 'Tamam'), findsOneWidget);
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('streak repair carries the badge (Premium for owners)', (tester) async {
      for (final owner in [false, true]) {
        final semantics = tester.ensureSemantics();
        final ads = FakeAdsService();
        final m = await home(tester, ads, owner: owner);
        m.profile.streak = DailyStreak(
          current: 9,
          best: 9,
          lastPlayed: m.today.addDays(-3),
          shieldMonthUsed: m.today.monthKey,
        );
        await push(tester, MaterialPageRoute<void>(builder: (_) => const DailyScreen()));

        expect(badgeIn<SecondaryButton>('Seriyi kurtar', owner ? PremiumBadge : AdBadge), findsOneWidget);
        expect(find.byType(owner ? AdBadge : PremiumBadge), findsNothing);
        expect(
          find.bySemanticsLabel('Seriyi kurtar, ${owner ? 'Premium ile anında' : 'reklam gösterilir'}'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Seriyi kurtar'));
        await tester.tap(find.text('Seriyi kurtar'));
        await settle(tester);
        expect(m.profile.streak.current, 9, reason: 'owner: $owner');
        expect(ads.rewardedShown, owner ? 0 : 1);

        expect(tester.takeException(), isNull);
        semantics.dispose();
        m.dispose();
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('shop free row names the power-up the tap gives', (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads);
      m.profile.powerups
        ..[PowerupType.refresh] = 3
        ..[PowerupType.joker] = 0
        ..[PowerupType.hammer] = 2;
      await push(tester, MaterialPageRoute<void>(builder: (_) => const StoreScreen()));

      final row = find.bySemanticsLabel('Ücretsiz güçlendirici. +1 Joker · bugün 3 hak kaldı, reklam gösterilir');
      expect(row, findsOneWidget);
      expect(find.text('+1 Joker · bugün 3 hak kaldı'), findsOneWidget);
      expect(find.byType(AdBadge), findsOneWidget);

      await tester.ensureVisible(find.text('+1 Joker · bugün 3 hak kaldı'));
      await tester.tap(find.text('+1 Joker · bugün 3 hak kaldı'));
      await settle(tester);
      expect(ads.rewardedShown, 1);
      expect(m.profile.powerups, {PowerupType.refresh: 3, PowerupType.joker: 1, PowerupType.hammer: 2});
      expect(find.text('+1 Joker · bugün 2 hak kaldı'), findsOneWidget, reason: 'still the fewest; one less today');

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });
  });

  test('Premium gold reads on its navy capsule (WCAG AA)', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
    }

    expect(contrast(PremiumColors.gold, PremiumColors.navy), greaterThanOrEqualTo(4.5));
  });
}
