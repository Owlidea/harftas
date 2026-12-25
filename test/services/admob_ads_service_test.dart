// The AdMob service keeps one rewarded ad ready without ever showing one on
// its own (karar 34): nothing loads before consent; a failed load is retried
// on a schedule, so an ad is back about a minute after the network returns;
// a tap waits a few seconds for an ad still loading; an ad that loads after
// the player left is kept, not shown; only an earned reward counts; and the
// SDK is capped at G-rated ads before it starts (4+ rating, Apple 2.5.18).
//
// The SDK is scripted (RewardedSdk); widget tests give fake time, so the
// 15 s / 60 s / 5 min / 50 min timers run instantly.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' show MaxAdContentRating;
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/services/ads_service.dart';
import 'package:harfblok/services/crash_reporter.dart';

const _p = RewardPlacement.continueGame;

class _Log implements CrashReporter {
  final List<String> lines = [];
  @override
  void log(String message) => lines.add(message);
  @override
  void record(Object error, StackTrace? stack, {String? reason, bool fatal = false}) => lines.add('$reason: $error');
}

class _Ad implements RewardedAdHandle {
  int shows = 0;
  bool disposed = false;
  late VoidCallback reward, dismiss, failToOpen;

  @override
  void show({required VoidCallback onReward, required VoidCallback onDismissed, required VoidCallback onFailed}) {
    shows++;
    reward = onReward;
    dismiss = onDismissed;
    failToOpen = onFailed;
  }

  @override
  void dispose() => disposed = true;
}

class _Sdk implements RewardedSdk {
  int starts = 0;
  int loads = 0;
  final List<({void Function(RewardedAdHandle) loaded, void Function(String) failed})> _pending = [];

  @override
  Future<void> start() async => starts++;

  @override
  void load({required void Function(RewardedAdHandle ad) onLoaded, required void Function(String error) onFailed}) {
    loads++;
    _pending.add((loaded: onLoaded, failed: onFailed));
  }

  bool get loading => _pending.isNotEmpty;

  /// Answers the load in flight with an ad.
  _Ad fill() {
    final ad = _Ad();
    _pending.removeAt(0).loaded(ad);
    return ad;
  }

  /// Answers the load in flight with an error (offline, no fill).
  void fail() => _pending.removeAt(0).failed('3 no fill');
}

void main() {
  late _Sdk sdk;
  late _Log log;
  late AdMobAdsService ads;
  var now = DateTime.utc(2026, 12, 24, 9);

  void setUpService() {
    sdk = _Sdk();
    log = _Log();
    now = DateTime.utc(2026, 12, 24, 9);
    ads = AdMobAdsService(crash: log, sdk: sdk, clock: () => now);
    addTearDown(ads.dispose);
  }

  /// Taps the reward; [got] holds the outcome once there is one.
  RewardOutcome? got;
  void tap({bool Function()? stillWanted}) {
    got = null;
    unawaited(ads.showRewarded(_p, stillWanted: stillWanted).then((o) => got = o));
  }

  testWidgets('nothing is requested before consent; init starts the SDK once and loads one ad', (tester) async {
    setUpService();
    expect(await ads.showRewarded(_p), RewardOutcome.unavailable);
    expect(sdk.starts, 0);
    expect(sdk.loads, 0);
    expect(ads.rewardedReady.value, isFalse);

    await ads.init();
    expect(sdk.starts, 1);
    expect(sdk.loads, 1);
    expect(ads.rewardedReady.value, isFalse, reason: 'still loading');
    sdk.fill();
    expect(ads.rewardedReady.value, isTrue);

    await ads.init();
    expect(sdk.starts, 1, reason: 'a second init does nothing');
    expect(sdk.loads, 1, reason: 'one loaded ad is enough');
  });

  testWidgets('a failed load retries after 15 s, then 60 s, with no tap, until an ad is ready', (tester) async {
    setUpService();
    await ads.init();
    sdk.fail();
    expect(ads.rewardedReady.value, isFalse);
    expect(log.lines.single, contains('retry in 15 s'));

    await tester.pump(const Duration(seconds: 14));
    expect(sdk.loads, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(sdk.loads, 2, reason: 'retried after 15 s');
    sdk.fail();

    await tester.pump(const Duration(seconds: 59));
    expect(sdk.loads, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(sdk.loads, 3, reason: 'then after 60 s: back online within about a minute');
    sdk.fail();

    await tester.pump(const Duration(minutes: 5));
    expect(sdk.loads, 4, reason: 'then every 5 min');
    final ad = sdk.fill();
    expect(ads.rewardedReady.value, isTrue);

    // A success starts the schedule over.
    tap();
    await tester.pump();
    ad.reward();
    ad.dismiss();
    await tester.pump();
    expect(got, RewardOutcome.rewarded);
    expect(sdk.loads, 5);
    sdk.fail();
    expect(log.lines.last, contains('retry in 15 s'));
  });

  testWidgets('a tap with no ad loads one at once and opens it when it arrives within the wait', (tester) async {
    setUpService();
    await ads.init();
    sdk.fail(); // the next retry is 15 s away
    tap();
    expect(sdk.loads, 2, reason: 'the tap does not wait for the retry');
    await tester.pump(const Duration(seconds: 2));
    expect(got, isNull);
    final ad = sdk.fill();
    await tester.pump();
    expect(ad.shows, 1);
    expect(ads.rewardedReady.value, isFalse, reason: 'in use');

    ad.reward();
    ad.dismiss();
    await tester.pump();
    expect(got, RewardOutcome.rewarded);
    expect(ad.disposed, isTrue);
    expect(sdk.loads, 3, reason: 'the next ad loads as soon as this one closes');
    await tester.pump(const Duration(seconds: 15));
    expect(sdk.loads, 3, reason: 'the old retry was cancelled');
  });

  testWidgets('a tap waits at most 4 s; a failed load ends the wait at once', (tester) async {
    setUpService();
    await ads.init(); // a load in flight that never answers
    tap();
    await tester.pump(const Duration(milliseconds: 3900));
    expect(got, isNull);
    await tester.pump(const Duration(milliseconds: 100));
    expect(got, RewardOutcome.unavailable);
    expect(sdk.loads, 1, reason: 'the tap joined the load in flight');

    tap();
    await tester.pump(const Duration(milliseconds: 300));
    sdk.fail(); // airplane mode: the load fails fast
    await tester.pump();
    expect(got, RewardOutcome.unavailable, reason: 'no need to sit out the 4 s');
    await tester.pump(const Duration(seconds: 15)); // the retry
    expect(sdk.loading, isTrue);
    sdk.fill();
    expect(ads.rewardedReady.value, isTrue);
  });

  testWidgets('only an earned reward counts: closed early, reward right after the close, failed to open', (
    tester,
  ) async {
    setUpService();
    await ads.init();

    var ad = sdk.fill();
    tap();
    await tester.pump();
    ad.dismiss();
    await tester.pump(const Duration(milliseconds: 100));
    expect(got, isNull, reason: 'a reward may still arrive just after the close');
    await tester.pump(const Duration(milliseconds: 500));
    expect(got, RewardOutcome.closedEarly);
    expect(ad.disposed, isTrue);

    ad = sdk.fill();
    tap();
    await tester.pump();
    ad.dismiss();
    await tester.pump(const Duration(milliseconds: 100));
    ad.reward(); // some mediated networks report it after the close
    await tester.pump();
    expect(got, RewardOutcome.rewarded);

    ad = sdk.fill();
    tap();
    await tester.pump();
    ad.failToOpen();
    await tester.pump();
    expect(got, RewardOutcome.unavailable);
    expect(ad.disposed, isTrue);
    expect(sdk.loads, 4, reason: 'a fresh ad after every attempt');
  });

  testWidgets('an ad that loads after the player left is kept for their next tap', (tester) async {
    setUpService();
    await ads.init();
    var here = true;
    tap(stillWanted: () => here);
    await tester.pump(const Duration(seconds: 1));
    here = false; // closed the sheet, left the screen, started a game
    final ad = sdk.fill();
    await tester.pump();
    expect(got, RewardOutcome.unavailable);
    expect(ad.shows, 0, reason: 'never opens over another screen');
    expect(ad.disposed, isFalse);
    expect(ads.rewardedReady.value, isTrue);

    tap();
    await tester.pump();
    expect(ad.shows, 1, reason: 'the next tap opens it at once');
    ad.reward();
    ad.dismiss();
    await tester.pump();
    expect(got, RewardOutcome.rewarded);
    expect(sdk.loads, 2);
  });

  testWidgets('an ad older than 50 min is replaced, on a timer and before it opens', (tester) async {
    setUpService();
    await ads.init();
    final first = sdk.fill();
    await tester.pump(const Duration(minutes: 50));
    expect(first.disposed, isTrue, reason: 'AdMob ads expire after an hour');
    expect(ads.rewardedReady.value, isFalse);
    expect(sdk.loads, 2);

    final second = sdk.fill();
    now = now.add(const Duration(minutes: 55)); // e.g. the app slept: its timer has not run yet
    tap();
    await tester.pump();
    expect(second.disposed, isTrue);
    expect(second.shows, 0);
    expect(sdk.loads, 3);
    final fresh = sdk.fill();
    await tester.pump();
    expect(fresh.shows, 1);
    fresh.reward();
    fresh.dismiss();
    await tester.pump();
    expect(got, RewardOutcome.rewarded);
  });

  testWidgets('suspended (Premium): the ad kept ready is dropped, nothing loads or retries; resumed, it loads again', (
    tester,
  ) async {
    setUpService();
    await ads.init();
    final kept = sdk.fill();
    expect(ads.rewardedReady.value, isTrue);

    ads.suspend();
    expect(kept.disposed, isTrue, reason: 'the ad kept ready is dropped');
    expect(ads.rewardedReady.value, isFalse);
    expect(await ads.showRewarded(_p), RewardOutcome.unavailable);
    expect(sdk.loads, 1, reason: 'a tap loads nothing');
    await tester.pump(AdConfig.rewardedMaxAge * 2);
    expect(sdk.loads, 1, reason: 'no refresh either');

    ads.resume();
    expect(sdk.loads, 2);
    final next = sdk.fill();
    tap();
    await tester.pump();
    expect(next.shows, 1);
  });

  testWidgets('suspended with a load failed or in flight: the retry is cancelled, a late answer is dropped', (
    tester,
  ) async {
    setUpService();
    await ads.init();
    sdk.fail();
    expect(log.lines.single, contains('retry in 15 s'));
    ads.suspend();
    await tester.pump(const Duration(minutes: 10));
    expect(sdk.loads, 1, reason: 'the retry is cancelled');

    ads.resume();
    expect(sdk.loads, 2, reason: 'loads at once, from the first delay again');
    ads.suspend(); // Premium again, with this load in flight
    final late = sdk.fill();
    expect(late.disposed, isTrue);
    expect(ads.rewardedReady.value, isFalse);
    await tester.pump(const Duration(minutes: 10));
    expect(sdk.loads, 2);
  });

  testWidgets('suspended before the SDK starts: it starts, and loads only once resumed', (tester) async {
    setUpService();
    ads.suspend();
    await ads.init();
    expect((sdk.starts, sdk.loads), (1, 0));
    ads.resume();
    expect(sdk.loads, 1);
  });

  test('the real SDK is capped at G-rated ads before it starts, then loads', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = 'plugins.flutter.io/google_mobile_ads';
    const codec = StandardMessageCodec();
    final calls = <String>[];
    Object? rating;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler(channel, (message) async {
      final call = ReadBuffer(message!);
      final method = codec.readValue(call)! as String;
      calls.add(method);
      if (method == 'MobileAds#updateRequestConfiguration') {
        rating = (codec.readValue(call)! as Map)['maxAdContentRating'];
      }
      final reply = WriteBuffer()..putUint8(0); // success
      if (method == 'MobileAds#initialize') {
        // InitializationStatus({}) in the plugin's codec: its type, an empty map.
        reply
          ..putUint8(137)
          ..putUint8(13)
          ..putUint8(0);
      } else {
        reply.putUint8(0); // null
      }
      return reply.done();
    });
    addTearDown(() => messenger.setMockMessageHandler(channel, null));
    final crash = _Log();
    final real = AdMobAdsService(crash: crash);
    addTearDown(real.dispose);

    await real.init();
    expect(crash.lines, isEmpty);
    expect(
      calls.where((m) => m != '_init'), // the plugin's own handshake
      ['MobileAds#updateRequestConfiguration', 'MobileAds#initialize', 'loadRewardedAd'],
    );
    expect(rating, MaxAdContentRating.g);
  });
}
