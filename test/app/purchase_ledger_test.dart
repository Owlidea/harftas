// A paid pack is never lost and never granted twice, and an install grants
// only the packs it set out to buy (karar 35). Before the store's sheet
// opens, the purchase is saved as an open attempt. A purchase that ends here
// is granted at once and closes it; a cancel closes it with nothing; a
// pending, failed or interrupted one stays open, and the store's history
// grants it once it lists the purchase (one purchase per attempt), at this
// launch or the next; Home says so once. Every purchase in the history is
// dealt with once, by its transaction id: purchases with no attempt waiting
// (1.1's, another device's, a restored account's) are only marked as seen,
// and a refund that shortens the history owes nothing. No date is compared
// with the device's clock.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/app/app.dart';
import 'package:harfblok/app/app_model.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/config/asset_paths.dart';
import 'package:harfblok/core/core.dart';
import 'package:harfblok/data/storage/json_store.dart';
import 'package:harfblok/data/storage/storage_backend.dart';
import 'package:harfblok/l10n/app_localizations.dart';
import 'package:harfblok/progress/profile.dart';
import 'package:harfblok/services/analytics.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:harfblok/ui/components/app_icon.dart';
import 'package:harfblok/ui/components/sprite_anim.dart';
import 'package:harfblok/ui/game/board_view.dart';
import 'package:harfblok/ui/game/game_controller.dart';
import 'package:harfblok/ui/screens/game_screen.dart';
import 'package:harfblok/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_rig.dart';

final _now = DateTime.utc(2026, 12, 24, 9);
const _small = AppInfo.productPowerupsSmall;
const _large = AppInfo.productPowerupsLarge;
const _tr = Locale('tr');
final _l = lookupL10n(_tr);

JsonStore _store(MemoryBackend backend) => JsonStore(backend, crash: const ConsoleCrashReporter());

/// [n] of each power-up.
Map<PowerupType, int> _each(int n) => {for (final t in PowerupType.values) t: n};

/// What [m]'s profile holds of each power-up beyond [start].
Map<PowerupType, int> _added(AppModel m, Map<PowerupType, int> start) => {
  for (final t in PowerupType.values) t: (m.profile.powerups[t] ?? 0) - start[t]!,
};

/// The parameters of each [event] logged, in order.
List<Map<String, Object?>> _logged(MemoryAnalytics a, String event) => [
  for (final (name, params) in a.events)
    if (name == event) params,
];

/// A purchase of [productId] the store lists (bought elsewhere, or long ago).
PackRecord _record(String id, String productId) => PackRecord(productId, transactionId: id, purchasedAt: _now);

/// A store holding a profile as 1.1 saved it: power-ups, no pack ledger.
Future<JsonStore> _storeFrom11(MemoryBackend backend, {required int powerups}) async {
  final store = _store(backend);
  final json = PlayerProfile(powerups: _each(powerups)).toJson()
    ..remove('packAttempts')
    ..remove('packsSeen');
  await store.write('profile', json);
  return store;
}

/// The profile [backend] holds, as saved.
Map<String, dynamic> _savedProfile(MemoryBackend backend) =>
    jsonDecode(backend.data['profile']!) as Map<String, dynamic>;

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

// ------------------------------------------------- RevenueCat, scripted

const _rcChannel = MethodChannel('purchases_flutter');

/// RevenueCat's customer info listing [packs] as (RevenueCat's id, store
/// product id, date).
Map<String, Object?> _rcInfo(List<(String, String, String)> packs) => {
  'entitlements': {'all': <String, Object?>{}, 'active': <String, Object?>{}, 'verification': 'NOT_REQUESTED'},
  'allPurchaseDates': <String, Object?>{},
  'activeSubscriptions': <Object?>[],
  'allPurchasedProductIdentifiers': <Object?>[],
  'nonSubscriptionTransactions': [
    for (final (id, product, date) in packs)
      {'transactionIdentifier': id, 'productIdentifier': product, 'purchaseDate': date},
  ],
  'firstSeen': '2026-12-01T10:00:00Z',
  'originalAppUserId': 'test-user',
  'allExpirationDates': <String, Object?>{},
  'requestDate': '2026-12-24T09:00:00Z',
};

Map<String, Object?> _rcOfferings() {
  Map<String, Object?> package(String id, double price, String priceString) => {
    'identifier': id,
    'packageType': 'CUSTOM',
    'product': {
      'identifier': 'harftas.$id',
      'description': '',
      'title': id,
      'price': price,
      'priceString': priceString,
      'currencyCode': 'TRY',
    },
    'presentedOfferingContext': {'offeringIdentifier': 'default'},
  };
  final offering = {
    'identifier': 'default',
    'serverDescription': 'Harf Kombo',
    'metadata': <String, Object?>{},
    'availablePackages': [
      package(AppInfo.productRemoveAds, 49.99, '₺49,99'),
      package(_small, 19.99, '₺19,99'),
      package(_large, 49.99, '₺49,99'),
    ],
  };
  return {
    'all': {'default': offering},
    'current': offering,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the ledger', () {
    for (final sameId in [true, false]) {
      test('a pack bought here is granted once, as its purchase ends: not again by the history, its listener '
          'or the next launch (${sameId ? 'the same id' : 'another id'} in the history)', () async {
        final backend = MemoryBackend();
        final analytics = MemoryAnalytics();
        final purchases = FakePurchaseService(clock: () => _now)..sameIdInReceipt = sameId;
        final m = await buildTestApp(
          store: _store(backend),
          analytics: analytics,
          purchases: purchases,
          clock: () => _now,
        );
        final start = Map.of(m.profile.powerups);

        expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
        expect(_added(m, start), _each(AppInfo.powerupsSmallAmount), reason: 'in when the purchase ends');
        expect(m.profile.packAttempts, isEmpty, reason: 'closed');
        expect(m.recoveredPacks, 0, reason: 'the purchase says so itself');
        expect(m.purchasing, isNull);

        // The store's listener reports the same purchase again.
        purchases.emitHistory();
        await pumpEventQueue();
        expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
        expect(_logged(analytics, AnalyticsEvent.packRecovered), isEmpty);
        expect(_logged(analytics, AnalyticsEvent.purchase), [
          {'product': _small, 'entry': 'store', 'outcome': 'purchased'},
        ]);
        m.dispose();

        // The next launch's store lists it once more.
        final next = await buildTestApp(
          store: _store(backend),
          purchases: FakePurchaseService(history: purchases.history, clock: () => _now),
          clock: () => _now,
        );
        expect(_added(next, start), _each(AppInfo.powerupsSmallAmount));
        expect(next.recoveredPacks, 0);
        next.dispose();
      });
    }

    test('a payment approved later (Ask to Buy) arrives once, in the classic game being played', () async {
      final backend = MemoryBackend();
      final analytics = MemoryAnalytics();
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.pending;
      final m = await buildTestApp(
        store: _store(backend),
        analytics: analytics,
        purchases: purchases,
        clock: () => _now,
      );
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.pending);
      expect(m.profile.packAttempts.single.productId, _small, reason: 'open until approved');

      final c = GameController(app: m, state: m.newClassicGame());
      addTearDown(c.dispose);
      final inGame = Map.of(c.state.powerups);
      purchases.deliverLater(_small);
      await pumpEventQueue();
      for (final t in PowerupType.values) {
        expect(c.state.powerup(t), inGame[t]! + AppInfo.powerupsSmallAmount, reason: 'in the game now: ${t.name}');
      }
      expect(m.profile.packAttempts, isEmpty);
      expect(m.recoveredPacks, 1, reason: 'Home says so');
      expect(_logged(analytics, AnalyticsEvent.packRecovered), [
        {'product': _small, 'count': 1},
      ]);

      _tapFirstFit(c);
      for (final t in PowerupType.values) {
        expect(m.profile.powerups[t], inGame[t]! + AppInfo.powerupsSmallAmount, reason: 'after a move: ${t.name}');
      }
      purchases.emitHistory();
      await pumpEventQueue();
      for (final t in PowerupType.values) {
        expect(c.state.powerup(t), inGame[t]! + AppInfo.powerupsSmallAmount, reason: 'once: ${t.name}');
      }
      await pumpEventQueue();
      m.dispose();

      final next = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: purchases.history, clock: () => _now),
        clock: () => _now,
      );
      for (final t in PowerupType.values) {
        expect(
          next.savedClassic!.powerup(t),
          inGame[t]! + AppInfo.powerupsSmallAmount,
          reason: 'next launch: ${t.name}',
        );
      }
      expect(next.recoveredPacks, 0);
      next.dispose();
    });

    test('approved while the app was closed: in at the next launch, once', () async {
      final backend = MemoryBackend();
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.pending;
      final m = await buildTestApp(store: _store(backend), purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      expect(await m.buy(_large, entry: 'store'), PurchaseOutcome.pending);
      await pumpEventQueue();
      m.dispose();

      // Approved hours later, whatever the device's clock says by then.
      final history = [_record('approved', _large)];
      Future<AppModel> launch(DateTime at) => buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: history, clock: () => at),
        clock: () => at,
      );
      final next = await launch(_now.subtract(const Duration(days: 2)));
      expect(_added(next, start), _each(AppInfo.powerupsLargeAmount));
      expect(next.recoveredPacks, 1, reason: 'Home says so');
      await pumpEventQueue();
      next.dispose();

      final third = await launch(_now.add(const Duration(hours: 3)));
      expect(_added(third, start), _each(AppInfo.powerupsLargeAmount));
      expect(third.recoveredPacks, 0);
      third.dispose();
    });

    test('closed during the purchase: saved as started before the store was asked, granted at relaunch', () async {
      final backend = MemoryBackend();
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await buildTestApp(store: _store(backend), purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      purchases.hold = Completer<void>().future; // the store never answers
      unawaited(m.buy(_small, entry: 'store'));
      await pumpEventQueue();
      expect(purchases.buyCalls, 1, reason: 'the store sheet is up');
      expect(
        [for (final a in _savedProfile(backend)['packAttempts'] as List) (a as Map)['product']],
        [_small],
        reason: 'saved before the store was asked',
      );
      m.dispose(); // the app is closed; the store charges the purchase

      final history = [_record('bought-as-it-closed', _small)];
      final next = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: history, clock: () => _now),
        clock: () => _now,
      );
      expect(_added(next, start), _each(AppInfo.powerupsSmallAmount));
      expect(next.recoveredPacks, 1);
      expect(next.profile.packAttempts, isEmpty);
      await pumpEventQueue();
      next.dispose();

      final third = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: history, clock: () => _now),
        clock: () => _now,
      );
      expect(_added(third, start), _each(AppInfo.powerupsSmallAmount));
      third.dispose();
    });

    test(
      'a refund that shortens the history takes nothing and owes nothing; a pack approved after it is granted',
      () async {
        final purchases = FakePurchaseService(clock: () => _now);
        final m = await buildTestApp(purchases: purchases, clock: () => _now);
        final start = Map.of(m.profile.powerups);
        expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
        expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
        expect(_added(m, start), _each(2 * AppInfo.powerupsSmallAmount));

        // One is refunded; the store no longer lists it.
        purchases.emitHistory([purchases.history.first]);
        await pumpEventQueue();
        expect(_added(m, start), _each(2 * AppInfo.powerupsSmallAmount), reason: 'nothing taken back');

        // Bought again, left pending, approved later: in.
        purchases.nextOutcome = PurchaseOutcome.pending;
        expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.pending);
        purchases.deliverLater(_small);
        await pumpEventQueue();
        expect(_added(m, start), _each(3 * AppInfo.powerupsSmallAmount), reason: 'no debt from the refund');

        // And one bought outright.
        purchases.nextOutcome = PurchaseOutcome.purchased;
        expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
        expect(_added(m, start), _each(4 * AppInfo.powerupsSmallAmount));
        purchases.emitHistory();
        await pumpEventQueue();
        expect(_added(m, start), _each(4 * AppInfo.powerupsSmallAmount));
        m.dispose();
      },
    );

    test(
      "another device's purchases and a restored account's are never granted here; one purchase per attempt",
      () async {
        final analytics = MemoryAnalytics();
        final purchases = FakePurchaseService(clock: () => _now);
        final m = await buildTestApp(analytics: analytics, purchases: purchases, clock: () => _now);
        final start = Map.of(m.profile.powerups);

        // Bought on the phone; the tablet's history lists them after a sync.
        purchases.emitHistory([_record('phone-1', _small), _record('phone-2', _large)]);
        await pumpEventQueue();
        expect(_added(m, start), _each(0));
        expect(m.profile.packsSeen, {'phone-1', 'phone-2'});

        // A restore (also run by buying Premium owned already) lists more.
        purchases.history.add(_record('phone-3', _small));
        expect(await m.restorePurchases(), RestoreOutcome.none);
        await pumpEventQueue();
        expect(_added(m, start), _each(0));

        // A purchase left pending here takes one purchase of its own pack, no
        // more, and none of another.
        purchases.nextOutcome = PurchaseOutcome.pending;
        expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.pending);
        purchases.emitHistory([...purchases.history, _record('phone-4', _large)]);
        await pumpEventQueue();
        expect(_added(m, start), _each(0), reason: 'a large pack is not the small one waiting');
        purchases.emitHistory([...purchases.history, _record('approved', _small), _record('phone-5', _small)]);
        await pumpEventQueue();
        expect(_added(m, start), _each(AppInfo.powerupsSmallAmount), reason: 'one purchase for one attempt');
        expect(m.profile.packAttempts, isEmpty);
        expect(m.recoveredPacks, 1);
        expect(_logged(analytics, AnalyticsEvent.packRecovered), [
          {'product': _small, 'count': 1},
        ]);
        m.dispose();
      },
    );

    test("1.1's purchases at the first launch of 1.2 are not granted again; its profile loads owing nothing", () async {
      final backend = MemoryBackend();
      final history = [_record('bought-on-1.1', _small), _record('bought-on-1.1-too', _large)];
      final analytics = MemoryAnalytics();
      final updated = await buildTestApp(
        store: await _storeFrom11(backend, powerups: 5),
        analytics: analytics,
        purchases: FakePurchaseService(history: history, clock: () => _now),
        clock: () => _now,
      );
      expect(updated.profile.powerups, _each(5));
      expect(updated.profile.packAttempts, isEmpty);
      expect(updated.profile.packsSeen, {'bought-on-1.1', 'bought-on-1.1-too'});
      expect(updated.recoveredPacks, 0);
      expect(_logged(analytics, AnalyticsEvent.packRecovered), isEmpty);
      await pumpEventQueue();
      updated.dispose();

      // A reinstall over the same account: what it bought before stays with
      // the old install.
      final reinstalled = await buildTestApp(
        purchases: FakePurchaseService(history: history, clock: () => _now),
        clock: () => _now,
      );
      expect(reinstalled.profile.powerups, PlayerProfile().powerups);
      reinstalled.dispose();
    });

    test('a second tap while a purchase runs asks the store nothing: one attempt, one pack', () async {
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await buildTestApp(purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      final gate = Completer<void>();
      purchases.hold = gate.future;
      final first = m.buy(_small, entry: 'store');
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.cancelled);
      await pumpEventQueue();
      expect(m.profile.packAttempts, hasLength(1));
      gate.complete();
      expect(await first, PurchaseOutcome.purchased);
      expect(purchases.buyCalls, 1);
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(m.profile.packAttempts, isEmpty);
      m.dispose();
    });

    test('a cancel closes the attempt; a failure keeps it a while; one 30 days old is given up', () async {
      final backend = MemoryBackend();
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.cancelled;
      final m = await buildTestApp(store: _store(backend), purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.cancelled);
      expect(m.profile.packAttempts, isEmpty);
      purchases.nextOutcome = PurchaseOutcome.failed;
      expect(await m.buy(_large, entry: 'store'), PurchaseOutcome.failed);
      expect(m.profile.packAttempts.single.productId, _large, reason: 'the store may still charge it');
      await pumpEventQueue();
      m.dispose();

      // Charged after all, and listed at a launch within 30 days.
      final soon = _now.add(const Duration(days: 29));
      final next = await buildTestApp(
        store: _store(MemoryBackend()..data.addAll(backend.data)),
        purchases: FakePurchaseService(history: [_record('late', _large)], clock: () => soon),
        clock: () => soon,
      );
      expect(_added(next, start), _each(AppInfo.powerupsLargeAmount));
      next.dispose();

      // Listed only after that: given up.
      final late = _now.add(const Duration(days: 31));
      final last = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: [_record('late', _large)], clock: () => late),
        clock: () => late,
      );
      expect(last.profile.packAttempts, isEmpty);
      expect(_added(last, start), _each(0));
      last.dispose();
    });

    for (final sameId in [true, false]) {
      test('a store slow to list a purchase: granted as it ends, not again once listed '
          '(${sameId ? 'the same id' : 'another id'})', () async {
        final purchases = FakePurchaseService(clock: () => _now)
          ..listPurchases = false
          ..sameIdInReceipt = sameId;
        final m = await buildTestApp(purchases: purchases, clock: () => _now);
        final start = Map.of(m.profile.powerups);
        expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
        expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
        purchases.listLate();
        await pumpEventQueue();
        expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
        expect(m.recoveredPacks, 0);
        m.dispose();
      });
    }

    test('the ledger survives saving; a profile from 1.1 has none', () {
      // Through JSON text, as the profile is stored.
      PlayerProfile reloaded(Map<String, dynamic> json) =>
          PlayerProfile.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>);

      final p = PlayerProfile(
        packAttempts: [PackAttempt(id: 'a1', productId: _small, startedAt: DateTime(2026, 12, 24, 12, 30))],
        packsSeen: {'tx-2', 'tx-1'},
      );
      final back = reloaded(p.toJson());
      final a = back.packAttempts.single;
      expect((a.id, a.productId, a.startedAt), ('a1', _small, DateTime(2026, 12, 24, 12, 30).toUtc()));
      expect(a.startedAt.isUtc, isTrue);
      expect(back.packsSeen, {'tx-1', 'tx-2'});

      final old = reloaded(
        PlayerProfile().toJson()
          ..remove('packAttempts')
          ..remove('packsSeen'),
      );
      expect(old.packAttempts, isEmpty);
      expect(old.packsSeen, isEmpty);
    });
  });

  test('over RevenueCat: a pack bought now is granted once; one from 1.1 never', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const old = ('rc-old', 'harftas.$_small', '2026-11-30T20:00:00Z'); // bought on 1.1
    var info = _rcInfo([old]);
    messenger.setMockMethodCallHandler(_rcChannel, (call) async {
      switch (call.method) {
        case 'getCustomerInfo':
          return info;
        case 'getOfferings':
          return _rcOfferings();
        case 'purchasePackage':
          info = _rcInfo([old, ('rc-new', 'harftas.$_small', '2026-12-24T09:01:00Z')]);
          return {
            'customerInfo': info,
            // The store's own id, which RevenueCat's history does not use.
            'transaction': {
              'transactionIdentifier': '2000000123456789',
              'productIdentifier': 'harftas.$_small',
              'purchaseDate': '2026-12-24T09:01:00Z',
            },
          };
        default:
          return null;
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_rcChannel, null));
    PurchaseService store() => RevenueCatPurchaseService(apiKey: 'test_key', crash: const ConsoleCrashReporter());

    final backend = MemoryBackend();
    final m = await buildTestApp(store: _store(backend), purchases: store(), clock: () => _now);
    final start = Map.of(m.profile.powerups);
    expect(m.profile.packsSeen, {'rc-old'}, reason: 'the 1.1 purchase is seen, not granted');

    expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
    await pumpEventQueue();
    expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
    expect(m.profile.packsSeen, containsAll(['rc-old', 'rc-new', '2000000123456789']));

    // RevenueCat's listener sends the same customer info.
    await messenger.handlePlatformMessage(
      _rcChannel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall('Purchases-CustomerInfoUpdated', info)),
      (_) {},
    );
    await pumpEventQueue();
    expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
    await pumpEventQueue();
    m.dispose();

    final next = await buildTestApp(store: _store(backend), purchases: store(), clock: () => _now);
    expect(_added(next, start), _each(AppInfo.powerupsSmallAmount));
    expect(next.recoveredPacks, 0);
    next.dispose();
  });

  group('Home says it once', () {
    setUpAll(() async {
      await loadAppFonts(); // the test font's square glyphs would overflow
      await AssetIndex.load();
      var fakeMs = 1e9;
      GameController.debugNow = () => fakeMs += 1000;
    });
    tearDownAll(() => GameController.debugNow = null);

    /// The icon of the toast saying [text] (a live region, read out as it
    /// comes), or null while none says it.
    AppIconName? toast(WidgetTester tester, String text) {
      final live = find.ancestor(
        of: find.text(text),
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true),
      );
      if (live.evaluate().isEmpty) return null;
      return tester.widget<ArtIcon>(find.descendant(of: live.first, matching: find.byType(ArtIcon))).name;
    }

    /// The history comes, Home hears of it after the next frame, and the
    /// toast is drawn in the one after.
    Future<void> arrive(WidgetTester tester) async {
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
    }

    final giftFx = find.byWidgetPredicate((w) => w is SpriteAnim && w.asset == AssetPaths.fxGiftOpen);

    Future<AppModel> home(WidgetTester tester, FakePurchaseService purchases) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final m = (await tester.runAsync(() => buildTestApp(purchases: purchases, clock: () => _now)))!;
      m.profile
        ..tutorialDone = true
        ..introSeen = true;
      await tester.pumpWidget(HarfBlokApp(model: m, locale: _tr));
      await tester.pump(const Duration(milliseconds: 1500));
      return m;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    /// Lets the toast run out (2 s, then it slides away).
    Future<void> toastGone(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 2100));
      await settle(tester);
      expect(find.text(_l.purchaseRecovered), findsNothing);
    }

    testWidgets('a payment approved later: on Home the gift box opens and it is said once', (tester) async {
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.pending;
      final m = await home(tester, purchases);
      final start = Map.of(m.profile.powerups);
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.pending);

      purchases.deliverLater(_small);
      await arrive(tester);
      expect(_l.purchaseRecovered, 'Bekleyen satın alman eklendi.');
      expect(toast(tester, _l.purchaseRecovered), AppIconName.gift);
      expect(find.text(_l.purchaseRecovered), findsOneWidget, reason: 'said once');
      expect(giftFx, findsOneWidget);
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(m.recoveredPacks, 0, reason: 'taken by Home');
      await toastGone(tester);

      // The store lists it again (its listener, a restore): nothing more.
      purchases.emitHistory();
      await arrive(tester);
      expect(find.text(_l.purchaseRecovered), findsNothing);
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(tester.takeException(), isNull);
    });

    testWidgets('approved during a game: said over it, no gift box, and on the bar at once', (tester) async {
      final semantics = tester.ensureSemantics();
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.pending;
      final m = await home(tester, purchases);
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.pending);
      tester.state<NavigatorState>(find.byType(Navigator).first).push(GameScreen.route(m.newClassicGame()));
      await settle(tester);
      final c = tester.widget<BoardView>(find.byType(BoardView)).controller;
      final hammer = c.state.powerup(PowerupType.hammer);

      purchases.deliverLater(_small);
      await arrive(tester);
      expect(toast(tester, _l.purchaseRecovered), AppIconName.gift);
      expect(giftFx, findsNothing, reason: 'nothing large moves over the board');
      expect(
        find.bySemanticsLabel(_l.a11yPowerup(_l.powerupHammer, hammer + AppInfo.powerupsSmallAmount)),
        findsOneWidget,
      );
      await toastGone(tester);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });
}
