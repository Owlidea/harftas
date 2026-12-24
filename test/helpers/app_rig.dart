// Shared test rig: an AppModel started the way the app starts it, over
// in-memory storage and fake services, and a greedy bot that plays a classic
// game to its end or picks one move at a time.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/repositories.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/audio_service.dart';
import 'package:harfblok/services/consent_service.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/haptics_service.dart';
import 'package:harfblok/services/notification_service.dart';
import 'package:harfblok/services/purchase_service.dart';

/// An [AppModel] after `init(rootBundle)`: settings, profile and the
/// dictionaries of its word language are loaded.
///
/// Every service is a fake unless given: [FakeAdsService] (an ad is always
/// ready and pays at once), [FakePurchaseService], [MemoryAnalytics], no
/// consent prompt, no notifications, silent audio, no haptics, and a
/// [JsonStore] over a fresh [MemoryBackend]. Pass the ones a test inspects or
/// scripts, and a [store] to start from saved data. [clock] defaults to the
/// wall clock. Consent has been asked and the ad SDK started
/// ([AppModel.adsStarted]), so rewarded offers show as they would in play.
Future<AppModel> buildTestApp({
  AdsService? ads,
  PurchaseService? purchases,
  ConsentService? consent,
  NotificationService? notifications,
  HapticsService? haptics,
  AudioService? audio,
  Analytics? analytics,
  DateTime Function()? clock,
  JsonStore? store,
}) async {
  TestWidgetsFlutterBinding.ensureInitialized(); // rootBundle needs a binding
  const crash = ConsoleCrashReporter();
  final s = store ?? JsonStore(MemoryBackend(), crash: crash);
  final m = AppModel(
    AppServices(
      games: GameRepository(s),
      profiles: ProfileRepository(s),
      audio: audio ?? SilentAudioService(),
      haptics: haptics ?? NoHaptics(),
      analytics: analytics ?? MemoryAnalytics(),
      crash: crash,
      ads: ads ?? FakeAdsService(),
      purchases: purchases ?? FakePurchaseService(),
      notifications: notifications ?? NoopNotifications(),
      consent: consent ?? NoConsentNeeded(),
    ),
    clock: clock,
  );
  await m.init(rootBundle);
  await m.adsStarted;
  return m;
}

/// A classic game in [m]'s word language, played to its end by a greedy bot
/// that always takes the best-scoring placement; the same [seed] gives the
/// same game. Starts with the profile's powerups (unused), at `m.clock()`.
/// Nothing is saved or recorded: the model is not changed.
GameState finishedClassicGame(AppModel m, {int seed = 7}) {
  final e = m.engine!;
  var s = e.newGame(seed: seed, mode: GameMode.classic, startedAt: m.clock(), powerups: Map.of(m.profile.powerups));
  while (!s.isOver) {
    final best = greedyPlacement(e, s);
    if (best == null) {
      s = e.apply(s, const EndAction()).state;
      break;
    }
    s = e.apply(s, best).state;
  }
  return s;
}

/// The greedy bot's move in [s]: the placement that scores the most right
/// now (the first one found on a tie), or null when no piece fits.
PlaceAction? greedyPlacement(GameEngine e, GameState s) {
  PlaceAction? best;
  var bs = -1;
  for (var p = 0; p < s.hand.length; p++) {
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
  return best;
}
