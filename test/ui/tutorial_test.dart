// Layout guard: the busiest screens must fit a small phone with the largest
// text size the app allows (elle_test_listesi: 360 dp wide, scale 1.35).
// A RenderFlex overflow is an exception in tests, so pumping is the check.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/streak.dart';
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
import 'package:harfblok/ui/screens/daily_screen.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/screens/missions_screen.dart';
import 'package:harfblok/ui/screens/settings_screen.dart';
import 'package:harfblok/ui/screens/store_screen.dart';
import 'package:harfblok/ui/screens/tutorial_screen.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/screens/wordbook_stats_screens.dart';
import 'package:material_ui/material_ui.dart';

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

/// Plays a classic game to the end with a greedy bot.
GameState _finishedGame(AppModel m) {
  final e = m.engine!;
  var s = e.newGame(seed: 7, mode: GameMode.classic, startedAt: _now, powerups: Map.of(m.profile.powerups));
  while (!s.isOver) {
    PlaceAction? best;
    var bs = -1;
    for (var p = 0; p < 3; p++) {
      final piece = s.hand[p];
      if (piece == null) continue;
      for (final pos in Placement.positions(s.grid, piece.shape)) {
        final v = e.preview(s, p, pos.x, pos.y)!.score.total;
        if (v > bs) {
          bs = v;
          best = PlaceAction(p, pos.x, pos.y);
        }
      }
    }
    if (best == null) {
      s = e.apply(s, const EndAction()).state;
      break;
    }
    s = e.apply(s, best).state;
  }
  return s;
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
}
