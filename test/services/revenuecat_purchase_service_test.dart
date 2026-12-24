// How a RevenueCat purchase ends, as the Shop tells the player: a purchase
// delivers (Premium only once its entitlement is active), the player's own
// cancel is cancelled, a payment waiting for approval (Ask to Buy, a slow
// card) is pending, and anything else fails without granting. Premium owned
// already (another device, a reinstall) comes back through restore. Prices
// carry the store's amount and currency so the Shop can say what one
// power-up costs.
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

Map<String, Object?> _entitlement() => {
  'identifier': RevenueCatConfig.premiumEntitlement,
  'isActive': true,
  'willRenew': false,
  'latestPurchaseDate': _date,
  'originalPurchaseDate': _date,
  'productIdentifier': AppInfo.productRemoveAds,
  'isSandbox': true,
};

Map<String, Object?> _customerInfo({bool premium = false}) => {
  'entitlements': {
    'all': {if (premium) RevenueCatConfig.premiumEntitlement: _entitlement()},
    'active': {if (premium) RevenueCatConfig.premiumEntitlement: _entitlement()},
    'verification': 'NOT_REQUESTED',
  },
  'allPurchaseDates': <String, Object?>{},
  'activeSubscriptions': <Object?>[],
  'allPurchasedProductIdentifiers': <Object?>[],
  'nonSubscriptionTransactions': <Object?>[],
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late _Log log;
  late List<String> calls;

  /// What the store does on 'purchasePackage': answers with Premium active
  /// or not, or throws.
  late Object? Function(String package) onPurchase;
  late Object? Function() onRestore;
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
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'getCustomerInfo':
          return _customerInfo();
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

  test('a bought pack is purchased and delivered once', () async {
    final s = await started();
    final grants = <PurchaseGrant>[];
    s.grants.listen(grants.add);
    expect(await s.buy(AppInfo.productPowerupsSmall), PurchaseOutcome.purchased);
    await Future<void>.delayed(Duration.zero);
    expect(grants.map((g) => (g.productId, g.restored)), [(AppInfo.productPowerupsSmall, false)]);
  });

  test('Premium is purchased only once its entitlement is active', () async {
    final s = await started();
    final grants = <PurchaseGrant>[];
    s.grants.listen(grants.add);
    expect(await s.buy(AppInfo.productRemoveAds), PurchaseOutcome.purchased);
    await Future<void>.delayed(Duration.zero);
    expect(grants.map((g) => g.productId), contains(AppInfo.productRemoveAds));

    grants.clear();
    onPurchase = (id) => {
      'customerInfo': _customerInfo(),
      'transaction': {'transactionIdentifier': 't2', 'productIdentifier': id, 'purchaseDate': _date},
    };
    expect(await s.buy(AppInfo.productRemoveAds), PurchaseOutcome.failed);
    await Future<void>.delayed(Duration.zero);
    expect(grants, isEmpty, reason: 'no entitlement, no Premium');
    expect(log.lines.last, contains('premium entitlement is not active'));
  });

  test("the player's cancel, a pending payment and an error each end their own way, granting nothing", () async {
    final s = await started();
    final grants = <PurchaseGrant>[];
    s.grants.listen(grants.add);
    for (final (code, outcome) in [
      (rc.PurchasesErrorCode.purchaseCancelledError, PurchaseOutcome.cancelled),
      (rc.PurchasesErrorCode.paymentPendingError, PurchaseOutcome.pending),
      (rc.PurchasesErrorCode.networkError, PurchaseOutcome.failed),
      (rc.PurchasesErrorCode.storeProblemError, PurchaseOutcome.failed),
      (rc.PurchasesErrorCode.productAlreadyPurchasedError, PurchaseOutcome.failed), // a pack: not owned
    ]) {
      onPurchase = (_) => _error(code);
      expect(await s.buy(AppInfo.productPowerupsLarge), outcome, reason: code.name);
    }
    await Future<void>.delayed(Duration.zero);
    expect(grants, isEmpty);
  });

  test('Premium owned already comes back through restore', () async {
    final s = await started();
    onPurchase = (_) => _error(rc.PurchasesErrorCode.productAlreadyPurchasedError);
    onRestore = () => _customerInfo(premium: true);
    expect(await s.buy(AppInfo.productRemoveAds), PurchaseOutcome.purchased);
    expect(calls, contains('restorePurchases'));

    onRestore = _customerInfo; // owned by another store account
    expect(await s.buy(AppInfo.productRemoveAds), PurchaseOutcome.failed);
  });

  test('a product the store does not sell, or a store that never started, fails', () async {
    packages = [_package(AppInfo.productPowerupsSmall, 19.99, '₺19,99')];
    final s = await started();
    expect(await s.buy(AppInfo.productPowerupsLarge), PurchaseOutcome.failed);
    expect(calls, isNot(contains('purchasePackage')));

    final never = RevenueCatPurchaseService(apiKey: 'test_key', crash: log);
    expect(await never.buy(AppInfo.productPowerupsSmall), PurchaseOutcome.failed);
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
}
