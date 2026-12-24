// The Shop sells honestly: prices straight from the store, fetched at launch
// and again on every visit; what one power-up costs in each pack, and a
// best-value tag only when the large pack really is cheaper per power-up.
// Every purchase says how it went but the player's own cancel, and one runs
// at a time. Restore says what it found. With nothing to sell the Shop shows
// one notice with a retry and no buy button.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/overlays.dart';
import 'package:harfblok/ui/components/packs.dart';
import 'package:harfblok/ui/components/premium.dart';
import 'package:harfblok/ui/components/sprite_anim.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/settings_screen.dart';
import 'package:harfblok/ui/screens/store_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:harfblok/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

const _tr = Locale('tr');
final _l = lookupL10n(_tr);

const _small = AppInfo.productPowerupsSmall;
const _large = AppInfo.productPowerupsLarge;

/// A catalog of the two packs (and Premium) at these amounts.
List<StoreProduct> _catalog({double small = 19.99, double large = 49.99, bool amounts = true}) => [
  StoreProduct(AppInfo.productRemoveAds, '₺49,99', amount: amounts ? 49.99 : null, currencyCode: 'TRY'),
  StoreProduct(_small, '₺19,99', amount: amounts ? small : null, currencyCode: 'TRY'),
  StoreProduct(_large, '₺49,99', amount: amounts ? large : null, currencyCode: 'TRY'),
];

/// The toast on screen now, as (text, icon), or null.
(String, AppIconName)? _toast(WidgetTester tester) {
  final live = find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true);
  if (live.evaluate().isEmpty) return null;
  final text = tester.widget<Text>(find.descendant(of: live.last, matching: find.byType(Text))).data!;
  final icon = tester.widget<ArtIcon>(find.descendant(of: live.last, matching: find.byType(ArtIcon))).name;
  return (text, icon);
}

/// The buy button showing [text]: a pack's price, or "Satın al · ₺49,99".
Finder _buy(String text) => find.widgetWithText(BuyButton, text);

/// The gift box that opens over the screen after a pack is bought.
final _giftFx = find.byWidgetPredicate((w) => w is SpriteAnim && w.asset == AssetPaths.fxGiftOpen);

void main() {
  group('PackValue', () {
    const small = StoreProduct(_small, '₺19,99', amount: 19.99, currencyCode: 'TRY');
    const large = StoreProduct(_large, '₺49,99', amount: 49.99, currencyCode: 'TRY');

    test('one power-up costs the amount over each × 3', () {
      expect(PackValue.perUnit(small, AppInfo.powerupsSmallAmount), closeTo(19.99 / 9, 1e-9));
      expect(PackValue.perUnit(large, AppInfo.powerupsLargeAmount), closeTo(49.99 / 30, 1e-9));
    });

    test('₺19,99 for 9 against ₺49,99 for 30: 25% cheaper each, so tagged', () {
      expect(PackValue.largeIsBetter(small, large), isTrue);
      // The same in dollars.
      const s = StoreProduct(_small, r'$1.99', amount: 1.99, currencyCode: 'USD');
      const l = StoreProduct(_large, r'$3.99', amount: 3.99, currencyCode: 'USD');
      expect(PackValue.largeIsBetter(s, l), isTrue);
    });

    test('the tag needs at least 10% off each', () {
      StoreProduct p(String id, double amount) => StoreProduct(id, '', amount: amount, currencyCode: 'TRY');
      // 9.00 for 9: 1.00 each.
      expect(PackValue.largeIsBetter(p(_small, 9), p(_large, 30)), isFalse, reason: 'the same each');
      expect(PackValue.largeIsBetter(p(_small, 9), p(_large, 27.3)), isFalse, reason: '9% off');
      expect(PackValue.largeIsBetter(p(_small, 9), p(_large, 26.7)), isTrue, reason: '11% off');
      expect(PackValue.largeIsBetter(p(_small, 9), p(_large, 36)), isFalse, reason: 'dearer each');
    });

    test('no amount: no per-unit line and no tag', () {
      const bare = StoreProduct(_large, '₺49,99');
      expect(PackValue.perUnit(bare, 10), isNull);
      expect(PackValue.unitPrice(bare, 10, locale: 'tr'), isNull);
      expect(PackValue.largeIsBetter(small, bare), isFalse);
      expect(PackValue.largeIsBetter(null, large), isFalse);
      expect(PackValue.perUnit(const StoreProduct(_large, '₺0', amount: 0, currencyCode: 'TRY'), 10), isNull);
    });

    test('two currencies never compare', () {
      const l = StoreProduct(_large, '€4,99', amount: 4.99, currencyCode: 'EUR');
      expect(PackValue.largeIsBetter(small, l), isFalse);
      const noCode = StoreProduct(_large, '₺49,99', amount: 49.99);
      expect(PackValue.largeIsBetter(small, noCode), isFalse);
      expect(PackValue.unitPrice(noCode, 10, locale: 'tr'), isNull);
    });

    test('the per-unit price is written the way each language writes money', () {
      expect(PackValue.unitPrice(small, 3, locale: 'tr'), '₺2,22');
      expect(PackValue.unitPrice(large, 10, locale: 'tr'), '₺1,67');
      expect(PackValue.unitPrice(small, 3, locale: 'en'), '₺2.22');
      expect(PackValue.unitPrice(small, 3, locale: 'de'), '2,22\u00a0₺');
      const eur = StoreProduct(_large, '4,99 €', amount: 4.99, currencyCode: 'EUR');
      expect(PackValue.unitPrice(eur, 10, locale: 'de'), '0,17\u00a0€');
    });
  });

  group('the Shop', () {
    setUpAll(() async {
      await loadAppFonts(); // the test font's square glyphs would overflow
      await AssetIndex.load();
      var fakeMs = 1e9;
      GameController.debugNow = () => fakeMs += 1000;
    });
    tearDownAll(() => GameController.debugNow = null);

    /// The app in [locale] on its home screen over [purchases].
    Future<AppModel> home(
      WidgetTester tester, {
      FakePurchaseService? purchases,
      MemoryAnalytics? analytics,
      Locale locale = _tr,
      bool owner = false,
    }) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(() => buildTestApp(purchases: purchases, analytics: analytics)))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true
        ..adsRemoved = owner;
      await tester.pumpWidget(HarfBlokApp(model: m, locale: locale));
      await tester.pump(const Duration(milliseconds: 1500));
      return m;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    /// Lets the toast on screen run out (2 s, then it slides away).
    Future<void> toastGone(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 2100));
      await settle(tester);
      expect(_toast(tester), isNull);
    }

    NavigatorState nav(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first);

    Future<void> open(WidgetTester tester, Widget screen) async {
      unawaited(nav(tester).push(MaterialPageRoute<void>(builder: (_) => screen)));
      await settle(tester);
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await settle(tester);
    }

    testWidgets('each pack says what one power-up costs; only the cheaper one is tagged', (tester) async {
      final semantics = tester.ensureSemantics();
      final purchases = FakePurchaseService();
      await home(tester, purchases: purchases);
      await open(tester, const StoreScreen());

      expect(find.text('tanesi ₺2,22'), findsOneWidget);
      expect(find.text('tanesi ₺1,67'), findsOneWidget);
      expect(find.text('EN AVANTAJLI'), findsOneWidget);
      expect(find.text('EN BÜYÜK'), findsNothing, reason: 'the old size tag is gone');
      expect(
        tester.getSemantics(find.bySemanticsLabel('Büyük paket, her birinden 10, tanesi ₺1,67, En avantajlı')),
        isNotNull,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Küçük paket, Satın al, ₺19,99')),
        isSemantics(label: 'Küçük paket, Satın al, ₺19,99', isButton: true, hasEnabledState: true, isEnabled: true),
      );

      // The same price each: no tag. Prices are fetched again on every visit.
      nav(tester).pop();
      await settle(tester);
      purchases.catalog = _catalog(small: 9, large: 30);
      await open(tester, const StoreScreen());
      expect(find.text('tanesi ₺1,00'), findsNWidgets(2));
      expect(find.text('EN AVANTAJLI'), findsNothing);

      // No amount from the store: no per-unit line, no tag; the price stays.
      nav(tester).pop();
      await settle(tester);
      purchases.catalog = _catalog(amounts: false);
      await open(tester, const StoreScreen());
      expect(find.textContaining('tanesi'), findsNothing);
      expect(find.text('EN AVANTAJLI'), findsNothing);
      expect(_buy('₺19,99'), findsOneWidget);
      semantics.dispose();
    });

    for (final (lang, small, large, tag) in const [
      ('en', '₺2.22 each', '₺1.67 each', 'BEST VALUE'),
      ('de', '2,22\u00a0₺ pro Stück', '1,67\u00a0₺ pro Stück', 'BESTER PREIS'),
    ]) {
      testWidgets('$lang: the same lines in its words and money', (tester) async {
        await home(tester, locale: Locale(lang));
        await open(tester, const StoreScreen());
        expect(find.text(small), findsOneWidget);
        expect(find.text(large), findsOneWidget);
        expect(find.text(tag), findsOneWidget);
      });
    }

    testWidgets('the inventory shows each power-up in 3D with what it does', (tester) async {
      final semantics = tester.ensureSemantics();
      final m = await home(tester);
      m.profile.powerups[PowerupType.hammer] = 0;
      await open(tester, const StoreScreen());
      for (final (type, icon) in const [
        (PowerupType.refresh, AppIconName.powerupRefresh),
        (PowerupType.joker, AppIconName.powerupJoker),
        (PowerupType.hammer, AppIconName.powerupHammer),
      ]) {
        final n = m.profile.powerups[type]!;
        final name = powerupName(_l, type);
        final what = powerupDescription(_l, type);
        final row = find.bySemanticsLabel('${_l.a11yPowerup(name, n)}. $what');
        expect(row, findsOneWidget, reason: name);
        expect(find.descendant(of: row, matching: find.text(what)), findsOneWidget);
        expect(
          find.descendant(
            of: row,
            matching: find.byWidgetPredicate(
              (w) => w is Image && (w.image as AssetImage).assetName == AssetPaths.powerupArtwork(icon),
            ),
          ),
          findsOneWidget,
          reason: '$name in 3D',
        );
      }
      semantics.dispose();
    });

    testWidgets('a bought pack: the gift box opens, it says so and the counts rise', (tester) async {
      final analytics = MemoryAnalytics();
      final m = await home(tester, analytics: analytics);
      final start = Map.of(m.profile.powerups);
      await open(tester, const StoreScreen());

      await tap(tester, _buy('₺19,99'));
      expect(_toast(tester), (_l.packGranted(AppInfo.powerupsSmallAmount), AppIconName.gift));
      expect(_toast(tester)!.$1, 'Paket eklendi: her birinden +3');
      expect(_giftFx, findsOneWidget);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], start[t]! + AppInfo.powerupsSmallAmount, reason: t.name);
      }
      expect(find.text('${start[PowerupType.joker]! + AppInfo.powerupsSmallAmount}'), findsWidgets);
      expect(
        [
          for (final (name, p) in analytics.events)
            if (name == AnalyticsEvent.purchase) p,
        ],
        [
          {'product': _small, 'entry': 'store', 'outcome': 'purchased'},
        ],
      );
      await toastGone(tester);
    });

    testWidgets('with reduce motion the gift box stays shut; the toast still says it', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await home(tester);
      await open(tester, const StoreScreen());
      await tap(tester, _buy('₺49,99'));
      expect(_toast(tester), (_l.packGranted(AppInfo.powerupsLargeAmount), AppIconName.gift));
      expect(_giftFx, findsNothing);
      await toastGone(tester);
    });

    testWidgets('the Premium card names its four perks and its price', (tester) async {
      await home(tester);
      await open(tester, const StoreScreen());
      expect(find.text('HARF KOMBO PREMİUM'), findsOneWidget);
      expect(find.text(_l.storeHeroTitle), findsOneWidget);
      expect(find.text(_l.storeHeroSub), findsOneWidget);
      expect(PremiumBenefits.lines(_l), [
        'Reklam yok: Devam Et, 2× XP, seri kurtarma ve hediye tek dokunuşla',
        'Günlük hediyen her gün iki kat',
        'Günde 3 ücretsiz güçlendirici, oyunun içinde bile anında',
        'Sana özel Kraliyet teması ve hoş geldin hediyesi: her güçlendiriciden 5',
      ]);
      final card = find.ancestor(of: find.text(_l.storeHeroTitle), matching: find.byType(ClipRRect)).first;
      for (final line in PremiumBenefits.lines(_l)) {
        expect(
          find.descendant(of: card, matching: find.text(line)),
          findsOneWidget,
          reason: line,
        );
      }
      expect(find.descendant(of: card, matching: _buy('Satın al · ₺49,99')), findsOneWidget);
    });

    testWidgets('Premium bought: "Premium sende" with its perks on, the welcome gift once, the card owned', (
      tester,
    ) async {
      final m = await home(tester);
      final start = Map.of(m.profile.powerups);
      await open(tester, const StoreScreen());
      await tap(tester, _buy('Satın al · ₺49,99'));
      expect(m.profile.adsRemoved, isTrue);
      expect(m.profile.unlockedThemes, contains(PremiumPerks.themeId));
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], start[t]! + PremiumPerks.welcomeEach, reason: t.name);
      }

      // The sheet: the gift box opens on a crown; the four perks, now on.
      final sheet = find.byType(GameSheetFrame);
      expect(sheet, findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text(_l.storeOwnedTitle)), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.byType(PremiumBenefits)), findsOneWidget);
      expect(
        tester.widget<PremiumBenefits>(find.descendant(of: sheet, matching: find.byType(PremiumBenefits))).active,
        isTrue,
      );
      expect(find.descendant(of: sheet, matching: _giftFx), findsOneWidget);
      expect(_giftFx, findsOneWidget, reason: 'no second box over the screen');
      // Its welcome gift, said once with a crown.
      expect(_toast(tester), (_l.premiumWelcome(PremiumPerks.welcomeEach), AppIconName.crown));
      expect(_toast(tester)!.$1, 'Premium hoş geldin hediyen: her güçlendiriciden 5');
      expect(m.premiumWelcomePending, isFalse, reason: 'said here, not again on Home');
      await toastGone(tester);

      await tap(tester, find.descendant(of: sheet, matching: find.widgetWithText(PrimaryButton, _l.ok)));
      expect(sheet, findsNothing);
      expect(find.text(_l.storeOwnedTitle), findsOneWidget);
      expect(_buy('Satın al · ₺49,99'), findsNothing);
      expect(tester.widget<PremiumBenefits>(find.byType(PremiumBenefits)).active, isTrue);

      // Home: the crown chip, and nothing more to say.
      nav(tester).pop();
      await settle(tester);
      expect(find.widgetWithText(InfoChip, _l.premiumTag), findsOneWidget);
      expect(_toast(tester), isNull);
    });

    testWidgets('with reduce motion the Premium sheet shows its crown at once, and no box opens', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await home(tester);
      await open(tester, const StoreScreen());
      await tester.ensureVisible(_buy('Satın al · ₺49,99'));
      await tester.pump();
      await tester.tap(_buy('Satın al · ₺49,99'));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final sheet = find.byType(GameSheetFrame);
      final crown = find.descendant(
        of: sheet,
        matching: find.byWidgetPredicate((w) => w is ArtIcon && w.name == AppIconName.crown),
      );
      expect(crown, findsOneWidget);
      expect(tester.widget<Opacity>(find.ancestor(of: crown, matching: find.byType(Opacity)).first).opacity, 1);
      expect(
        find.descendant(
          of: find.descendant(of: sheet, matching: _giftFx),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
        reason: 'the box stays shut',
      );
      await toastGone(tester);
    });

    testWidgets('a welcome gift that comes with no purchase here is said on Home, over any screen', (tester) async {
      final purchases = FakePurchaseService();
      final m = await home(tester, purchases: purchases);
      final start = Map.of(m.profile.powerups);
      // A payment approved later: Premium arrives while the player is in Settings.
      await open(tester, const SettingsScreen());
      purchases.deliverLater(AppInfo.productRemoveAds);
      await settle(tester);
      expect(m.profile.adsRemoved, isTrue);
      expect(_toast(tester), (_l.premiumWelcome(PremiumPerks.welcomeEach), AppIconName.crown));
      expect(_giftFx, findsNothing, reason: 'over another screen only the toast');
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], start[t]! + PremiumPerks.welcomeEach, reason: t.name);
      }
      await toastGone(tester);
      purchases.deliverLater(AppInfo.productRemoveAds);
      await settle(tester);
      expect(_toast(tester), isNull, reason: 'once');
    });

    testWidgets('Settings: Royal is Premium\'s; locked it opens the Shop, owned it is picked and shown', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final purchases = FakePurchaseService();
      final m = await home(tester, purchases: purchases);
      await open(tester, const SettingsScreen());
      Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(GestureDetector)).first;
      Future<void> showRoyal() async {
        final slider = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right);
        await tester.ensureVisible(slider.first);
        final st = tester.state<ScrollableState>(slider.first);
        st.position.jumpTo(st.position.maxScrollExtent);
        await settle(tester);
      }

      await showRoyal();
      final locked = '${_l.themeRoyal}, ${_l.locked}. ${_l.premiumTag}';
      expect(
        tester.getSemantics(find.bySemanticsLabel(locked)),
        isSemantics(label: locked, isButton: true, hasEnabledState: true, isEnabled: true),
      );
      await tap(tester, card(_l.themeRoyal));
      expect(find.byType(StoreScreen), findsOneWidget, reason: 'where Premium is');

      await tap(tester, _buy('Satın al · ₺49,99'));
      await tap(tester, find.widgetWithText(PrimaryButton, _l.ok));
      await toastGone(tester);
      nav(tester).pop();
      await settle(tester);
      await showRoyal();
      await tap(tester, card(_l.themeRoyal));
      expect(m.settings.themeId, PremiumPerks.themeId);
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme!.extension<AppTheme>()!.palette.accent, ThemeDef.byId('royal').lightAccent);
      expect(find.bySemanticsLabel('${_l.themeRoyal}, ${_l.selected}'), findsOneWidget);

      // Refunded: the app falls back to the classic look, shown as picked;
      // Royal is locked again, and the setting keeps it for Premium coming back.
      purchases.refund(AppInfo.productRemoveAds);
      await settle(tester);
      expect(m.profile.adsRemoved, isFalse);
      expect(m.settings.themeId, PremiumPerks.themeId);
      final after = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(
        after.theme!.extension<AppTheme>()!.palette.accent,
        ThemeDef.byId('classic').resolve(dark: false, colorBlind: false).accent,
      );
      expect(find.bySemanticsLabel(locked), findsOneWidget);
      final slider = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right);
      tester.state<ScrollableState>(slider.first).position.jumpTo(0);
      await settle(tester);
      expect(
        find.descendant(of: slider.first, matching: find.bySemanticsLabel('${_l.themeClassic}, ${_l.selected}')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('pending says it will arrive, failed says the store is out, cancel says nothing', (tester) async {
      final purchases = FakePurchaseService();
      final m = await home(tester, purchases: purchases);
      final start = Map.of(m.profile.powerups);
      await open(tester, const StoreScreen());

      purchases.nextOutcome = PurchaseOutcome.pending;
      await tap(tester, _buy('₺19,99'));
      expect(_toast(tester), (_l.purchasePending, AppIconName.info));
      expect(_toast(tester)!.$1, 'Ödeme onay bekliyor; onaylanınca eklenecek.');
      await toastGone(tester);

      purchases.nextOutcome = PurchaseOutcome.failed;
      await tap(tester, _buy('₺49,99'));
      expect(_toast(tester), (_l.storeUnavailable, AppIconName.info));
      await toastGone(tester);

      purchases.nextOutcome = PurchaseOutcome.cancelled;
      await tap(tester, _buy('Satın al · ₺49,99'));
      expect(_toast(tester), isNull, reason: 'the player closed the sheet: nothing to say');

      expect(m.profile.powerups, start, reason: 'nothing was bought');
      expect(m.profile.adsRemoved, isFalse);
      expect(_giftFx, findsNothing);
      expect(purchases.buyCalls, 3);
    });

    testWidgets('one purchase at a time: the others wait, dimmed', (tester) async {
      final purchases = FakePurchaseService();
      await home(tester, purchases: purchases);
      await open(tester, const StoreScreen());
      final gate = Completer<void>();
      purchases.hold = gate.future;

      await tester.ensureVisible(_buy('₺19,99'));
      await tester.pump();
      await tester.tap(_buy('₺19,99'));
      await tester.pump();
      final busy = find.byWidgetPredicate((w) => w is BuyButton && w.busy);
      expect(busy, findsOneWidget);
      expect(find.descendant(of: busy, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
      for (final other in [_buy('₺49,99'), _buy('Satın al · ₺49,99')]) {
        expect(tester.widget<BuyButton>(other).onTap, isNull);
        final fade = find.descendant(of: other, matching: find.byType(AnimatedOpacity));
        expect(tester.widget<AnimatedOpacity>(fade).opacity, 0.45);
      }
      await tester.tap(_buy('₺49,99'), warnIfMissed: false);
      await tester.pump();
      expect(purchases.buyCalls, 1, reason: 'a dimmed button asks nothing');

      gate.complete();
      purchases.hold = null;
      await settle(tester);
      expect(busy, findsNothing);
      expect(tester.widget<BuyButton>(_buy('₺49,99')).onTap, isNotNull);
      expect(_toast(tester)!.$2, AppIconName.gift);
      await toastGone(tester);
    });

    testWidgets('Restore says what it found: nothing, Premium (a crown), or no store', (tester) async {
      final purchases = FakePurchaseService();
      final m = await home(tester, purchases: purchases);
      await open(tester, const StoreScreen());
      final restore = find.text(_l.restorePurchases);

      await tap(tester, restore);
      expect(_toast(tester), (_l.restoreDone, AppIconName.check));
      await toastGone(tester);

      // Bought on another device; the button waits while the store answers.
      purchases.owned.add(AppInfo.productRemoveAds);
      final gate = Completer<void>();
      purchases.hold = gate.future;
      await tester.ensureVisible(restore);
      await tester.tap(restore);
      await tester.pump();
      final quiet = find.ancestor(of: restore, matching: find.byType(QuietButton));
      expect(tester.widget<QuietButton>(quiet).busy, isTrue);
      expect(find.descendant(of: quiet, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
      gate.complete();
      purchases.hold = null;
      await settle(tester);
      // Premium is back with its welcome gift, given now: the box opens.
      expect(_toast(tester), (_l.premiumWelcome(PremiumPerks.welcomeEach), AppIconName.crown));
      expect(_giftFx, findsOneWidget);
      expect(m.profile.adsRemoved, isTrue);
      expect(find.text(_l.storeOwnedTitle), findsOneWidget);
      await toastGone(tester);

      // Restored again: a crown, and no gift this time.
      await tap(tester, restore);
      expect(_toast(tester), (_l.restoreDone, AppIconName.crown));
      await toastGone(tester);

      purchases.restoreFails = true;
      await tap(tester, restore);
      expect(_toast(tester), (_l.storeUnavailable, AppIconName.info));
      await toastGone(tester);
    });

    testWidgets("Settings' Restore says what it found, as the Shop's does", (tester) async {
      final purchases = FakePurchaseService();
      await home(tester, purchases: purchases);
      await open(tester, const SettingsScreen());
      final row = find.widgetWithText(ListRow, _l.restorePurchases);

      await tap(tester, row);
      expect(_toast(tester), (_l.restoreDone, AppIconName.check));
      await toastGone(tester);

      purchases.restoreFails = true;
      await tap(tester, row);
      expect(_toast(tester), (_l.storeUnavailable, AppIconName.info));
      await toastGone(tester);
    });

    testWidgets('nothing to sell: one notice and a retry, no buy button; the retry brings the prices', (tester) async {
      final purchases = FakePurchaseService(catalog: const []);
      await home(tester, purchases: purchases);
      await open(tester, const StoreScreen());

      expect(find.byType(BuyButton), findsNothing);
      expect(find.text(_l.storeUnavailable), findsOneWidget);
      final retry = find.widgetWithText(SecondaryButton, _l.retry);
      expect(retry, findsOneWidget);
      expect(find.byType(PackRow), findsNothing);

      // The retry waits without flashing the cards.
      purchases.catalog = _catalog();
      final gate = Completer<void>();
      purchases.hold = gate.future;
      await tester.ensureVisible(retry);
      await tester.pump();
      await tester.tap(retry);
      await tester.pump();
      expect(find.text(_l.storeUnavailable), findsOneWidget);
      expect(tester.widget<SecondaryButton>(retry).onPressed, isNull);
      expect(find.byType(BuyButton), findsNothing);

      gate.complete();
      purchases.hold = null;
      await settle(tester);
      expect(find.text(_l.storeUnavailable), findsNothing);
      expect(find.byType(BuyButton), findsNWidgets(3));
      expect(_buy('₺19,99'), findsOneWidget);
      expect(_toast(tester), isNull, reason: 'nothing to say: the cards are back');
    });

    testWidgets('an owner with nothing to sell keeps the owned card above the notice', (tester) async {
      await home(tester, purchases: FakePurchaseService(catalog: const []), owner: true);
      await open(tester, const StoreScreen());
      expect(find.text(_l.storeOwnedTitle), findsOneWidget);
      expect(find.text(_l.storeUnavailable), findsOneWidget);
      expect(find.byType(BuyButton), findsNothing);
    });

    testWidgets('a product the store leaves out is left out, not left waiting', (tester) async {
      final purchases = FakePurchaseService(
        catalog: const [StoreProduct(_small, '₺19,99', amount: 19.99, currencyCode: 'TRY')],
      );
      await home(tester, purchases: purchases);
      await open(tester, const StoreScreen());
      expect(find.byType(PackCard), findsOneWidget);
      expect(find.byType(BuyButton), findsOneWidget);
      expect(_buy('₺19,99'), findsOneWidget);
      expect(find.text('EN AVANTAJLI'), findsNothing, reason: 'nothing to compare with');
      expect(find.text(_l.storeHeroTitle), findsNothing, reason: 'no Premium to sell');

      nav(tester).pop();
      await settle(tester);
      purchases.catalog = const [StoreProduct(AppInfo.productRemoveAds, '₺49,99', amount: 49.99, currencyCode: 'TRY')];
      await open(tester, const StoreScreen());
      expect(find.byType(PackRow), findsNothing, reason: 'no packs, no packs section');
      expect(find.byType(BuyButton), findsOneWidget);
      expect(_buy('Satın al · ₺49,99'), findsOneWidget);
    });

    testWidgets('while prices load the buttons wait, with still placeholders and no "…"', (tester) async {
      final purchases = FakePurchaseService(catalog: const []);
      await home(tester, purchases: purchases);
      purchases.catalog = _catalog();
      final gate = Completer<void>();
      purchases.hold = gate.future;
      await open(tester, const StoreScreen());

      expect(find.byType(BuyButton), findsNWidgets(3));
      for (final b in tester.widgetList<BuyButton>(find.byType(BuyButton))) {
        expect(b.onTap, isNull);
        expect(b.price, isNull);
      }
      expect(find.textContaining('…'), findsNothing);
      expect(find.text('Satın al · '), findsOneWidget, reason: 'the price slot holds a placeholder');
      expect(find.text(_l.storeUnavailable), findsNothing, reason: 'not before the store answers');

      gate.complete();
      purchases.hold = null;
      await settle(tester);
      expect(_buy('Satın al · ₺49,99'), findsOneWidget);
      expect(tester.widget<BuyButton>(_buy('₺19,99')).onTap, isNotNull);
    });

    testWidgets('a compact pack row in a sheet buys in place and reports back', (tester) async {
      final m = await home(tester);
      final start = m.profile.powerups[PowerupType.joker]!;
      var bought = 0;
      final ctx = tester.element(find.byType(Navigator).first);
      unawaited(
        showGameSheet<void>(
          ctx,
          builder: (_) => PackRow(entry: 'refill', compact: true, onPurchased: () => bought++),
        ),
      );
      await settle(tester);
      expect(find.byType(PackCard), findsNWidgets(2));
      expect(tester.widget<PackCard>(find.byType(PackCard).first).compact, isTrue);
      await tap(tester, _buy('₺49,99'));
      expect(bought, 1);
      expect(m.profile.powerups[PowerupType.joker], start + AppInfo.powerupsLargeAmount);
      expect(_toast(tester), (_l.packGranted(AppInfo.powerupsLargeAmount), AppIconName.gift));
      await toastGone(tester);
    });

    // A RenderFlex overflow is an exception in tests, so pumping is the check.
    for (final lang in const ['tr', 'en', 'de']) {
      testWidgets('$lang: the notice and a compact row fit 360x640 with the largest text', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2; // the app clamps this to 1.35
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final purchases = FakePurchaseService(catalog: const []);
        final m = await home(tester, purchases: purchases, locale: Locale(lang));
        tester.view.physicalSize = const Size(360, 640);
        await tester.pump();
        await open(tester, const StoreScreen());
        await tester.ensureVisible(find.byType(SecondaryButton));
        await settle(tester);
        nav(tester).pop();
        await settle(tester);

        purchases.catalog = _catalog();
        unawaited(m.refreshProducts());
        await tester.pump();
        final ctx = tester.element(find.byType(Navigator).first);
        unawaited(showGameSheet<void>(ctx, builder: (_) => const PackRow(entry: 'refill', compact: true)));
        await settle(tester);
        expect(find.byType(PackCard), findsNWidgets(2));
        expect(find.byType(BuyButton), findsNWidgets(2));
      });
    }
  });
}
