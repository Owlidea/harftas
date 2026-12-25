import 'package:flutter/foundation.dart';

/// Analytics events (spec 15). No personal data: only game facts.
abstract interface class Analytics {
  void log(String event, [Map<String, Object?> params = const {}]);
}

abstract final class AnalyticsEvent {
  static const appOpen = 'app_open';
  static const tutorialStep = 'tutorial_step';
  static const tutorialSkip = 'tutorial_skip';
  static const gameStart = 'game_start';
  static const move = 'move';
  static const wordFormed = 'word_formed';
  static const combo = 'combo';
  static const powerupUsed = 'powerup_used';
  static const gameOver = 'game_over';
  static const continueUsed = 'continue_used';
  static const dailyCompleted = 'daily_completed';
  static const shareTapped = 'share_tapped';
  static const missionCompleted = 'mission_completed';
  static const levelUp = 'level_up';
  static const adShown = 'ad_shown';
  static const adRewarded = 'ad_rewarded';
  static const adUnavailable = 'ad_unavailable'; // a reward was tapped, no ad could open
  static const purchase = 'purchase';
  static const settingsChanged = 'settings_changed';
  static const xpDoubled = 'xp_doubled';
  static const streakRepaired = 'streak_repaired';
  static const dailyGift = 'daily_gift';
  static const freePowerup = 'free_powerup'; // one of today's free power-ups was granted
  static const packRecovered = 'pack_recovered'; // a pack arrived from the store's history, no purchase running
  static const packHistoryMissing = 'pack_history_missing'; // a bought pack the history never listed, granted anyway
  static const premiumWelcome = 'premium_welcome'; // Premium's one-time welcome gift was given
  static const premiumRevoked = 'premium_revoked'; // the store says Premium was refunded
  static const offerOpened = 'iap_offer_opened'; // the player opened an in-game offer: {entry, type}
}

class ConsoleAnalytics implements Analytics {
  const ConsoleAnalytics();
  @override
  void log(String event, [Map<String, Object?> params = const {}]) {
    if (kDebugMode) debugPrint('[analytics] $event $params');
  }
}

/// Records events in memory (tests).
class MemoryAnalytics implements Analytics {
  final List<(String, Map<String, Object?>)> events = [];
  @override
  void log(String event, [Map<String, Object?> params = const {}]) => events.add((event, params));
}
