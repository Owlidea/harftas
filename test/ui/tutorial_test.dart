// The first-play tutorial must build its board in every word language
// (the board was reported blank on Android 1.1.0).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/audio_service.dart';
import 'package:harfblok/services/consent_service.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/haptics_service.dart';
import 'package:harfblok/services/notification_service.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/screens/tutorial_screen.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 11, 24, 9);

Future<AppModel> _model() async {
  const crash = ConsoleCrashReporter();
  final store = JsonStore(MemoryBackend(), crash: crash);
  final m = AppModel(
    AppServices(
      games: GameRepository(store),
      profiles: ProfileRepository(store),
      audio: SilentAudioService(),
      haptics: NoHaptics(),
      analytics: MemoryAnalytics(),
      crash: crash,
      ads: FakeAdsService(),
      purchases: FakePurchaseService(),
      notifications: NoopNotifications(),
      consent: NoConsentNeeded(),
    ),
    clock: () => _now,
  );
  await m.init(rootBundle);
  m.profile
    ..tutorialDone = true
    ..introSeen = true
    // A best score so the game-over sheet shows its record / next-goal lines.
    ..bestScore = 120;
  return m;
}


void main() {
  setUpAll(() async {
    // The shipped typeface: the test font's square glyphs would overflow on their own.
    final loader = FontLoader('AppFont');
    for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.endsWith('.ttf'))) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await loader.load();
    await AssetIndex.load();
    var fakeMs = 1e9;
    GameController.debugNow = () => fakeMs += 1000;
  });
  tearDownAll(() => GameController.debugNow = null);

  for (final lang in const ['tr', 'en', 'de']) {
    testWidgets('$lang: tutorial builds its board on a phone', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(_model))!;
      m.profile.tutorialDone = false;
      await tester.pumpWidget(HarfBlokApp(model: m, locale: Locale(lang)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.push(TutorialScreen.route(thenPlay: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      expect(find.byType(BoardView), findsOneWidget);
    });
  }

  // A first launch asks nothing while the intro and the tutorial are on
  // screen; consent (then, on iOS, the tracking prompt) comes once the
  // tutorial ends. Skipping it ends it the same way as its last button
  // (TutorialScreen._finish).
  testWidgets('consent is asked once the tutorial ends, not before', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final consent = _Consent();
    final ads = FakeAdsService();
    final m = (await tester.runAsync(() async {
      final m = newTestModel(ads: ads, consent: consent, clock: () => _now);
      await m.init(rootBundle);
      return m;
    }))!;
    m.profile.introSeen = true;
    expect(m.profile.tutorialDone, isFalse);
    await tester.pumpWidget(HarfBlokApp(model: m, locale: const Locale('tr')));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(consent.asked, 0, reason: 'nothing at launch');
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    // From the help screen: it ends back on Home, with no game started.
    nav.push(TutorialScreen.route());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(consent.asked, 0, reason: 'nothing over the tutorial');
    expect(ads.initCalls, 0);

    await tester.tap(find.text(lookupL10n(const Locale('tr')).tutorialSkip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(m.profile.tutorialDone, isTrue);
    expect(find.byType(TutorialScreen), findsNothing);
    expect(find.byType(GameScreen), findsNothing);
    expect(consent.asked, 1);
    expect(ads.initCalls, 1);
    expect(m.rewardOffersVisible, isTrue, reason: 'the first game over can offer Devam Et');
    nav.push(GameScreen.route(m.newClassicGame()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(consent.asked, 1, reason: 'the first game does not ask again');
    expect(tester.takeException(), isNull);
    m.dispose();
  });
}

/// The consent form; counts how often it was shown.
class _Consent implements ConsentService {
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
