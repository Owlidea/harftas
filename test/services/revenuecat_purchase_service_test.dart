// How a RevenueCat purchase ends, as the Shop tells the player: a purchase
// delivers (Premium only once its entitlement is active), the player's own
// cancel is cancelled, a payment waiting for approval (Ask to Buy, a slow
// card) is pending, and anything else fails without granting. Premium owned
// already (another device, a reinstall) comes back through restore. Prices
// carry the store's amount and currency so the Shop can say what one
// power-up costs. A purchased pack answers with the store's id of its
// transaction, and every customer info (at launch, a purchase's, a
// restore's, each update the store sends) passes on the whole pack history,
// each purchase with its id (karar 35). A refund takes Premium back, but
// only when the store answers so: never on an error.
//
// The plugin's method channel is scripted; no store is reached.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harfblok/config/app_info.dart';
import 'package:harfblok/services/crash_reporter.dart';
import 'package:harfblok/services/purchase_service.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;

const _channel = MethodChannel('purchases_flutter');

class _Log implements CrashReporter {
  final List<String> lines = [];
  @override
  void log(String message) => lines.add(message);
  @override
  void record(Object error, StackTrace? stack, {String? reason, bool fatal = false}) => lines.add('$reason: $error');
}

const _date = '2026-12-01T10:00:00Z';

Map<String, Object?> _entitlement({bool active = true}) => {
  'identifier': RevenueCatConfig.premiumEntitlement,
  'isActive': active,
  'willRenew': false,
  'latestPurchaseDate': _date,
  'originalPurchaseDate': _date,
  'productIdentifier': AppInfo.productRemoveAds,
  'isSandbox': true,
};

/// One non-subscription purchase as RevenueCat lists it.
Map<String, Object?> _transaction(String storeId, String date, [String id = 't']) => {
  'transactionIdentifier': id,
  'productIdentifier': storeId,
  'purchaseDate': date,
};

/// [refunded]: Premium was bought and refunded; RevenueCat still lists its
/// entitlement, no longer active.
Map<String, Object?> _customerInfo({
  bool premium = false,
  bool refunded = false,
  List<Map<String, Object?>> transactions = const [],
}) => {
  'entitlements': {
    'all': {
      if (premium) RevenueCatConfig.premiumEntitlement: _entitlement(),
      if (refunded) RevenueCatConfig.premiumEntitlement: _entitlement(active: false),
    },
    'active': {if (premium) RevenueCatConfig.premiumEntitlement: _entitlement()},
    'verification': 'NOT_REQUESTED',
  },
  'allPurchaseDates': <String, Object?>{},
  'activeSubscriptions': <Object?>[],
  'allPurchasedProductIdentifiers': <Object?>[],
  'nonSubscriptionTransactions': transactions,
  'firstSeen': _date,
  'originalAppUserId': 'test-user',
  'allExpirationDates': <String, Object?>{},
  'requestDate': _date,
};

Map<String, Object?> _package(String id, double price, String priceString, {String currency = 'TRY'}) => {
  'identifier': id,
  'packageType': 'CUSTOM',
  'product': {
    'identifier': id,
    'description': '',
    'title': id,
    'price': price,
    'priceString': priceString,
    'currencyCode': currency,
  },
  'presentedOfferingContext': {'offeringIdentifier': 'default'},
};

Map<String, Object?> _offerings(List<Map<String, Object?>> packages) {
  final offering = {
    'identifier': 'default',
    'serverDescription': 'Harf Kombo',
    'metadata': <String, Object?>{},
    'availablePackages': packages,
  };
  return {
    'all': {'default': offering},
    'current': offering,
  };
}

PlatformException _error(rc.PurchasesErrorCode code) => PlatformException(code: '${code.index}', message: code.name);

/// RevenueCat telling the app of a new customer info (its update listener),
/// as after a payment approved later.
Future<void> _customerInfoUpdated(Map<String, Object?> info) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall('Purchases-CustomerInfoUpdated', info)),
      (_) {},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late _Log log;
  late List<String> calls;

  /// What the store does on 'purchasePackage': answers with Premium active
  /// or not, or throws.
  late Object? Function(String package) onPurchase;
  late Object? Function() onRestore;
  late Object? Function() onCustomerInfo;
  late List<Map<String, Object?>> packages;

  setUp(() {
    log = _Log();
    calls = [];
    packages = [
      _package(AppInfo.productRemoveAds, 49.99, '₺49,99'),
      _package(AppInfo.productPowerupsSmall, 19.99, '₺19,99'),
      _package(AppInfo.productPowerupsLarge, 49.99, '₺49,99'),
    ];
    onPurchase = (id) => {
      'customerInfo': _customerInfo(premium: id == AppInfo.productRemoveAds),
      'transaction': {'transactionIdentifier': 't1', 'productIdentifier': id, 'purchaseDate': _date},
    };
    onRestore = _customerInfo;
    onCustomerInfo = _customerInfo;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'getCustomerInfo':
          final r = onCustomerInfo();
          if (r is PlatformException) throw r;
          return r;
        case 'getOfferings':
          return _offerings(packages);
        case 'purchasePackage':
          final r = onPurchase((call.arguments as Map)['packageIdentifier'] as String);
          if (r is PlatformException) throw r;
          return r;
        case 'restorePurchases':
          final r = onRestore();
          if (r is PlatformException) throw r;
          return r;
        default:
          return null;
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  Future<RevenueCatPurchaseService> started() async {
    final s = RevenueCatPurchaseService(apiKey: 'test_key', crash: log);
    await s.init();
    expect(calls, contains('setupPurchases'));
    return s;
  }

  test('prices carry the amount and currency; a free or unpriced product has no amount', () async {
    packages = [
      _package(AppInfo.productPowerupsSmall, 1.99, r'$1.99', currency: 'USD'),
      _package(AppInfo.productPowerupsLarge, 0, '', currency: ''),
    ];
    final s = await started();
    final products = await s.products();
    expect(products.map((p) => (p.id, p.price, p.amount, p.currencyCode)), [
      (AppInfo.productPowerupsSmall, r'$1.99', 1.99, 'USD'),
      (AppInfo.productPowerupsLarge, '', null, null),
    ]);
  });

  test('a bought pack is purchased with its store id, and comes in the history its purchase brings', () async {
    // RevenueCat answers a purchase with the customer info that lists it,
    // under RevenueCat's own id.
    onPurchase = (id) => {
      'customerInfo': _customerInfo(premium: true, transactions: [_transaction('harftas.$id', _date, 'rc-1')]),
      'transaction': {'transactionIdentifier': 'store-1', 'productIdentifier': 'harftas.$id', 'purchaseDate': _date},
    };
    final s = await started();
    final grants = <PurchaseGrant>[];
    final history = <List<PackRecord>>[];
    s.grants.listen(grants.add);
    s.packHistory.listen(history.add);
    final bought = await s.buy(AppInfo.productPowerupsSmall);
    expect((bought.outcome, bought.transactionId), (PurchaseOutcome.purchased, 'store-1'));
    await Future<void>.delayed(Duration.zero);
    expect(history, [
      [PackRecord(AppInfo.productPowerupsSmall, transactionId: 'rc-1', purchasedAt: DateTime.utc(2026, 12, 1, 10))],
    ]);
    expect(grants.map((g) => (g.productId, g.restored)), [
      (AppInfo.productRemoveAds, true),
    ], reason: 'no pack grant; Premium owned already is only found again');
  });

  test('the history lists our packs under either store id, each by its transaction id', () async {
    onCustomerInfo = () => _customerInfo(
      transactions: [
        _transaction('harftas.powerups_small', '2026-12-01T10:00:00Z', 'a'), // App Store
        _transaction('powerups_large', '2026-12-02T11:30:00.000Z', 'b'), // Play
        _transaction('harftas.remove_ads', '2026-12-03T09:00:00Z', 'c'), // not a pack
        _transaction('another_game_coins', '2026-12-03T09:00:00Z', 'd'), // not ours
        _transaction('powerups_small', 'yesterday', 'e'), // date unreadable: listed, undated
        _transaction('powerups_large', '2026-12-04T08:00:00Z', ''), // no id: known by product and date
      ],
    );
    final s = RevenueCatPurchaseService(apiKey: 'test_key', crash: log);
    final history = <List<PackRecord>>[];
    s.packHistory.listen(history.add);
    await s.init();
    await Future<void>.delayed(Duration.zero);
    expect(history.last, [
      PackRecord(AppInfo.productPowerupsSmall, transactionId: 'a', purchasedAt: DateTime.utc(2026, 12, 1, 10)),
      PackRecord(AppInfo.productPowerupsLarge, transactionId: 'b', purchasedAt: DateTime.utc(2026, 12, 2, 11, 30)),
      const PackRecord(AppInfo.productPowerupsSmall, transactionId: 'e'),
      PackRecord(
        AppInfo.productPowerupsLarge,
        transactionId: 'powerups_large@2026-12-04T08:00:00Z',
        purchasedAt: DateTime.utc(2026, 12, 4, 8),
      ),
    ]);
    expect(log.lines, contains(contains('unreadable purchase date "yesterday" of powerups_small')));
  });

  test('Premium is purchased only once its entitlement is active', () async {
    final s = await started();
    final grants = <PurchaseGrant>[];
    s.grants.listen(grants.add);
    expect((await s.buy(AppInfo.productRemoveAds)).outcome, PurchaseOutcome.purchased);
    await Future<void>.delayed(Duration.zero);
    expect(grants.map((g) => (g.productId, g.restored)), [(AppInfo.productRemoveAds, false)]);

    grants.clear();
    onPurchase = (id) => {
      'customerInfo': _customerInfo(),
      'transaction': {'transactionIdentifier': 't2', 'productIdentifier': id, 'purchaseDate': _date},
    };
    expect((await s.buy(AppInfo.productRemoveAds)).outcome, PurchaseOutcome.failed);
    await Future<void>.delayed(Duration.zero);
    expect(grants, isEmpty, reason: 'no entitlement, no Premium');
    expect(log.lines.last, contains('premium entitlement is not active'));
  });

  test("the player's cancel, a pending payment and an error each end their own way, granting nothing", () async {
    final s = await started();
    final grants = <PurchaseGrant>[];
    final history = <List<PackRecord>>[];
    s.grants.listen(grants.add);
    s.packHistory.listen(history.add);
    for (final (code, outcome) in [
      (rc.PurchasesErrorCode.purchaseCancelledError, PurchaseOutcome.cancelled),
      (rc.PurchasesErrorCode.paymentPendingError, PurchaseOutcome.pending),
      (rc.PurchasesErrorCode.networkError, PurchaseOutcome.failed),
      (rc.PurchasesErrorCode.storeProblemError, PurchaseOutcome.failed),
      (rc.PurchasesErrorCode.productAlreadyPurchasedError, PurchaseOutcome.failed), // a pack: not owned
    ]) {
      onPurchase = (_) => _error(code);
      expect((await s.buy(AppInfo.productPowerupsLarge)).outcome, outcome, reason: code.name);
    }
    await Future<void>.delayed(Duration.zero);
    expect(grants, isEmpty);
    expect(history, isEmpty, reason: 'no customer info came back');
  });

  test('Premium owned already comes back through restore', () async {
    final s = await started();
    onPurchase = (_) => _error(rc.PurchasesErrorCode.productAlreadyPurchasedError);
    onRestore = () => _customerInfo(premium: true);
    expect((await s.buy(AppInfo.productRemoveAds)).outcome, PurchaseOutcome.purchased);
    expect(calls, contains('restorePurchases'));

    onRestore = _customerInfo; // owned by another store account
    expect((await s.buy(AppInfo.productRemoveAds)).outcome, PurchaseOutcome.failed);
  });

  test('a product the store does not sell, or a store that never started, fails', () async {
    packages = [_package(AppInfo.productPowerupsSmall, 19.99, '₺19,99')];
    final s = await started();
    expect((await s.buy(AppInfo.productPowerupsLarge)).outcome, PurchaseOutcome.failed);
    expect(calls, isNot(contains('purchasePackage')));

    final never = RevenueCatPurchaseService(apiKey: 'test_key', crash: log);
    expect((await never.buy(AppInfo.productPowerupsSmall)).outcome, PurchaseOutcome.failed);
    expect(await never.restore(), RestoreOutcome.failed);
    expect(await never.products(), isEmpty);
  });

  test('restore says whether Premium is active, or that the store was not reached', () async {
    final s = await started();
    expect(await s.restore(), RestoreOutcome.none);
    onRestore = () => _customerInfo(premium: true);
    final grants = <PurchaseGrant>[];
    s.grants.listen(grants.add);
    expect(await s.restore(), RestoreOutcome.premium);
    await Future<void>.delayed(Duration.zero);
    expect(grants.map((g) => (g.productId, g.restored)), [(AppInfo.productRemoveAds, true)]);
    onRestore = () => _error(rc.PurchasesErrorCode.networkError);
    expect(await s.restore(), RestoreOutcome.failed);
  });

  test('a refund takes Premium back: only an answer from the store says so, never an error', () async {
    onCustomerInfo = () => _customerInfo(premium: true);
    final s = RevenueCatPurchaseService(apiKey: 'test_key', crash: log);
    final grants = <PurchaseGrant>[];
    s.grants.listen(grants.add);
    await s.init();
    await Future<void>.delayed(Duration.zero);
    expect(grants.map((g) => (g.productId, g.revoked)), [(AppInfo.productRemoveAds, false)]);

    // Offline: nothing is said, so nothing is taken.
    grants.clear();
    onRestore = () => _error(rc.PurchasesErrorCode.networkError);
    expect(await s.restore(), RestoreOutcome.failed);
    await Future<void>.delayed(Duration.zero);
    expect(grants, isEmpty, reason: 'an error never takes Premium away');

    // An account that never bought it (another store account): no
    // entitlement at all, nothing to take back.
    onRestore = _customerInfo;
    expect(await s.restore(), RestoreOutcome.none);
    await Future<void>.delayed(Duration.zero);
    expect(grants, isEmpty);

    // Refunded: the store still lists the entitlement, no longer active.
    onRestore = () => _customerInfo(refunded: true);
    expect(await s.restore(), RestoreOutcome.none);
    await Future<void>.delayed(Duration.zero);
    expect(grants.map((g) => (g.productId, g.restored, g.revoked)), [(AppInfo.productRemoveAds, true, true)]);

    // A launch that cannot reach the store says nothing either.
    final offline = RevenueCatPurchaseService(apiKey: 'test_key', crash: log);
    final heard = <PurchaseGrant>[];
    offline.grants.listen(heard.add);
    onCustomerInfo = () => _error(rc.PurchasesErrorCode.networkError);
    await offline.init();
    await Future<void>.delayed(Duration.zero);
    expect(heard, isEmpty);
  });

  // Last: RevenueCat keeps the last update it sent and hands it to every
  // listener added after it.
  test('the history comes again with every update the store sends and a restore', () async {
    final s = await started();
    final history = <List<PackRecord>>[];
    s.packHistory.listen(history.add);
    final small = _transaction('powerups_small', '2026-12-01T10:00:00Z', 'a');
    final large = _transaction('powerups_large', '2026-12-01T11:00:00Z', 'b');
    final smallAgain = _transaction('powerups_small', '2026-12-01T12:00:00Z', 'c');
    List<String> ids() => [for (final r in history.last) r.productId];

    // A payment approved later: RevenueCat sends the customer info.
    await _customerInfoUpdated(_customerInfo(transactions: [small]));
    await Future<void>.delayed(Duration.zero);
    expect(ids(), [AppInfo.productPowerupsSmall]);

    onRestore = () => _customerInfo(transactions: [small, large]);
    expect(await s.restore(), RestoreOutcome.none);
    await Future<void>.delayed(Duration.zero);
    expect(ids(), [AppInfo.productPowerupsSmall, AppInfo.productPowerupsLarge]);

    await _customerInfoUpdated(_customerInfo(transactions: [small, large, smallAgain]));
    await Future<void>.delayed(Duration.zero);
    expect(ids(), [AppInfo.productPowerupsSmall, AppInfo.productPowerupsLarge, AppInfo.productPowerupsSmall]);
    expect([for (final r in history.last) r.transactionId], ['a', 'b', 'c']);

    // Offline: nothing comes, and no history is made up.
    final heard = history.length;
    onRestore = () => _error(rc.PurchasesErrorCode.networkError);
    expect(await s.restore(), RestoreOutcome.failed);
    await Future<void>.delayed(Duration.zero);
    expect(history, hasLength(heard));
  });
}
