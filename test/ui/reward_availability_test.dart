// Rewarded controls never fail silently (karar 34). While no ad is loaded
// (airplane mode, a slow network) every ad medal turns its mark into a
// spinner and keeps the noun; a tap waits a few seconds, then says
// "Şu an hazır değil. Birazdan tekrar dene.", grants nothing and leaves the
// game playable. An ad that arrives only after the player has moved on never
// opens over the next screen. Where consent does not allow ads the offers
// are hidden, except for Premium owners, who need no ad. After a Premium
// refund the consent form waits for Home: never over a game.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/profile.dart';
import 'package:harfblok/progress/streak.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/consent_service.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/reward_badges.dart';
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

/// The consent form said no: ads may not be requested.
class _NoConsent implements ConsentService {
  @override
  Future<bool> gather() async => false;
  @override
  Future<bool> get privacyOptionsRequired async => true;
  @override
  Future<void> showPrivacyOptions() async {}
}

/// The consent form, allowing ads; counts how often it opened.
class _CountedConsent implements ConsentService {
  int asked = 0;
  @override
  Future<bool> gather() async {
    asked++;
    return true;
  }

  @override
  Future<bool> get privacyOptionsRequired async => false;
  @override
  Future<void> showPrivacyOptions() async {}
}

/// Spinners inside ad badges.
final _spinners = find.descendant(of: find.byType(AdBadge), matching: find.byType(CircularProgressIndicator));

void main() {
  setUpAll(() async {
    await loadAppFonts(); // the test font's square glyphs would overflow
    await AssetIndex.load();
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  /// The app in Turkish on its home screen, over [ads]; [owner] has Premium.
  Future<AppModel> home(WidgetTester tester, FakeAdsService ads, {bool owner = false, ConsentService? consent}) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = (await tester.runAsync(() => buildTestApp(ads: ads, consent: consent, clock: () => _now)))!;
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

  NavigatorState nav(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first);

  Future<void> push(WidgetTester tester, Route<void> route) async {
    nav(tester).push(route);
    await settle(tester);
  }

  Future<void> pop(WidgetTester tester) async {
    nav(tester).pop();
    await settle(tester);
  }

  /// Taps [label], then sits out the whole wait for an ad that never comes.
  Future<void> tapAndWait(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pump(const Duration(milliseconds: 4100));
  }

  /// Lets the toast leave before the next one.
  Future<void> toastGone(WidgetTester tester) => tester.pump(const Duration(seconds: 3));

  void brokenStreak(AppModel m) => m.profile.streak = DailyStreak(
    current: 9,
    best: 9,
    lastPlayed: m.today.addDays(-3),
    shieldMonthUsed: m.today.monthKey,
  );

  group('no ad ready', () {
    testWidgets('game over: both badges spin, a tap waits, says so, grants nothing, and play goes on', (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService(ready: false);
      final m = await home(tester, ads);
      await push(tester, GameScreen.route(finishedClassicGame(m)));

      expect(_spinners, findsNWidgets(2), reason: 'Devam Et and 2× XP');
      expect(tester.widgetList<CircularProgressIndicator>(_spinners).map((s) => s.value), everyElement(isNull));
      expect(find.byType(AdBadge), findsNWidgets(2), reason: 'the medals stay');
      expect(find.text('REKLAM'), findsNothing, reason: 'no words on the ad mark (1.3)');

      await tester.tap(find.text('Devam Et'));
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Devam Et, reklam gösterilir\. '))),
        isSemantics(isButton: true, isEnabled: false),
        reason: 'disabled while it waits',
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel("XP'yi ikiye katla, reklam gösterilir")),
        isSemantics(isButton: true, isEnabled: false),
        reason: 'one reward at a time',
      );
      expect(find.text(_l.rewardNotReady), findsNothing, reason: 'still waiting');
      await tester.pump(const Duration(seconds: 3, milliseconds: 100));
      expect(find.text(_l.rewardNotReady), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Devam Et, reklam gösterilir\. '))),
        isSemantics(isButton: true, isEnabled: true),
        reason: 'on offer again',
      );
      await toastGone(tester);

      await tapAndWait(tester, '2× XP');
      expect(find.text(_l.rewardNotReady), findsOneWidget);
      expect(find.text(_l.xpDoubledLabel), findsNothing);
      expect(ads.rewardedShown, 0);
      await toastGone(tester);

      // The game stays usable.
      await tester.tap(find.text(_l.playAgain));
      await settle(tester);
      expect(find.text(_l.playAgain), findsNothing, reason: 'a new game started');
      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('gift double, streak repair and the Shop: spinner, wait, then the toast; nothing granted', (
      tester,
    ) async {
      final ads = FakeAdsService(ready: false);
      final m = await home(tester, ads);

      await tester.tap(find.text(_l.giftChip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      final gift = m.dailyGiftType;
      final gifts = m.profile.powerups[gift]!;
      expect(_spinners, findsOneWidget);
      await tapAndWait(tester, 'Bir tane daha al');
      expect(find.text(_l.rewardNotReady), findsOneWidget);
      expect(m.profile.powerups[gift], gifts);
      expect(find.text('Bir tane daha al'), findsOneWidget, reason: 'still on offer');
      await toastGone(tester);
      await pop(tester);

      brokenStreak(m);
      await push(tester, MaterialPageRoute<void>(builder: (_) => const DailyScreen()));
      expect(_spinners, findsOneWidget);
      await tapAndWait(tester, 'Seriyi kurtar');
      expect(find.text(_l.rewardNotReady), findsOneWidget);
      expect(m.profile.streak.displayed(m.today), 0);
      expect(find.text('Seriyi kurtar'), findsOneWidget);
      await toastGone(tester);
      await pop(tester);

      m.profile.powerups
        ..[PowerupType.refresh] = 3
        ..[PowerupType.joker] = 0
        ..[PowerupType.hammer] = 2;
      await push(tester, MaterialPageRoute<void>(builder: (_) => const StoreScreen()));
      expect(_spinners, findsOneWidget);
      await tapAndWait(tester, '+1 Joker · bugün 3 hak kaldı');
      expect(find.text(_l.rewardNotReady), findsOneWidget);
      expect(m.profile.powerups, {PowerupType.refresh: 3, PowerupType.joker: 0, PowerupType.hammer: 2});
      expect(find.text('+1 Joker · bugün 3 hak kaldı'), findsOneWidget, reason: 'none of today used');
      await toastGone(tester);

      expect(ads.rewardedShown, 0);
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('with reduce motion the ring stands still (it may stay for long offline)', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final m = await home(tester, FakeAdsService(ready: false));
      await push(tester, GameScreen.route(finishedClassicGame(m)));
      final rings = tester.widgetList<CircularProgressIndicator>(_spinners);
      expect(rings, hasLength(2));
      expect(rings.map((s) => s.value), everyElement(isNotNull), reason: 'a determinate ring does not move');
      expect(find.byType(AdBadge), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('an ad that loads during the wait opens, and the glyph comes back', (tester) async {
      final ads = FakeAdsService(ready: false);
      final m = await home(tester, ads);
      await push(tester, GameScreen.route(finishedClassicGame(m)));

      await tester.tap(find.text('2× XP'));
      await tester.pump(const Duration(seconds: 1));
      expect(ads.rewardedShown, 0);
      ads.readyNotifier.value = true;
      await settle(tester);
      expect(ads.rewardedShown, 1);
      expect(find.text(_l.xpDoubledLabel), findsOneWidget);
      expect(find.text(_l.rewardNotReady), findsNothing);
      expect(_spinners, findsNothing, reason: 'Devam Et keeps its badge, with the glyph again');
      expect(find.byType(AdBadge), findsOneWidget);
      expect(tester.takeException(), isNull);
      m.dispose();
    });

    testWidgets('an ad that loads after the player moved on never opens over the next screen', (tester) async {
      final ads = FakeAdsService(ready: false);
      final m = await home(tester, ads);

      // Game over → Ana menü while Devam Et waits.
      await push(tester, GameScreen.route(finishedClassicGame(m)));
      await tester.tap(find.text('Devam Et'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(_l.mainMenu));
      await settle(tester);
      expect(find.byType(GameScreen), findsNothing);
      ads.readyNotifier.value = true;
      await settle(tester);
      expect(ads.rewardedShown, 0, reason: 'nothing opens over Home');
      expect(find.text(_l.rewardNotReady), findsNothing, reason: 'nobody left to tell');
      ads.readyNotifier.value = false;

      // 2× XP, then Ana menü: the ad arrives while the screen slides away.
      await push(tester, GameScreen.route(finishedClassicGame(m)));
      await tester.tap(find.text('2× XP'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(_l.mainMenu));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(GameScreen), findsOneWidget, reason: 'still on its way out');
      ads.readyNotifier.value = true;
      await settle(tester);
      expect(find.byType(GameScreen), findsNothing);
      expect(ads.rewardedShown, 0, reason: 'nothing opens over Home, not even mid-transition');
      expect(find.text(_l.rewardNotReady), findsNothing);
      ads.readyNotifier.value = false;

      // The gift double gives up just as its sheet closes: no toast over Home.
      await tester.tap(find.text(_l.giftChip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.tap(find.text('Bir tane daha al'));
      await tester.pump(const Duration(milliseconds: 3950));
      await pop(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(_l.rewardNotReady), findsNothing, reason: 'the sheet was closing');
      expect(ads.rewardedShown, 0);

      // Seriyi kurtar, then straight into today's puzzle.
      brokenStreak(m);
      await push(tester, MaterialPageRoute<void>(builder: (_) => const DailyScreen()));
      await tester.ensureVisible(find.text('Seriyi kurtar'));
      await tester.tap(find.text('Seriyi kurtar'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text(_l.startDaily));
      await tester.tap(find.text(_l.startDaily));
      await settle(tester);
      expect(find.byType(GameScreen), findsOneWidget);
      ads.readyNotifier.value = true;
      await settle(tester);
      expect(ads.rewardedShown, 0, reason: 'never an ad over a running game');
      expect(m.profile.streak.displayed(m.today), 0);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text(_l.rewardNotReady), findsNothing);
      expect(tester.takeException(), isNull);
      m.dispose();
    });
  });

  testWidgets('without consent no rewarded offer shows; Premium owners keep theirs, with no ad', (tester) async {
    for (final owner in [false, true]) {
      final ads = FakeAdsService();
      final m = await home(tester, ads, owner: owner, consent: _NoConsent());
      final shown = owner ? findsOneWidget : findsNothing;
      expect(m.rewardOffersVisible, owner);

      await push(tester, GameScreen.route(finishedClassicGame(m)));
      expect(find.text(_l.playAgain), findsOneWidget);
      expect(find.text('Devam Et'), shown, reason: 'owner: $owner');
      expect(find.text('2× XP'), shown, reason: 'owner: $owner');
      await pop(tester);

      await tester.tap(find.text(_l.giftChip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      // No second one offered to either: an owner's box holds two already.
      expect(find.text(_l.giftDoubleFree), findsNothing, reason: 'owner: $owner');
      expect(find.text(_l.giftPremiumDouble), shown, reason: 'owner: $owner');
      await pop(tester);

      brokenStreak(m);
      await push(tester, MaterialPageRoute<void>(builder: (_) => const DailyScreen()));
      expect(find.text(_l.streakRepairFree), shown, reason: 'owner: $owner');
      await pop(tester);

      await push(tester, MaterialPageRoute<void>(builder: (_) => const StoreScreen()));
      expect(find.text(_l.freeTitle), shown, reason: 'owner: $owner');
      expect(find.byType(AdBadge), findsNothing);

      expect(ads.initCalls, 0, reason: 'no ad SDK without consent');
      expect(ads.rewardedShown, 0);
      expect(tester.takeException(), isNull);
      m.dispose();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('refunded during a game: the consent form waits until Home is back in front', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final consent = _CountedConsent();
    final ads = FakeAdsService();
    final purchases = FakePurchaseService(grantOnInit: [AppInfo.productRemoveAds], clock: () => _now);
    final m = (await tester.runAsync(() async {
      final store = JsonStore(MemoryBackend(), crash: const ConsoleCrashReporter());
      await ProfileRepository(store).saveProfile(
        PlayerProfile()
          ..tutorialDone = true
          ..introSeen = true
          ..adsRemoved = true,
      );
      return buildTestApp(store: store, ads: ads, consent: consent, purchases: purchases, clock: () => _now);
    }))!;
    await tester.pumpWidget(HarfBlokApp(model: m, locale: _tr));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(consent.asked, 0, reason: 'an owner is never asked');

    await push(tester, GameScreen.route(m.newClassicGame()));
    purchases.refund(AppInfo.productRemoveAds);
    await settle(tester);
    expect(m.profile.adsRemoved, isFalse);
    expect(consent.asked, 0, reason: 'no form over the board');

    await pop(tester);
    expect(consent.asked, 1, reason: 'asked on Home');
    expect(ads.initCalls, 1);
    await push(tester, GameScreen.route(m.savedClassic!));
    await pop(tester);
    expect(consent.asked, 1, reason: 'once');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    m.dispose();
  });
}
