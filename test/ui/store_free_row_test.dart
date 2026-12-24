// The Shop's free power-up: 3 a day for everyone (karar 34). The row names
// what one tap gives, with that power-up's artwork, and how many are left
// today; each tap is one opt-in ad. A Premium owner sees the Premium badge,
// gets each one with no ad at all and has the same cap. Once today's are used
// up the row turns quiet: it says when more come, carries no badge and opens
// nothing. The next Istanbul day it is back.
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/reward_badges.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/store_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

const _tr = Locale('tr');
final _l = lookupL10n(_tr);

/// The free row: its one semantics node is labelled after its title.
final _row = find.bySemanticsLabel(RegExp('^${RegExp.escape(_l.freeTitle)}\\. '));

/// [type] inside the free row.
Finder _inRow(Type type) => find.descendant(of: _row, matching: find.byType(type));

/// The 3D artwork of [icon] inside the free row.
Finder _artInRow(AppIconName icon) => find.descendant(
  of: _row,
  matching: find.byWidgetPredicate(
    (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == AssetPaths.powerupArtwork(icon),
  ),
);

void main() {
  setUpAll(() async {
    await loadAppFonts(); // the test font's square glyphs would overflow
    await AssetIndex.load();
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  // Tuesday 24 November 2026, noon in Istanbul; a test may move it.
  var now = DateTime.utc(2026, 11, 24, 9);

  /// The app in Turkish on its home screen, over [ads]; [owner] has Premium.
  Future<AppModel> home(WidgetTester tester, FakeAdsService ads, {bool owner = false}) async {
    now = DateTime.utc(2026, 11, 24, 9);
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = (await tester.runAsync(() => buildTestApp(ads: ads, clock: () => now)))!;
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

  Future<void> openStore(WidgetTester tester) async {
    nav(tester).push(MaterialPageRoute<void>(builder: (_) => const StoreScreen()));
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await settle(tester);
  }

  testWidgets('free player: 3 → 0, one ad each for the named power-up, then "back tomorrow"', (tester) async {
    final semantics = tester.ensureSemantics();
    final ads = FakeAdsService();
    final m = await home(tester, ads);
    m.profile.powerups
      ..[PowerupType.refresh] = 1
      ..[PowerupType.joker] = 1
      ..[PowerupType.hammer] = 0;
    await openStore(tester);

    // Each tap gives the kind the player has fewest of, named (and drawn)
    // before the tap; ties go Yenile, Joker, Çekiç.
    final steps = [
      ('Çekiç', AppIconName.powerupHammer, PowerupType.hammer),
      ('Yenile', AppIconName.powerupRefresh, PowerupType.refresh),
      ('Joker', AppIconName.powerupJoker, PowerupType.joker),
    ];
    for (var i = 0; i < steps.length; i++) {
      final (name, icon, type) = steps[i];
      final subtitle = '+1 $name · bugün ${3 - i} hak kaldı';
      expect(find.text(subtitle), findsOneWidget, reason: 'step ${i + 1}');
      expect(_artInRow(icon), findsOneWidget, reason: "$name's artwork");
      expect(_inRow(AdBadge), findsOneWidget);
      expect(
        tester.getSemantics(_row),
        isSemantics(
          label: 'Ücretsiz güçlendirici. $subtitle, reklam gösterilir',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      final before = m.profile.powerups[type]!;
      await tapText(tester, subtitle);
      expect(ads.rewardedShown, i + 1, reason: 'one ad per tap');
      expect(m.profile.powerups[type], before + 1);
    }
    expect(m.freePowerupsLeft, 0);

    // Used up: quiet, no CTA, no badge, nothing to tap.
    expect(find.text('Bugünlük bitti, yarın yenilenir'), findsOneWidget);
    expect(find.text(_l.freeCtaNoAds), findsNothing);
    expect(_inRow(AdBadge), findsNothing);
    expect(_inRow(PremiumBadge), findsNothing);
    for (final icon in [AppIconName.powerupRefresh, AppIconName.powerupJoker, AppIconName.powerupHammer]) {
      expect(_artInRow(icon), findsNothing, reason: 'nothing named any more');
    }
    expect(
      tester.getSemantics(_row),
      isSemantics(
        label: 'Ücretsiz güçlendirici. Bugünlük bitti, yarın yenilenir',
        isButton: false,
        hasTapAction: false,
      ),
    );
    final inventory = Map.of(m.profile.powerups);
    await tapText(tester, 'Bugünlük bitti, yarın yenilenir');
    expect(ads.rewardedShown, 3, reason: 'no fourth ad');
    expect(m.profile.powerups, inventory);
    expect(find.text(_l.rewardNotReady), findsNothing, reason: 'nothing to wait for');

    // Istanbul midnight: back with today's three.
    nav(tester).pop();
    await settle(tester);
    now = DateTime.utc(2026, 11, 24, 21, 1); // 00:01 on the 25th in Istanbul
    await openStore(tester);
    expect(find.text('+1 Çekiç · bugün 3 hak kaldı'), findsOneWidget);
    expect(_inRow(AdBadge), findsOneWidget);

    expect(tester.takeException(), isNull);
    semantics.dispose();
    m.dispose();
  });

  testWidgets('Premium owner: the crown badge, each one at once with no ad, and the same cap', (tester) async {
    final semantics = tester.ensureSemantics();
    final ads = FakeAdsService(ready: false); // an owner never needs one
    final m = await home(tester, ads, owner: true);
    await openStore(tester);

    final names = ['Yenile', 'Joker', 'Çekiç']; // from 3 of each: ties go in order
    for (var i = 0; i < 3; i++) {
      final subtitle = '+1 ${names[i]} · bugün ${3 - i} hak kaldı';
      expect(find.text(subtitle), findsOneWidget, reason: 'step ${i + 1}');
      expect(_inRow(PremiumBadge), findsOneWidget, reason: 'the crown, not the ad badge');
      expect(_inRow(AdBadge), findsNothing);
      expect(find.bySemanticsLabel('Ücretsiz güçlendirici. $subtitle, Premium ile anında'), findsOneWidget);
      await tapText(tester, subtitle);
    }
    expect(m.profile.powerups, {for (final t in PowerupType.values) t: 4});
    expect(find.text('Bugünlük bitti, yarın yenilenir'), findsOneWidget, reason: 'owners have the same cap');
    expect(_inRow(PremiumBadge), findsNothing);
    expect(ads.rewardedShown, 0);

    expect(tester.takeException(), isNull);
    semantics.dispose();
    m.dispose();
  });
}
