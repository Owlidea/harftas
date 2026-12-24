import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart' as rc;

import '../config/app_info.dart';
import 'crash_reporter.dart';

class StoreProduct {
  const StoreProduct(this.id, this.price, {this.amount, this.currencyCode});
  final String id;

  /// Localised price string from the store, e.g. "₺49,99".
  final String price;

  /// [price] as a number in [currencyCode], e.g. 49.99, when the store gives
  /// one. A pack's per-power-up price and its best-value tag need both and
  /// are left out without them.
  final double? amount;

  /// ISO 4217 code of [price], e.g. "TRY".
  final String? currencyCode;
}

/// Delivered purchase (new or restored). The app grants the content.
class PurchaseGrant {
  const PurchaseGrant(this.productId, {required this.restored});
  final String productId;
  final bool restored;
}

/// How a [PurchaseService.buy] ended. Only [purchased] delivers anything;
/// the player is told about every other outcome but [cancelled].
enum PurchaseOutcome {
  /// Paid: a [PurchaseGrant] was emitted (for Premium only once its
  /// entitlement is really active).
  purchased,

  /// The player closed the store's purchase sheet. Nothing to say.
  cancelled,

  /// The store took the order, but the payment waits for approval (iOS Ask
  /// to Buy, a pending Google Play payment). It arrives once approved.
  pending,

  /// Nothing was bought: no store, no such product, a network or store
  /// error.
  failed,
}

/// What a [PurchaseService.restore] found.
enum RestoreOutcome {
  /// Premium is active: restored now, or owned already.
  premium,

  /// The store answered and holds no Premium for this account.
  none,

  /// The store could not be asked (offline, not set up); nothing changed.
  failed,
}

/// In-app purchases behind an interface (spec 12). Restore is mandatory.
abstract interface class PurchaseService {
  Future<void> init();
  Stream<PurchaseGrant> get grants;

  /// What the store sells, with live prices; empty when it cannot say.
  Future<List<StoreProduct>> products();

  /// Buys [productId]; see [PurchaseOutcome].
  Future<PurchaseOutcome> buy(String productId);

  /// Asks the store again what this account owns. Premium comes back
  /// through [grants], as at launch.
  Future<RestoreOutcome> restore();

  /// False where no store exists (web release): purchase UI is replaced by a
  /// "available in the mobile app" note.
  bool get supported;
}

/// Web / desktop release: nothing can be bought.
class NoPurchaseService implements PurchaseService {
  @override
  Future<void> init() async {}
  @override
  Stream<PurchaseGrant> get grants => const Stream.empty();
  @override
  Future<List<StoreProduct>> products() async => const [];
  @override
  Future<PurchaseOutcome> buy(String productId) async => PurchaseOutcome.failed;
  @override
  Future<RestoreOutcome> restore() async => RestoreOutcome.failed;
  @override
  bool get supported => false;
}

class FakePurchaseService implements PurchaseService {
  FakePurchaseService({this.grantOnInit = const [], List<StoreProduct>? catalog}) : catalog = catalog ?? defaultCatalog;

  /// The three products at their Turkish prices.
  static const defaultCatalog = [
    StoreProduct(AppInfo.productRemoveAds, '₺49,99', amount: 49.99, currencyCode: 'TRY'),
    StoreProduct(AppInfo.productPowerupsSmall, '₺19,99', amount: 19.99, currencyCode: 'TRY'),
    StoreProduct(AppInfo.productPowerupsLarge, '₺49,99', amount: 49.99, currencyCode: 'TRY'),
  ];

  /// Product ids delivered as restored grants when [init] runs, the way a
  /// store reports at launch what it already knows of (such as Premium
  /// bought before a reinstall). Tests use it for grants that arrive while
  /// the app model is still starting up.
  final List<String> grantOnInit;

  /// What [products] answers; empty: the store has nothing to sell now
  /// (offline, no offering).
  List<StoreProduct> catalog;

  /// What every [buy] returns until changed. Only purchased delivers, and
  /// owns Premium.
  PurchaseOutcome nextOutcome = PurchaseOutcome.purchased;

  /// Makes [restore] fail, as offline.
  bool restoreFails = false;

  /// When set, [buy], [products] and [restore] wait for it before they
  /// answer: a test holds a purchase, a price fetch or a restore open.
  Future<void>? hold;

  /// Calls of [buy] so far.
  int buyCalls = 0;

  /// What this account owns at the store; [restore] brings it back. A test
  /// may add Premium bought "on another device".
  final Set<String> owned = {};

  final _grants = StreamController<PurchaseGrant>.broadcast();

  @override
  Future<void> init() async {
    for (final id in grantOnInit) {
      if (id == AppInfo.productRemoveAds) owned.add(id);
      _grants.add(PurchaseGrant(id, restored: true));
    }
  }

  @override
  bool get supported => true;
  @override
  Stream<PurchaseGrant> get grants => _grants.stream;

  @override
  Future<List<StoreProduct>> products() async {
    await hold;
    return List.of(catalog);
  }

  @override
  Future<PurchaseOutcome> buy(String productId) async {
    buyCalls++;
    await hold;
    final outcome = nextOutcome;
    if (outcome != PurchaseOutcome.purchased) return outcome;
    if (productId == AppInfo.productRemoveAds) owned.add(productId);
    _grants.add(PurchaseGrant(productId, restored: false));
    return outcome;
  }

  @override
  Future<RestoreOutcome> restore() async {
    await hold;
    if (restoreFails) return RestoreOutcome.failed;
    for (final id in owned) {
      _grants.add(PurchaseGrant(id, restored: true));
    }
    return owned.contains(AppInfo.productRemoveAds) ? RestoreOutcome.premium : RestoreOutcome.none;
  }
}

/// RevenueCat (App Store + Google Play). RevenueCat validates receipts on
/// its servers and keeps the "premium" entitlement in sync across devices
/// and reinstalls.
///
/// Dashboard setup (docs/revenuecat.md): one offering marked "current" whose
/// custom packages are named after our product ids (`remove_ads`,
/// `powerups_small`, `powerups_large`), and an entitlement
/// [RevenueCatConfig.premiumEntitlement] attached to the remove-ads product.
/// Store product ids may differ per store: Play uses the bare ids, the App
/// Store uses `harftas.`-prefixed ones (Apple ids are unique per account).
class RevenueCatPurchaseService implements PurchaseService {
  RevenueCatPurchaseService({required this.apiKey, required this.crash});
  final String apiKey;
  final CrashReporter crash;
  final _grants = StreamController<PurchaseGrant>.broadcast();
  final Map<String, rc.Package> _packages = {};
  bool _ready = false;

  @override
  bool get supported => true;
  @override
  Stream<PurchaseGrant> get grants => _grants.stream;

  @override
  Future<void> init() async {
    try {
      if (kDebugMode) await rc.Purchases.setLogLevel(rc.LogLevel.debug);
      await rc.Purchases.configure(rc.PurchasesConfiguration(apiKey));
      _ready = true;
      // Premium bought on another device / before a reinstall shows up here.
      rc.Purchases.addCustomerInfoUpdateListener(_syncPremium);
      _syncPremium(await rc.Purchases.getCustomerInfo());
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'revenuecat init');
    }
  }

  static bool _premiumActive(rc.CustomerInfo info) =>
      info.entitlements.active.containsKey(RevenueCatConfig.premiumEntitlement);

  void _syncPremium(rc.CustomerInfo info, {bool restored = true}) {
    if (_premiumActive(info)) {
      _grants.add(PurchaseGrant(AppInfo.productRemoveAds, restored: restored));
    }
  }

  /// Our product id for a package: the package identifier if it matches one
  /// (custom packages), otherwise the store product id without the App Store
  /// `harftas.` prefix.
  static String? _ourId(rc.Package p) {
    const ids = {AppInfo.productRemoveAds, AppInfo.productPowerupsSmall, AppInfo.productPowerupsLarge};
    if (ids.contains(p.identifier)) return p.identifier;
    final storeId = p.storeProduct.identifier.split(':').first.replaceFirst('harftas.', '');
    return ids.contains(storeId) ? storeId : null;
  }

  @override
  Future<List<StoreProduct>> products() async {
    if (!_ready) return const [];
    try {
      final offerings = await rc.Purchases.getOfferings();
      final current = offerings.current;
      if (current == null) {
        crash.log('revenuecat: no current offering');
        return const [];
      }
      _packages.clear();
      for (final p in current.availablePackages) {
        final id = _ourId(p);
        if (id != null) _packages[id] = p;
      }
      return [
        for (final MapEntry(key: id, value: p) in _packages.entries)
          StoreProduct(
            id,
            p.storeProduct.priceString,
            amount: p.storeProduct.price > 0 ? p.storeProduct.price : null,
            currencyCode: p.storeProduct.currencyCode.isEmpty ? null : p.storeProduct.currencyCode,
          ),
      ];
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'revenuecat offerings');
      return const [];
    }
  }

  @override
  Future<PurchaseOutcome> buy(String productId) async {
    if (!_ready) return PurchaseOutcome.failed;
    if (!_packages.containsKey(productId)) await products();
    final pkg = _packages[productId];
    if (pkg == null) return PurchaseOutcome.failed;
    try {
      final result = await rc.Purchases.purchase(rc.PurchaseParams.package(pkg));
      if (productId == AppInfo.productRemoveAds && !_premiumActive(result.customerInfo)) {
        // Grant only when the entitlement is really active.
        crash.log('revenuecat: $productId bought, but the premium entitlement is not active');
        return PurchaseOutcome.failed;
      }
      _grants.add(PurchaseGrant(productId, restored: false));
      return PurchaseOutcome.purchased;
    } on PlatformException catch (e) {
      final code = rc.PurchasesErrorHelper.getErrorCode(e);
      switch (code) {
        case rc.PurchasesErrorCode.purchaseCancelledError:
          return PurchaseOutcome.cancelled;
        case rc.PurchasesErrorCode.paymentPendingError:
          // iOS Ask to Buy, a pending Play payment: it comes once approved.
          return PurchaseOutcome.pending;
        case rc.PurchasesErrorCode.productAlreadyPurchasedError when productId == AppInfo.productRemoveAds:
          // Owned already (bought on another device, or before a reinstall):
          // restoring brings it to this one.
          return await restore() == RestoreOutcome.premium ? PurchaseOutcome.purchased : PurchaseOutcome.failed;
        default:
          crash.log('revenuecat purchase $productId failed: $code ${e.message}');
          return PurchaseOutcome.failed;
      }
    }
  }

  @override
  Future<RestoreOutcome> restore() async {
    if (!_ready) return RestoreOutcome.failed;
    try {
      final info = await rc.Purchases.restorePurchases();
      _syncPremium(info);
      return _premiumActive(info) ? RestoreOutcome.premium : RestoreOutcome.none;
    } on PlatformException catch (e) {
      crash.log('revenuecat restore failed: ${rc.PurchasesErrorHelper.getErrorCode(e)} ${e.message}');
      return RestoreOutcome.failed;
    }
  }
}
