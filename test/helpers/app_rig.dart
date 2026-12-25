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
/// ready and pays at once), [FakePurchaseService] (its purchases dated by
/// [clock], as the model's pack ledger is), [MemoryAnalytics], no
/// consent prompt, no notifications, silent audio, no haptics, the console
/// [crash] reporter, and a [JsonStore] over a fresh [MemoryBackend]. Pass the
/// ones a test inspects or scripts, and a [store] to start from saved data.
/// [clock] defaults to the wall clock. Consent has been asked and the ad SDK
/// started ([AppModel.ensureAds]), as for a player past the tutorial, so
/// rewarded offers show as they would in play (a test of the first run, when
/// nothing is asked yet, starts a [newTestModel] itself), and the store's
/// products are fetched ([AppModel.purchasesStarted]), as they are soon
/// after launch.
Future<AppModel> buildTestApp({
  AdsService? ads,
  PurchaseService? purchases,
  ConsentService? consent,
  NotificationService? notifications,
  HapticsService? haptics,
  AudioService? audio,
  Analytics? analytics,
  CrashReporter? crash,
  DateTime Function()? clock,
  JsonStore? store,
}) async {
  final m = newTestModel(
    ads: ads,
    purchases: purchases,
    consent: consent,
    notifications: notifications,
    haptics: haptics,
    audio: audio,
    analytics: analytics,
    crash: crash,
    clock: clock,
    store: store,
  );
  await m.init(rootBundle);
  await m.ensureAds();
  await m.purchasesStarted;
  return m;
}

/// The model [buildTestApp] starts, before `init`: for a test that starts it
/// itself, say from an asset bundle that holds the dictionaries back.
AppModel newTestModel({
  AdsService? ads,
  PurchaseService? purchases,
  ConsentService? consent,
  NotificationService? notifications,
  HapticsService? haptics,
  AudioService? audio,
  Analytics? analytics,
  CrashReporter? crash,
  DateTime Function()? clock,
  JsonStore? store,
}) {
  TestWidgetsFlutterBinding.ensureInitialized(); // rootBundle needs a binding
  final reporter = crash ?? const ConsoleCrashReporter();
  final s = store ?? JsonStore(MemoryBackend(), crash: reporter);
  return AppModel(
    AppServices(
      games: GameRepository(s),
      profiles: ProfileRepository(s),
      audio: audio ?? SilentAudioService(),
      haptics: haptics ?? NoHaptics(),
      analytics: analytics ?? MemoryAnalytics(),
      crash: reporter,
      ads: ads ?? FakeAdsService(),
      purchases: purchases ?? FakePurchaseService(clock: clock),
      notifications: notifications ?? NoopNotifications(),
      consent: consent ?? NoConsentNeeded(),
    ),
    clock: clock,
  );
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

/// Plays the first legal placement in [m]'s saved classic game and saves it,
/// as the game screen does after a move; returns the new state.
Future<GameState> playOneMove(AppModel m) async {
  final s = m.savedClassic!;
  for (var p = 0; p < s.hand.length; p++) {
    final piece = s.hand[p];
    if (piece == null) continue;
    final pos = Placement.positions(s.grid, piece.shape);
    if (pos.isEmpty) continue;
    final next = m.engineFor(s.language)!.apply(s, PlaceAction(p, pos.first.x, pos.first.y)).state;
    await m.saveGame(next, null);
    return next;
  }
  fail('no legal move');
}
