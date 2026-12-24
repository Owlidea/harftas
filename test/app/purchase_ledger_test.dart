// A paid pack is never lost and never granted twice (karar 35). Packs are
// granted from the store's purchase history, never by the purchase itself:
// every purchase it lists since the ledger began (this install's first
// launch of 1.2) is owed once, however often it is listed (by the purchase,
// the store's listener, the next launch). So a payment approved later or a
// purchase the app was closed during arrives by itself, and Home says so
// once; history from before 1.2 or before a reinstall is never granted; and
// a pack the history does not list is granted anyway, once.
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

/// What the crash reporter was told.
class _Log implements CrashReporter {
  final lines = <String>[];
  @override
  void log(String message) => lines.add(message);
  @override
  void record(Object error, StackTrace? stack, {String? reason, bool fatal = false}) => lines.add('$reason: $error');
}

/// A store holding a profile as 1.1 saved it: power-ups, no pack ledger.
Future<JsonStore> _storeFrom11({required int powerups}) async {
  final store = _store(MemoryBackend());
  final json = PlayerProfile(powerups: _each(powerups)).toJson()
    ..remove('packSince')
    ..remove('packsGranted');
  await store.write('profile', json);
  return store;
}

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

/// RevenueCat's customer info listing [packs] as (store product id, date).
Map<String, Object?> _rcInfo(List<(String, String)> packs) => {
  'entitlements': {'all': <String, Object?>{}, 'active': <String, Object?>{}, 'verification': 'NOT_REQUESTED'},
  'allPurchaseDates': <String, Object?>{},
  'activeSubscriptions': <Object?>[],
  'allPurchasedProductIdentifiers': <Object?>[],
  'nonSubscriptionTransactions': [
    for (final (i, (id, date)) in packs.indexed)
      {'transactionIdentifier': 'history-$i', 'productIdentifier': id, 'purchaseDate': date},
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
    test('purchases from before it began are never granted: the first launch of 1.2, a reinstall', () async {
      // 1.1 granted these at purchase; the last one 11 minutes before the
      // update.
      final old = [
        PackRecord(_small, DateTime.utc(2026, 10, 2, 18)),
        PackRecord(_large, _now.subtract(const Duration(minutes: 11))),
      ];
      final analytics = MemoryAnalytics();
      final updated = await buildTestApp(
        store: await _storeFrom11(powerups: 5),
        analytics: analytics,
        purchases: FakePurchaseService(history: old, clock: () => _now),
        clock: () => _now,
      );
      expect(updated.profile.powerups, _each(5));
      expect(updated.profile.packLedgerSince, _now, reason: 'begins with this launch');
      expect(updated.profile.packsGranted, isEmpty);
      expect(updated.recoveredPacks, 0);
      expect(_logged(analytics, AnalyticsEvent.packRecovered), isEmpty);
      updated.dispose();

      // A new install over the same account: what it bought before stays
      // with the old install.
      final reinstalled = await buildTestApp(
        purchases: FakePurchaseService(history: old, clock: () => _now),
        clock: () => _now,
      );
      expect(reinstalled.profile.powerups, PlayerProfile().powerups);
      expect(reinstalled.profile.packsGranted, isEmpty);
      expect(reinstalled.recoveredPacks, 0);
      reinstalled.dispose();
    });

    test('it begins once and keeps that start; a purchase up to 10 minutes before it counts', () async {
      final backend = MemoryBackend();
      final first = await buildTestApp(store: _store(backend), clock: () => _now);
      final start = Map.of(first.profile.powerups);
      first.dispose();
      final saved = jsonDecode(backend.data['profile']!) as Map<String, dynamic>;
      expect(saved['packSince'], '2026-12-24T09:00:00.000Z', reason: 'saved as the app starts, in UTC');

      final later = _now.add(const Duration(days: 3));
      final m = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(
          history: [
            PackRecord(_large, _now.subtract(const Duration(minutes: 11))),
            // The device's clock ran ahead of the store's.
            PackRecord(_small, _now.subtract(const Duration(minutes: 9))),
          ],
          clock: () => later,
        ),
        clock: () => later,
      );
      expect(m.profile.packLedgerSince, _now, reason: 'not moved to this launch');
      expect(m.profile.packsGranted, {_small: 1});
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      m.dispose();
    });

    test('a pack bought here is granted once: by its purchase, not by the listener or the next launch', () async {
      final backend = MemoryBackend();
      final analytics = MemoryAnalytics();
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await buildTestApp(
        store: _store(backend),
        analytics: analytics,
        purchases: purchases,
        clock: () => _now,
      );
      final start = Map.of(m.profile.powerups);

      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount), reason: 'in when the purchase ends');
      expect(m.profile.packsGranted, {_small: 1});
      expect(m.recoveredPacks, 0, reason: 'the purchase says so itself');
      expect(m.purchasing, isNull);

      // The store's listener reports the same purchase again.
      purchases.emitHistory();
      await pumpEventQueue();
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(purchases.refreshCalls, 0, reason: 'listed at once: nothing asked again');
      expect(_logged(analytics, AnalyticsEvent.packRecovered), isEmpty);
      expect(_logged(analytics, AnalyticsEvent.packHistoryMissing), isEmpty);
      expect(_logged(analytics, AnalyticsEvent.purchase), [
        {'product': _small, 'entry': 'store', 'outcome': 'purchased'},
      ]);
      await pumpEventQueue();
      m.dispose();

      // The next launch's store lists it once more.
      final next = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: purchases.history, clock: () => _now),
        clock: () => _now,
      );
      expect(_added(next, start), _each(AppInfo.powerupsSmallAmount));
      expect(next.profile.packsGranted, {_small: 1});
      expect(next.recoveredPacks, 0);
      next.dispose();
    });

    test('the same history again grants nothing; each pack is counted on its own', () async {
      final analytics = MemoryAnalytics();
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await buildTestApp(analytics: analytics, purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      final history = [
        PackRecord(_small, _now),
        PackRecord(_large, _now.add(const Duration(minutes: 1))),
        PackRecord(_small, _now.add(const Duration(minutes: 2))),
      ];
      const each = 2 * AppInfo.powerupsSmallAmount + AppInfo.powerupsLargeAmount;

      purchases.emitHistory(history);
      await pumpEventQueue();
      expect(_added(m, start), _each(each));
      expect(m.profile.packsGranted, {_small: 2, _large: 1});
      expect(m.recoveredPacks, 3, reason: 'none of them was being bought');
      expect(_logged(analytics, AnalyticsEvent.packRecovered), [
        {'product': _small, 'count': 2},
        {'product': _large, 'count': 1},
      ]);

      purchases
        ..emitHistory()
        ..emitHistory(List.of(history));
      await pumpEventQueue();
      expect(_added(m, start), _each(each));
      expect(m.profile.packsGranted, {_small: 2, _large: 1});
      expect(m.takeRecoveredPacks(), 3);
      expect(m.recoveredPacks, 0, reason: 'said once');
      expect(_logged(analytics, AnalyticsEvent.packRecovered), hasLength(2));
      m.dispose();
    });

    test('a payment approved later arrives once, in the classic game being played', () async {
      final analytics = MemoryAnalytics();
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.pending;
      final m = await buildTestApp(analytics: analytics, purchases: purchases, clock: () => _now);
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.pending);
      expect(m.profile.packsGranted, isEmpty, reason: 'nothing until it is approved');

      final c = GameController(app: m, state: m.newClassicGame());
      addTearDown(c.dispose);
      final inGame = Map.of(c.state.powerups);
      purchases.deliverLater(_small);
      await pumpEventQueue();
      for (final t in PowerupType.values) {
        expect(c.state.powerup(t), inGame[t]! + AppInfo.powerupsSmallAmount, reason: 'in the game now: ${t.name}');
      }
      expect(m.recoveredPacks, 1);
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
      expect(m.profile.packsGranted, {_small: 1});
      m.dispose();
    });

    test('approved while the app was closed, or bought as it closed: in at the next launch, once', () async {
      final backend = MemoryBackend();
      final purchases = FakePurchaseService(clock: () => _now)..nextOutcome = PurchaseOutcome.pending;
      final m = await buildTestApp(store: _store(backend), purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      expect(await m.buy(_large, entry: 'store'), PurchaseOutcome.pending);
      m.dispose();

      final later = _now.add(const Duration(hours: 2));
      final history = [PackRecord(_large, _now.add(const Duration(minutes: 5)))];
      Future<AppModel> launch() => buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: history, clock: () => later),
        clock: () => later,
      );
      final next = await launch();
      expect(_added(next, start), _each(AppInfo.powerupsLargeAmount));
      expect(next.recoveredPacks, 1, reason: 'Home says so');
      await pumpEventQueue();
      next.dispose();

      final third = await launch();
      expect(_added(third, start), _each(AppInfo.powerupsLargeAmount));
      expect(third.recoveredPacks, 0);
      third.dispose();
    });

    test('a shorter history takes nothing back, and a pack bought after it is still granted at once', () async {
      final analytics = MemoryAnalytics();
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await buildTestApp(analytics: analytics, purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
      expect(_added(m, start), _each(2 * AppInfo.powerupsSmallAmount));

      // One is refunded; the store no longer lists it.
      purchases.emitHistory([purchases.history.first]);
      await pumpEventQueue();
      expect(_added(m, start), _each(2 * AppInfo.powerupsSmallAmount), reason: 'nothing taken back');
      expect(m.profile.packsGranted, {_small: 2}, reason: 'never lowered');

      // Bought again: listed (two now), though the ledger had granted two.
      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
      expect(_added(m, start), _each(3 * AppInfo.powerupsSmallAmount));
      expect(m.profile.packsGranted, {_small: 3});
      expect(purchases.refreshCalls, 0, reason: 'not waited for');
      expect(_logged(analytics, AnalyticsEvent.packHistoryMissing), isEmpty);

      purchases.emitHistory();
      await pumpEventQueue();
      expect(_added(m, start), _each(3 * AppInfo.powerupsSmallAmount));
      m.dispose();
    });

    test('the ledger survives saving: UTC start and counts; a 1.1 profile has none yet', () {
      // Through JSON text, as the profile is stored.
      PlayerProfile reloaded(Map<String, dynamic> json) =>
          PlayerProfile.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>);

      final p = PlayerProfile(packLedgerSince: DateTime.utc(2026, 12, 24, 9, 30), packsGranted: {_small: 2, _large: 1});
      final json = p.toJson();
      expect(json['packSince'], '2026-12-24T09:30:00.000Z');
      final back = reloaded(json);
      expect(back.packLedgerSince, DateTime.utc(2026, 12, 24, 9, 30));
      expect(back.packLedgerSince!.isUtc, isTrue);
      expect(back.packsGranted, {_small: 2, _large: 1});

      final local = DateTime(2026, 12, 24, 12, 30);
      final fromLocal = reloaded(PlayerProfile(packLedgerSince: local).toJson());
      expect(fromLocal.packLedgerSince, local.toUtc(), reason: 'a local time is saved as the same instant');
      expect(fromLocal.packLedgerSince!.isUtc, isTrue);

      final old = reloaded(
        PlayerProfile().toJson()
          ..remove('packSince')
          ..remove('packsGranted'),
      );
      expect(old.packLedgerSince, isNull);
      expect(old.packsGranted, isEmpty);
    });
  });

  group('a pack the history is slow to list', () {
    test('listed within the wait: in then, nothing asked again', () async {
      final purchases = FakePurchaseService(clock: () => _now)..listPurchases = false;
      final m = await buildTestApp(purchases: purchases, clock: () => _now);
      final start = Map.of(m.profile.powerups);
      final bought = m.buy(_small, entry: 'store');
      await pumpEventQueue();
      expect(m.purchasing, _small, reason: 'the purchase waits for the history');
      expect(_added(m, start), _each(0));

      purchases.deliverLater(_small); // the store lists it a moment later
      expect(await bought, PurchaseOutcome.purchased);
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(purchases.refreshCalls, 0);
      expect(m.recoveredPacks, 0, reason: 'its purchase says so');
      m.dispose();
    });

    test('listed only when asked again: the refresh brings it', () async {
      final analytics = MemoryAnalytics();
      final purchases = FakePurchaseService(clock: () => _now)..listPurchases = false;
      purchases.onRefresh = () => purchases.history.add(PackRecord(_small, _now));
      final m = await buildTestApp(analytics: analytics, purchases: purchases, clock: () => _now);
      m.packHistoryWait = const Duration(milliseconds: 20);
      final start = Map.of(m.profile.powerups);

      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
      expect(purchases.refreshCalls, 1);
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(m.profile.packsGranted, {_small: 1});
      expect(m.recoveredPacks, 0);
      expect(_logged(analytics, AnalyticsEvent.packHistoryMissing), isEmpty);
      m.dispose();
    });

    test('never listed: granted once anyway and logged; not again when the history catches up', () async {
      final backend = MemoryBackend();
      final analytics = MemoryAnalytics();
      final crash = _Log();
      final purchases = FakePurchaseService(clock: () => _now)..listPurchases = false;
      final m = await buildTestApp(
        store: _store(backend),
        analytics: analytics,
        crash: crash,
        purchases: purchases,
        clock: () => _now,
      );
      m.packHistoryWait = const Duration(milliseconds: 20);
      final start = Map.of(m.profile.powerups);

      expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
      expect(purchases.refreshCalls, 1, reason: 'asked once more, no more');
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(m.profile.packsGranted, {_small: 1}, reason: 'counted, as if listed');
      expect(m.recoveredPacks, 0);
      expect(_logged(analytics, AnalyticsEvent.packHistoryMissing), [
        {'product': _small},
      ]);
      expect(crash.lines, contains('pack history missing: $_small'));

      // The history catches up.
      purchases.deliverLater(_small);
      await pumpEventQueue();
      expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
      expect(m.recoveredPacks, 0);
      await pumpEventQueue();
      m.dispose();

      final next = await buildTestApp(
        store: _store(backend),
        purchases: FakePurchaseService(history: purchases.history, clock: () => _now),
        clock: () => _now,
      );
      expect(_added(next, start), _each(AppInfo.powerupsSmallAmount));
      expect(next.recoveredPacks, 0);
      next.dispose();
    });
  });

  test('over RevenueCat: the purchase, its listener and the next launch grant the pack once', () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var info = _rcInfo([('harftas.$_small', '2026-11-30T20:00:00Z')]); // bought on 1.1
    messenger.setMockMethodCallHandler(_rcChannel, (call) async {
      switch (call.method) {
        case 'getCustomerInfo':
          return info;
        case 'getOfferings':
          return _rcOfferings();
        case 'purchasePackage':
          const bought = ('harftas.$_small', '2026-12-24T09:01:00Z');
          info = _rcInfo([('harftas.$_small', '2026-11-30T20:00:00Z'), bought]);
          return {
            'customerInfo': info,
            'transaction': {
              'transactionIdentifier': 'bought',
              'productIdentifier': bought.$1,
              'purchaseDate': bought.$2,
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
    expect(m.profile.packsGranted, isEmpty, reason: 'the 1.1 purchase is not granted again');

    expect(await m.buy(_small, entry: 'store'), PurchaseOutcome.purchased);
    expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));

    // RevenueCat's listener sends the same customer info.
    await messenger.handlePlatformMessage(
      _rcChannel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall('Purchases-CustomerInfoUpdated', info)),
      (_) {},
    );
    await pumpEventQueue();
    expect(_added(m, start), _each(AppInfo.powerupsSmallAmount));
    expect(m.profile.packsGranted, {_small: 1});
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
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await home(tester, purchases);
      final start = Map.of(m.profile.powerups);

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
      final purchases = FakePurchaseService(clock: () => _now);
      final m = await home(tester, purchases);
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
