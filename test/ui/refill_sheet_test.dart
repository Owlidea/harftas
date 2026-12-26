// The in-game refill (karar 34). In a classic game a power-up with none left
// offers more from its own slot ('+') and from its row on the stuck panel
// ('+ Çekiç'): the refill sheet, opened only by that tap. It holds today's
// gift (opened right there, with no second offer), one free power-up
// ('+1 Çekiç' with the ad badge, or Premium's crown; the ad starts only on
// that row's tap), the two packs and Premium. Whatever is taken or bought is
// in the running game at once and stays after the next move. The stuck panel
// (1.3) leads with Yenile: '+1 Yenile' with the ad badge starts an ad on its
// own tap only and uses what it gives; the packs sit under it; a Premium
// owner takes '+1' there at once. The daily puzzle and the tutorial keep
// their own words.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/packs.dart';
import 'package:harfblok/ui/components/reward_badges.dart';
import 'package:harfblok/ui/components/widgets.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/game/stuck_panel.dart';
import 'package:harfblok/ui/game/refill_sheet.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);
const _tr = Locale('tr');
final _l = lookupL10n(_tr);
final _hammer = _l.powerupHammer; // Çekiç

/// The toast on screen now, as (text, icon), or null.
(String, AppIconName)? _toast(WidgetTester tester) {
  final live = find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true);
  if (live.evaluate().isEmpty) return null;
  final text = tester.widget<Text>(find.descendant(of: live.last, matching: find.byType(Text))).data!;
  final icon = tester.widget<ArtIcon>(find.descendant(of: live.last, matching: find.byType(ArtIcon))).name;
  return (text, icon);
}

/// The params of every [event] logged to [analytics], in order.
List<Map<String, Object?>> _logged(MemoryAnalytics analytics, String event) => [
  for (final (name, params) in analytics.events)
    if (name == event) params,
];

/// The row titled [title]: on the sheet or on the stuck panel.
Finder _row(String title) => find.widgetWithText(PowerupRow, title);

/// [badge] inside the row titled [title].
Finder _badgeIn(String title, Type badge) => find.descendant(of: _row(title), matching: find.byType(badge));

/// The power-up bar's slot for [name] with none left (semantics on).
Finder _emptySlot(String name) => find.bySemanticsLabel(_l.a11yPowerupEmpty(name));

/// The slot or row read as [name] with [n] left (semantics on).
Finder _count(String name, int n) => find.bySemanticsLabel(_l.a11yPowerup(name, n));

/// Places the first piece that fits, with the taps a player makes.
void _tapFirstFit(GameController c) {
  final s = c.state;
  for (var p = 0; p < s.hand.length; p++) {
    final piece = s.hand[p];
    if (piece == null) continue;
    final pos = Placement.positions(s.grid, piece.shape);
    if (pos.isEmpty) continue;
    final first = piece.shape.cells.first;
    c.tapPiece(p);
    c.tapCell(Grid.indexOf(pos.first.x + first.dx, pos.first.y + first.dy));
    expect(c.state.actions.last, isA<PlaceAction>(), reason: 'the tap placed the piece');
    return;
  }
  fail('nothing fits');
}

/// A classic game where nothing fits, with 1 Joker left and no Çekiç or
/// Yenile: the board is full but for single holes, and each piece in hand
/// needs four cells.
GameState _stuckGame(AppModel m) {
  final e = m.engine!;
  Piece piece(ShapeFamily f) {
    final shape = ShapeCatalog.byFamily[f]!.first;
    return Piece(shape, List.filled(shape.size, 'E'));
  }

  final s = e.newGame(
    seed: 5,
    mode: GameMode.classic,
    startedAt: m.clock(),
    powerups: {PowerupType.refresh: 0, PowerupType.joker: 1, PowerupType.hammer: 0},
  );
  return e.revalidate(
    s.copyWith(
      grid: Grid.fromRows([
        '.EEE.EEE',
        'EEEEEEEE',
        'EE.EEE.E',
        'EEEEEEEE',
        '.EEE.EEE',
        'EEEEEEEE',
        'EE.EEE.E',
        'EEEEEEEE',
      ]),
      hand: <Piece?>[piece(ShapeFamily.i4), piece(ShapeFamily.o4), piece(ShapeFamily.i4)],
    ),
  );
}

void main() {
  group('the game screen', () {
    setUpAll(() async {
      await loadAppFonts(); // the test font's square glyphs would overflow
      await AssetIndex.load();
      var fakeMs = 1e9;
      GameController.debugNow = () => fakeMs += 1000;
    });
    tearDownAll(() => GameController.debugNow = null);

    /// The app in Turkish on its home screen. Today's gift is already open
    /// unless [gift]; [owner] has Premium.
    Future<AppModel> home(
      WidgetTester tester, {
      FakeAdsService? ads,
      PurchaseService? purchases,
      MemoryAnalytics? analytics,
      bool owner = false,
      bool gift = false,
    }) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(
        () => buildTestApp(ads: ads, purchases: purchases, analytics: analytics, clock: () => _now),
      ))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true
        ..adsRemoved = owner;
      if (!gift) m.profile.giftDay = m.today.toString();
      await tester.pumpWidget(HarfBlokApp(model: m, locale: _tr));
      await tester.pump(const Duration(milliseconds: 1500));
      return m;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    /// Opens [s] on the game screen; returns the screen's controller.
    Future<GameController> play(WidgetTester tester, GameState s) async {
      tester.state<NavigatorState>(find.byType(Navigator).first).push(GameScreen.route(s));
      await settle(tester);
      return tester.widget<BoardView>(find.byType(BoardView)).controller;
    }

    /// A new classic game with no [type] left (the profile's count, which
    /// the game starts from, is 0).
    Future<GameController> playWithout(WidgetTester tester, AppModel m, PowerupType type) {
      m.profile.powerups[type] = 0;
      return play(tester, m.newClassicGame());
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await settle(tester);
    }

    final title = find.text(_l.refillTitle(_hammer)); // "Çekiç bitti"

    testWidgets('a free player: the empty slot offers more; opening the sheet alone shows no ad', (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final analytics = MemoryAnalytics();
      final m = await home(tester, ads: ads, analytics: analytics);
      final c = await playWithout(tester, m, PowerupType.hammer);

      expect(_emptySlot(_hammer), findsOneWidget);
      expect(_count(_hammer, 0), findsNothing, reason: "a '+', not a grey 0");
      expect(find.text('+'), findsOneWidget);
      expect(find.text(_l.refillTitle(_hammer)), findsNothing, reason: 'nothing opens by itself');

      await tap(tester, _emptySlot(_hammer));
      expect(title, findsOneWidget);
      expect(find.text(_l.powerupHammerDesc), findsOneWidget);
      expect(_logged(analytics, AnalyticsEvent.offerOpened), [
        {'entry': 'empty_slot', 'type': 'hammer'},
      ]);
      expect(ads.rewardedShown, 0, reason: 'opening the sheet shows no ad');

      // '+1 Çekiç' with the ad badge and today's count, read as one.
      expect(_badgeIn('+1 $_hammer', AdBadge), findsOneWidget);
      expect(_badgeIn('+1 $_hammer', PremiumBadge), findsNothing);
      expect(find.text(_l.refillFreeLeft(3)), findsOneWidget);
      expect(find.bySemanticsLabel('+1 $_hammer, ${_l.adA11y}. ${_l.refillFreeLeft(3)}'), findsOneWidget);
      // Packs with their prices, and Premium with its own.
      expect(find.widgetWithText(BuyButton, '₺19,99'), findsOneWidget);
      expect(find.text('tanesi ₺1,67'), findsOneWidget);
      expect(find.text(_l.refillPremium(AdConfig.freePowerupsPerDay)), findsOneWidget);
      expect(find.bySemanticsLabel('${_l.storePremium}, ${_l.buy}, ₺49,99'), findsOneWidget);
      expect(find.byType(PrimaryButton), findsNothing, reason: "today's gift is already open");
      expect(ads.rewardedShown, 0);

      await tap(tester, find.text(_l.close));
      expect(title, findsNothing);
      expect(c.phase, UiPhase.idle);
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('the small pack bought on the sheet: it closes, 3 Çekiç at once, kept after the next move', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final analytics = MemoryAnalytics();
      final m = await home(tester, analytics: analytics);
      final c = await playWithout(tester, m, PowerupType.hammer);

      await tap(tester, _emptySlot(_hammer));
      await tap(tester, find.widgetWithText(BuyButton, '₺19,99'));
      expect(title, findsNothing, reason: 'the sheet closed');
      const n = AppInfo.powerupsSmallAmount;
      expect(_count(_hammer, n), findsOneWidget, reason: 'on the bar at once');
      expect(c.state.powerup(PowerupType.hammer), n);
      expect(_toast(tester), (_l.packGranted(n), AppIconName.gift));
      expect(_logged(analytics, AnalyticsEvent.purchase), [
        {'product': AppInfo.productPowerupsSmall, 'entry': 'empty_slot', 'outcome': 'purchased'},
      ]);

      _tapFirstFit(c);
      await settle(tester);
      expect(c.phase, UiPhase.idle);
      expect(_count(_hammer, n), findsOneWidget, reason: 'kept after the move');
      expect(m.profile.powerups[PowerupType.hammer], n);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets("a free player's '+1 Çekiç' shows one ad on its tap; the power-up is in the game at once and stays", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads: ads);
      final c = await playWithout(tester, m, PowerupType.hammer);

      await tap(tester, _emptySlot(_hammer));
      expect(ads.rewardedShown, 0);
      await tap(tester, _row('+1 $_hammer'));
      expect(ads.rewardedShown, 1, reason: 'one ad, on that tap');
      expect(title, findsNothing, reason: 'the sheet closed');
      expect(c.state.powerup(PowerupType.hammer), 1, reason: 'in the running game at once');
      expect(_count(_hammer, 1), findsOneWidget);
      expect(_toast(tester), (_l.earnedPowerup(_hammer), AppIconName.gift));
      expect(m.freePowerupsLeft, AdConfig.freePowerupsPerDay - 1, reason: "one of today's");

      _tapFirstFit(c);
      await settle(tester);
      expect(c.state.powerup(PowerupType.hammer), 1, reason: 'kept after the move');
      expect(m.profile.powerups[PowerupType.hammer], 1);

      // The row works as the bar's: the power-up is usable now.
      await tester.tap(_count(_hammer, 1));
      await tester.pump();
      expect(c.phase, UiPhase.pickHammerCell);
      expect(ads.rewardedShown, 1);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets("an ad that cannot open says so and grants nothing; used up, its row is gone, Premium's too", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService()..fill = false;
      final m = await home(tester, ads: ads);
      final c = await playWithout(tester, m, PowerupType.hammer);

      await tap(tester, _emptySlot(_hammer));
      await tap(tester, _row('+1 $_hammer'));
      expect(_toast(tester), (_l.rewardNotReady, AppIconName.info));
      expect(title, findsOneWidget, reason: 'the sheet stays for another try');
      expect(c.state.powerup(PowerupType.hammer), 0);
      expect(m.freePowerupsLeft, AdConfig.freePowerupsPerDay, reason: 'nothing used');

      await tap(tester, find.text(_l.close));
      m.profile
        ..freePowerupDay = m.today.toString()
        ..freePowerupsUsed = AdConfig.freePowerupsPerDay;
      await tap(tester, _emptySlot(_hammer));
      expect(title, findsOneWidget, reason: 'packs are still offered');
      expect(find.widgetWithText(BuyButton, '₺19,99'), findsOneWidget);
      expect(_row('+1 $_hammer'), findsNothing);
      expect(find.byType(AdBadge), findsNothing, reason: 'no ad anywhere on it');
      expect(
        find.text(_l.refillPremium(AdConfig.freePowerupsPerDay)),
        findsNothing,
        reason: 'Premium only takes the ad off those, and none are left today',
      );

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    /// A tile of the stuck panel, read as [name] with [n] left.
    Finder tile(String name, int n, String desc) => find.bySemanticsLabel('${_l.a11yPowerup(name, n)}. $desc');

    testWidgets("stuck with 1 Joker and no Çekiç: '+ Çekiç' opens the sheet; after a pack it is still stuck, with 3", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final analytics = MemoryAnalytics();
      final m = await home(tester, ads: ads, analytics: analytics);
      await m.saveGame(_stuckGame(m), null);
      final c = await play(tester, m.savedClassic!);
      expect(c.phase, UiPhase.stuck);

      // Yenile leads, as none are left: '+1 Yenile' with the ad badge (its
      // tap alone starts the ad) and the packs. The others are tiles; an
      // empty one offers more. Nothing has started: no ad yet.
      expect(find.byType(StuckPanel), findsOneWidget);
      expect(find.text(_l.powerupRefreshDesc), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          '+1 ${_l.powerupRefresh}, ${_l.adA11y}. ${_l.refillFreeLeft(AdConfig.freePowerupsPerDay)}',
        ),
        findsOneWidget,
      );
      expect(find.byType(AdBadge), findsOneWidget);
      expect(find.textContaining('₺19,99'), findsOneWidget, reason: 'the small pack, priced, on the panel');
      expect(tile(_l.powerupJoker, 1, _l.powerupJokerDesc), findsOneWidget);
      expect(find.bySemanticsLabel('${_l.a11yPowerupEmpty(_hammer)} ${_l.powerupHammerDesc}'), findsOneWidget);
      expect(find.widgetWithText(QuietButton, _l.endGame), findsOneWidget);
      expect(ads.rewardedShown, 0);

      await tap(tester, find.bySemanticsLabel('${_l.a11yPowerupEmpty(_hammer)} ${_l.powerupHammerDesc}'));
      expect(title, findsOneWidget);
      expect(_logged(analytics, AnalyticsEvent.offerOpened), [
        {'entry': 'stuck_panel', 'type': 'refresh'},
        {'entry': 'stuck', 'type': 'hammer'},
      ]);
      expect(ads.rewardedShown, 0);

      await tap(tester, find.widgetWithText(BuyButton, '₺19,99'));
      expect(title, findsNothing, reason: 'the sheet closed first');
      expect(c.phase, UiPhase.stuck, reason: 'a grant moves no tile');
      const n = AppInfo.powerupsSmallAmount;
      expect(tile(_hammer, n, _l.powerupHammerDesc), findsOneWidget);
      expect(tile(_l.powerupJoker, 1 + n, _l.powerupJokerDesc), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          '${_l.stuckUse(_l.powerupRefresh)}. ${_l.a11yPowerup(_l.powerupRefresh, n)}',
        ),
        findsOneWidget,
        reason: 'Yenile is owned now: one tap uses it',
      );
      expect(find.byType(AdBadge), findsNothing, reason: 'no offer for what the player has');

      await tap(tester, tile(_hammer, n, _l.powerupHammerDesc));
      expect(c.phase, UiPhase.pickHammerCell);
      expect(find.text(_l.hammerPickCell), findsOneWidget);
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets("stuck, a free player: '+1 Yenile' shows one ad on its tap, then the hand is renewed", (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads: ads);
      await m.saveGame(_stuckGame(m), null);
      final c = await play(tester, m.savedClassic!);
      final hand = c.state.handCounter;

      await tap(
        tester,
        find.bySemanticsLabel(
          '+1 ${_l.powerupRefresh}, ${_l.adA11y}. ${_l.refillFreeLeft(AdConfig.freePowerupsPerDay)}',
        ),
      );
      expect(ads.rewardedShown, 1, reason: 'one ad, on that tap');
      expect(c.state.actions.last, isA<RefreshAction>(), reason: 'used at once: the reason it was asked for');
      expect(c.state.handCounter, greaterThan(hand));
      expect(c.state.powerup(PowerupType.refresh), 0, reason: 'given, then used');
      expect(m.freePowerupsLeft, AdConfig.freePowerupsPerDay - 1, reason: "one of today's");
      expect(_toast(tester), (_l.earnedPowerup(_l.powerupRefresh), AppIconName.gift));

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets("a Premium owner: '+1 Çekiç' on the stuck panel comes at once with the crown, never an ad", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService(ready: false); // an owner never needs one
      final m = await home(tester, ads: ads, owner: true);
      await m.saveGame(_stuckGame(m), null);
      final c = await play(tester, m.savedClassic!);

      // '+1 Yenile' with the crown leads; the empty Çekiç tile gives one too.
      expect(find.byType(PremiumBadge), findsOneWidget);
      expect(find.byType(AdBadge), findsNothing);
      final hammer = find.bySemanticsLabel('+1 $_hammer, ${_l.premiumA11y}. ${_l.powerupHammerDesc}');
      expect(hammer, findsOneWidget);

      await tap(tester, hammer);
      expect(title, findsNothing, reason: 'no sheet: it is given right here');
      expect(c.state.powerup(PowerupType.hammer), 1);
      expect(c.phase, UiPhase.pickHammerCell, reason: 'and taken up at once, to pick its cell');
      expect(_toast(tester), (_l.earnedPowerup(_hammer), AppIconName.gift));
      expect(m.freePowerupsLeft, AdConfig.freePowerupsPerDay - 1);
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets("a Premium owner with today's used up: the packs, and no '+1'", (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService(ready: false);
      final m = await home(tester, ads: ads, owner: true);
      m.profile
        ..freePowerupDay = m.today.toString()
        ..freePowerupsUsed = AdConfig.freePowerupsPerDay;
      await m.saveGame(_stuckGame(m), null);
      final c = await play(tester, m.savedClassic!);
      expect(c.phase, UiPhase.stuck);

      expect(find.text('+1 ${_l.powerupRefresh}'), findsNothing);
      expect(find.byType(PremiumBadge), findsNothing);
      expect(find.textContaining('₺19,99'), findsOneWidget);
      expect(find.text(_l.refillPremium(AdConfig.freePowerupsPerDay)), findsNothing);
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets("an owner's sheet: '+1' with the crown, at once; no Premium offer", (tester) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService(ready: false);
      final m = await home(tester, ads: ads, owner: true);
      final c = await playWithout(tester, m, PowerupType.hammer);

      await tap(tester, _emptySlot(_hammer));
      expect(_badgeIn('+1 $_hammer', PremiumBadge), findsOneWidget);
      expect(find.byType(AdBadge), findsNothing);
      expect(find.text(_l.refillPremium(AdConfig.freePowerupsPerDay)), findsNothing);

      await tap(tester, _row('+1 $_hammer'));
      expect(title, findsNothing);
      expect(c.state.powerup(PowerupType.hammer), 1);
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    for (final owner in [false, true]) {
      final n = owner ? 2 : 1;
      testWidgets("today's gift opens right on the sheet: +$n${owner ? ' for an owner' : ''}, no second offer", (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final ads = FakeAdsService();
        final m = await home(tester, ads: ads, owner: owner, gift: true);
        final gift = m.dailyGiftType;
        // The sheet is about another power-up than today's gift.
        final need = PowerupType.values.firstWhere((t) => t != gift);
        final needName = powerupName(_l, need);
        final c = await playWithout(tester, m, need);
        final before = c.state.powerup(gift);

        await tap(tester, _emptySlot(needName));
        final button = find.widgetWithText(PrimaryButton, _l.refillGift(n, powerupName(_l, gift)));
        expect(button, findsOneWidget, reason: 'first, above the rest');
        await tap(tester, button);

        expect(c.state.powerup(gift), before + n, reason: 'in the running game at once');
        expect(m.profile.giftDay, m.today.toString(), reason: "today's gift is taken");
        expect(_toast(tester), (_l.giftGot(n, powerupName(_l, gift)), AppIconName.gift));
        expect(find.text(_l.giftDoubleFree), findsNothing, reason: 'no offer to double it');
        expect(find.byType(PrimaryButton), findsNothing, reason: 'the gift row is gone');
        expect(find.text(_l.refillTitle(needName)), findsOneWidget, reason: 'still out of $needName: the sheet stays');
        expect(ads.rewardedShown, 0);

        expect(tester.takeException(), isNull);
        semantics.dispose();
        m.dispose();
      });
    }

    testWidgets("today's gift of the very power-up that ran out closes the sheet", (tester) async {
      final semantics = tester.ensureSemantics();
      final m = await home(tester, gift: true);
      final gift = m.dailyGiftType;
      final name = powerupName(_l, gift);
      final c = await playWithout(tester, m, gift);

      await tap(tester, _emptySlot(name));
      await tap(tester, find.widgetWithText(PrimaryButton, _l.refillGift(1, name)));
      expect(find.text(_l.refillTitle(name)), findsNothing);
      expect(c.state.powerup(gift), 1);
      expect(_count(name, 1), findsOneWidget);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets("Premium bought on the sheet: it closes, Premium's sheet opens over the game, its gift lands here", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final ads = FakeAdsService();
      final m = await home(tester, ads: ads);
      final c = await playWithout(tester, m, PowerupType.hammer);
      final before = {for (final t in PowerupType.values) t: c.state.powerup(t)};

      await tap(tester, _emptySlot(_hammer));
      await tap(tester, find.bySemanticsLabel('${_l.storePremium}, ${_l.buy}, ₺49,99'));
      expect(m.profile.adsRemoved, isTrue);
      expect(title, findsNothing, reason: 'the refill sheet closed');
      expect(find.text(_l.storeOwnedTitle), findsOneWidget, reason: "Premium's own sheet, over the game");
      for (final t in PowerupType.values) {
        expect(c.state.powerup(t), before[t]! + PremiumPerks.welcomeEach, reason: 'the welcome gift, in this game');
      }
      expect(_toast(tester), (_l.premiumWelcome(PremiumPerks.welcomeEach), AppIconName.crown));

      await tap(tester, find.text(_l.ok));
      expect(find.text(_l.storeOwnedTitle), findsNothing);
      expect(_count(_hammer, PremiumPerks.welcomeEach), findsOneWidget);
      expect(ads.rewardedShown, 0);

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('nothing to sell: one quiet line instead of the packs and Premium', (tester) async {
      final semantics = tester.ensureSemantics();
      final m = await home(tester, purchases: FakePurchaseService(catalog: const []));
      await playWithout(tester, m, PowerupType.hammer);

      await tap(tester, _emptySlot(_hammer));
      expect(title, findsOneWidget);
      expect(find.text(_l.storeUnavailable), findsOneWidget);
      expect(find.byType(BuyButton), findsNothing);
      expect(_row('+1 $_hammer'), findsOneWidget, reason: 'the free one is still there');

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });

    testWidgets('nothing to offer at all (no store, no ads, gift taken): the slot keeps its 0 and only says so', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(
        () => buildTestApp(ads: NoAdsService(), purchases: NoPurchaseService(), clock: () => _now),
      ))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true
        ..giftDay = m.today.toString();
      await tester.pumpWidget(HarfBlokApp(model: m, locale: _tr));
      await tester.pump(const Duration(milliseconds: 1500));
      await playWithout(tester, m, PowerupType.hammer);

      expect(_count(_hammer, 0), findsOneWidget);
      expect(_emptySlot(_hammer), findsNothing);
      await tap(tester, _count(_hammer, 0));
      expect(title, findsNothing);
      expect(_toast(tester), (_l.noPowerupLeft, AppIconName.info));

      expect(tester.takeException(), isNull);
      semantics.dispose();
      m.dispose();
    });
  });

  group('the controller', () {
    test('only a classic game asks for more; the daily puzzle and the tutorial keep their words', () async {
      final m = await buildTestApp(clock: () => _now);
      m.profile.powerups
        ..[PowerupType.hammer] = 0
        ..[PowerupType.joker] = 2;
      final asked = <PowerupType>[];
      var answer = true;
      bool need(PowerupType t) {
        asked.add(t);
        return answer;
      }

      // Classic: the screen opens the sheet, and the tap says nothing more.
      final c = GameController(app: m, state: m.newClassicGame())..onNeedPowerup = need;
      addTearDown(c.dispose);
      c.tapPowerup(PowerupType.joker);
      expect(c.phase, UiPhase.pickJokerCell);
      c.tapPowerup(PowerupType.hammer);
      expect(asked, [PowerupType.hammer]);
      expect(c.toasts, isEmpty);
      expect(c.phase, UiPhase.idle, reason: 'the Joker target is dropped');

      // Nothing to offer: it only says none are left.
      answer = false;
      c.tapPowerup(PowerupType.hammer);
      expect(asked, [PowerupType.hammer, PowerupType.hammer]);
      expect(c.toasts.single, isA<TextToast>().having((t) => t.kind, 'kind', TextToastKind.noPowerupLeft));
      c.toasts.clear();

      // Never during a move or a drag.
      answer = true;
      c.phase = UiPhase.resolving;
      c.tapPowerup(PowerupType.hammer);
      c.phase = UiPhase.dragging;
      c.tapPowerup(PowerupType.hammer);
      expect(asked, hasLength(2));
      c.phase = UiPhase.idle;
      c.toasts.clear();

      // The daily puzzle has no power-ups (karar 15).
      final daily = GameController(app: m, state: await m.dailyGame(), dailyDay: m.today)..onNeedPowerup = need;
      addTearDown(daily.dispose);
      daily.tapPowerup(PowerupType.hammer);
      expect(daily.toasts.single, isA<TextToast>().having((t) => t.kind, 'kind', TextToastKind.dailyNoPowerups));

      // The tutorial never opens a sheet.
      final tutorial = GameController(app: m, state: m.newClassicGame(), tutorial: true)..onNeedPowerup = need;
      addTearDown(tutorial.dispose);
      tutorial.tapPowerup(PowerupType.hammer);
      expect(tutorial.toasts.single, isA<TextToast>().having((t) => t.kind, 'kind', TextToastKind.noPowerupLeft));

      expect(asked, hasLength(2));
      m.dispose();
    });
  });
}
