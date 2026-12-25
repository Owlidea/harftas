import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/app_info.dart';
import 'crash_reporter.dart';

enum RewardPlacement { continueGame, earnPowerup, doubleXp, streakRepair, dailyGift }

/// How one rewarded call ended.
enum RewardOutcome {
  /// The ad ran to its reward: grant it.
  rewarded,

  /// The ad opened but the player closed it before the reward: grant
  /// nothing, and say nothing.
  closedEarly,

  /// No ad opened: none loaded in time, ads are not allowed, or the player
  /// left the control before one loaded. Grant nothing; a caller still on
  /// screen says so (l10n rewardNotReady).
  unavailable,
}

/// Ads behind an interface (spec 12). Rewarded only: an ad starts only after
/// the player taps a reward and never opens on its own (karar 34).
abstract interface class AdsService {
  /// Starts the ad SDK. Call only after consent allows ad requests: nothing
  /// is requested before.
  Future<void> init();

  /// Opens a rewarded ad for [placement] and completes once it is gone.
  ///
  /// With no ad loaded it starts a load at once and waits up to [wait] for
  /// it; the wait only awaits, the UI stays usable. [stillWanted] is asked
  /// just before the ad opens: false (the player has meanwhile closed the
  /// sheet, left the screen or started a game) keeps the ad unshown for a
  /// later tap and completes [RewardOutcome.unavailable], so an ad never
  /// opens over another screen.
  Future<RewardOutcome> showRewarded(
    RewardPlacement placement, {
    Duration wait = AdConfig.rewardedWait,
    bool Function()? stillWanted,
  });

  /// True while an ad is loaded and a tap would open it at once. Reward
  /// badges show a spinner while it is false.
  ValueListenable<bool> get rewardedReady;

  /// False where the platform has no ads at all (web release): rewarded
  /// entry points are hidden instead of failing.
  bool get supported;

  /// Premium is on: stops loading ads and retrying, and drops the one kept
  /// ready, so nothing more is fetched for an owner. Nothing shows until
  /// [resume].
  void suspend();

  /// Premium was refunded: ads load again if the SDK has started, or as
  /// soon as it does.
  void resume();
}

/// Web / desktop release: no ads. Rewarded actions are hidden in the UI.
class NoAdsService implements AdsService {
  @override
  Future<void> init() async {}
  @override
  final ValueListenable<bool> rewardedReady = ValueNotifier(false);
  @override
  bool get supported => false;
  @override
  Future<RewardOutcome> showRewarded(
    RewardPlacement placement, {
    Duration wait = AdConfig.rewardedWait,
    bool Function()? stillWanted,
  }) async => RewardOutcome.unavailable;
  @override
  void suspend() {}
  @override
  void resume() {}
}

/// Development / test implementation: no SDK, and a shown ad pays its reward
/// at once. Ready by default, so debug builds behave as before. Tests script
/// the rest: [readyNotifier] (an ad is loaded; a tap waits for it like the
/// real service), [fill] (false: no ad can be had), [earn] (false: the player
/// closes the ad early) and [maxWait] (caps the wait, so the not-ready path
/// takes milliseconds in a test). While [suspended] no ad shows.
class FakeAdsService implements AdsService {
  FakeAdsService({bool ready = true, this.maxWait}) : readyNotifier = ValueNotifier(ready);

  final ValueNotifier<bool> readyNotifier;
  bool fill = true;
  bool earn = true;
  Duration? maxWait;
  int initCalls = 0;
  int rewardedShown = 0;
  bool suspended = false;

  @override
  Future<void> init() async => initCalls++;

  @override
  void suspend() => suspended = true;
  @override
  void resume() => suspended = false;

  @override
  ValueListenable<bool> get rewardedReady => readyNotifier;
  @override
  bool get supported => true;

  @override
  Future<RewardOutcome> showRewarded(
    RewardPlacement placement, {
    Duration wait = AdConfig.rewardedWait,
    bool Function()? stillWanted,
  }) async {
    final cap = maxWait;
    final ready = await _untilReady(readyNotifier, cap != null && cap < wait ? cap : wait);
    if (!ready || suspended || !fill || !(stillWanted?.call() ?? true)) return RewardOutcome.unavailable;
    rewardedShown++;
    return earn ? RewardOutcome.rewarded : RewardOutcome.closedEarly;
  }
}

/// True as soon as [ready] is true (at once if it already is), false when
/// [wait] runs out first.
Future<bool> _untilReady(ValueListenable<bool> ready, Duration wait) {
  if (ready.value) return Future.value(true);
  final done = Completer<bool>();
  void onChange() {
    if (ready.value && !done.isCompleted) done.complete(true);
  }

  ready.addListener(onChange);
  final timer = Timer(wait, () {
    if (!done.isCompleted) done.complete(false);
  });
  return done.future.whenComplete(() {
    timer.cancel();
    ready.removeListener(onChange);
  });
}

/// When [AdMobAdsService] tries a failed rewarded load again, with no tap
/// needed: after 15 s, then 60 s, then every 5 minutes until one loads.
abstract final class AdRetry {
  /// The pause after failed attempt [n] (0 is the first).
  static Duration delay(int n) => switch (n) {
    <= 0 => const Duration(seconds: 15),
    1 => const Duration(seconds: 60),
    _ => const Duration(minutes: 5),
  };
}

/// The parts of the Google Mobile Ads SDK that [AdMobAdsService] uses: the
/// SDK itself in the app, a script in tests.
abstract interface class RewardedSdk {
  /// Applies the request configuration, then starts the SDK.
  Future<void> start();

  /// Requests one rewarded ad. Later, exactly one of [onLoaded] or
  /// [onFailed] runs.
  void load({required void Function(RewardedAdHandle ad) onLoaded, required void Function(String error) onFailed});
}

/// One loaded rewarded ad.
abstract interface class RewardedAdHandle {
  /// Opens the ad full screen. [onReward] runs when the player earns the
  /// reward, [onDismissed] when the ad closes, [onFailed] when it cannot
  /// open.
  void show({required VoidCallback onReward, required VoidCallback onDismissed, required VoidCallback onFailed});

  void dispose();
}

/// Google AdMob, with Unity Ads and Meta Audience Network through mediation.
/// [init] runs only once consent allows ads (ConsentService), and nothing
/// loads before it. One rewarded ad is kept ready: a failed load is tried
/// again by [AdRetry], so an ad arrives without a tap once the network is
/// back, and an ad older than [AdConfig.rewardedMaxAge] is replaced. All of
/// it stops while [suspend]ed (Premium).
class AdMobAdsService implements AdsService {
  AdMobAdsService({
    required this.crash,
    @visibleForTesting RewardedSdk? sdk,
    @visibleForTesting DateTime Function()? clock,
  }) : _sdk = sdk ?? const _GoogleRewardedSdk(),
       _clock = clock ?? DateTime.now;

  final CrashReporter crash;
  final RewardedSdk _sdk;
  final DateTime Function() _clock;

  /// A reward reported this soon after the close still counts: some
  /// mediated networks send it just after the ad closes.
  static const Duration _lateReward = Duration(milliseconds: 500);

  final ValueNotifier<bool> _ready = ValueNotifier(false);
  bool _initialized = false;
  bool _disposed = false;
  bool _suspended = false;
  bool _loading = false;
  RewardedAdHandle? _rewarded;
  DateTime? _loadedAt;
  int _attempt = 0;
  Timer? _retry;
  Timer? _expiry;

  /// Completes when the load in flight settles: true once loaded.
  Completer<bool>? _settled;

  @override
  ValueListenable<bool> get rewardedReady => _ready;
  @override
  bool get supported => true;

  @override
  Future<void> init() async {
    if (_initialized) return;
    try {
      await _sdk.start();
      _initialized = true;
      _load();
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'ads init');
    }
  }

  /// Starts loading one ad, unless the SDK has not started (it never does
  /// before consent), ads are suspended, one is already loading or one is
  /// loaded. A pending retry is brought forward.
  void _load() {
    if (!_initialized || _disposed || _suspended || _loading || _rewarded != null) return;
    _retry?.cancel();
    _retry = null;
    _loading = true;
    try {
      _sdk.load(onLoaded: _onLoaded, onFailed: _onLoadFailed);
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'rewarded load');
      _onLoadFailed('$e');
    }
  }

  void _onLoaded(RewardedAdHandle ad) {
    if (_disposed || !_loading) {
      ad.dispose();
      return;
    }
    _loading = false;
    _rewarded = ad;
    _loadedAt = _clock();
    _attempt = 0;
    _expiry?.cancel();
    _expiry = Timer(AdConfig.rewardedMaxAge, () {
      _discard();
      _load();
    });
    _ready.value = true;
    _settle(loaded: true);
  }

  void _onLoadFailed(String error) {
    if (_disposed || !_loading) return;
    _loading = false;
    _ready.value = false;
    final delay = AdRetry.delay(_attempt++);
    crash.log('rewarded load failed, retry in ${delay.inSeconds} s: $error');
    _retry = Timer(delay, _load);
    _settle(loaded: false);
  }

  void _settle({required bool loaded}) {
    final s = _settled;
    _settled = null;
    s?.complete(loaded);
  }

  bool get _stale {
    final at = _loadedAt;
    return at != null && !_clock().isBefore(at.add(AdConfig.rewardedMaxAge));
  }

  /// Drops the loaded ad unshown.
  void _discard() {
    final ad = _rewarded;
    _rewarded = null;
    _loadedAt = null;
    _expiry?.cancel();
    _ready.value = false;
    ad?.dispose();
  }

  @override
  void suspend() {
    if (_suspended) return;
    _suspended = true;
    _retry?.cancel();
    _retry = null;
    _attempt = 0;
    // A load in flight is dropped when it answers ([_onLoaded]).
    _loading = false;
    _discard();
    _settle(loaded: false);
  }

  @override
  void resume() {
    if (!_suspended) return;
    _suspended = false;
    _load();
  }

  @override
  Future<RewardOutcome> showRewarded(
    RewardPlacement placement, {
    Duration wait = AdConfig.rewardedWait,
    bool Function()? stillWanted,
  }) async {
    if (!_initialized || _disposed || _suspended) return RewardOutcome.unavailable;
    if (_stale) _discard();
    if (_rewarded == null) {
      // Listen before the load starts, in case it settles at once. A failed
      // load ends the wait early: the next retry is at least 15 s away.
      final loaded = (_settled ??= Completer<bool>()).future.timeout(wait, onTimeout: () => false);
      _load();
      if (!await loaded) return RewardOutcome.unavailable;
    }
    final ad = _rewarded;
    // The player left while it loaded: keep the ad for their next tap.
    if (ad == null || _disposed || _suspended || !(stillWanted?.call() ?? true)) return RewardOutcome.unavailable;
    _rewarded = null;
    _loadedAt = null;
    _expiry?.cancel();
    _ready.value = false; // in use: the next one loads once it closes
    final outcome = await _present(ad);
    _load();
    return outcome;
  }

  /// Opens [ad]; completes once it has closed or failed to open.
  Future<RewardOutcome> _present(RewardedAdHandle ad) {
    final done = Completer<RewardOutcome>();
    var earned = false;
    Timer? grace;
    void finish(RewardOutcome outcome) {
      if (done.isCompleted) return;
      grace?.cancel();
      ad.dispose(); // only now: a disposed ad no longer reports its reward
      done.complete(outcome);
    }

    try {
      ad.show(
        onReward: () {
          earned = true;
          if (grace != null) finish(RewardOutcome.rewarded);
        },
        onDismissed: () {
          if (earned) {
            finish(RewardOutcome.rewarded);
          } else {
            grace ??= Timer(_lateReward, () => finish(RewardOutcome.closedEarly));
          }
        },
        onFailed: () {
          crash.log('rewarded ad failed to open');
          finish(RewardOutcome.unavailable);
        },
      );
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'rewarded show');
      finish(RewardOutcome.unavailable);
    }
    return done.future;
  }

  /// Cancels the timers and drops the loaded ad. The app keeps one service
  /// for its whole life; tests dispose theirs.
  @visibleForTesting
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _expiry?.cancel();
    _rewarded?.dispose();
    _rewarded = null;
    _settle(loaded: false);
  }
}

class _GoogleRewardedSdk implements RewardedSdk {
  const _GoogleRewardedSdk();

  String get _unitId => Platform.isIOS ? AdConfig.iosRewarded : AdConfig.androidRewarded;

  @override
  Future<void> start() async {
    // Before the SDK starts, so no request ever asks for more than the 4+
    // rating allows (Apple 2.5.18).
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: AdConfig.maxAdContentRating),
    );
    await MobileAds.instance.initialize();
  }

  @override
  void load({required void Function(RewardedAdHandle ad) onLoaded, required void Function(String error) onFailed}) {
    unawaited(
      RewardedAd.load(
        adUnitId: _unitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) => onLoaded(_GoogleRewardedAd(ad)),
          onAdFailedToLoad: (e) => onFailed('${e.code} ${e.message}'),
        ),
      ).catchError((Object e) => onFailed('$e')),
    );
  }
}

class _GoogleRewardedAd implements RewardedAdHandle {
  _GoogleRewardedAd(this._ad);
  final RewardedAd _ad;

  @override
  void show({required VoidCallback onReward, required VoidCallback onDismissed, required VoidCallback onFailed}) {
    _ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) => onDismissed(),
      onAdFailedToShowFullScreenContent: (_, _) => onFailed(),
    );
    unawaited(_ad.show(onUserEarnedReward: (_, _) => onReward()).catchError((Object _) => onFailed()));
  }

  @override
  void dispose() => unawaited(_ad.dispose());
}
