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

/// Premium delivered (bought now, or found again: restored), or taken back
/// ([revoked]). The app grants it. Packs never come this way: see
/// [PurchaseService.packHistory].
class PurchaseGrant {
  const PurchaseGrant(this.productId, {required this.restored, this.revoked = false});
  final String productId;
  final bool restored;

  /// The store answered that this account had Premium and has it no more: a
  /// refund. Only an answer the store really gave says so, never an error
  /// or an offline launch. Premium and its theme go; power-ups given stay.
  final bool revoked;
}

/// One pack purchase in the store's history (RevenueCat's non-subscription
/// transactions): its [transactionId], which pack ([AppInfo.packEach] knows
/// its id) and when the store says it was bought.
@immutable
class PackRecord {
  const PackRecord(this.productId, {required this.transactionId, this.purchasedAt});

  /// The store's id of this purchase, the same each time it is listed: the
  /// app grants a purchase at most once by it (AppModel's pack ledger,
  /// karar 35).
  final String transactionId;
  final String productId;

  /// In UTC; null when the store's date could not be read. Never compared
  /// with the device's clock.
  final DateTime? purchasedAt;

  @override
  bool operator ==(Object other) =>
      other is PackRecord &&
      other.transactionId == transactionId &&
      other.productId == productId &&
      other.purchasedAt == purchasedAt;

  @override
  int get hashCode => Object.hash(transactionId, productId, purchasedAt);

  @override
  String toString() => 'PackRecord($transactionId, $productId, ${purchasedAt?.toIso8601String()})';
}

/// How a [PurchaseService.buy] ended ([outcome]) and, for a purchase, the
/// store's id of its transaction when the store gives one. The history may
/// list the same purchase under another id (RevenueCat's own).
@immutable
class BuyResult {
  const BuyResult(this.outcome, {this.transactionId});
  final PurchaseOutcome outcome;
  final String? transactionId;
}

/// How a [PurchaseService.buy] ended. Only [purchased] delivers anything;
/// the player is told about every other outcome but [cancelled].
enum PurchaseOutcome {
  /// Paid. Premium comes as a [PurchaseGrant], only once its entitlement is
  /// really active; the app grants a pack itself, once (karar 35).
  purchased,

  /// The player closed the store's purchase sheet. Nothing to say.
  cancelled,

  /// The store took the order, but the payment waits for approval (iOS Ask
  /// to Buy, a pending Google Play payment). It arrives once approved, even
  /// with the app closed meanwhile: through [PurchaseService.grants] or
  /// [PurchaseService.packHistory] like any other.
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

  /// Premium, bought, found again or refunded ([PurchaseGrant.revoked]).
  /// Packs never come here: [packHistory].
  Stream<PurchaseGrant> get grants;

  /// The store's whole history of pack purchases on this account, oldest
  /// first, each time it may have changed: at launch, after a purchase or a
  /// restore, and whenever the store reports a change (a payment approved
  /// later, a purchase the app was closed during). The app grants from it
  /// only purchases it started itself and has not granted yet (AppModel's
  /// pack ledger, karar 35), however often they are listed.
  Stream<List<PackRecord>> get packHistory;

  /// What the store sells, with live prices; empty when it cannot say.
  Future<List<StoreProduct>> products();

  /// Buys [productId]; see [PurchaseOutcome].
  Future<BuyResult> buy(String productId);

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
  Stream<List<PackRecord>> get packHistory => const Stream.empty();
  @override
  Future<List<StoreProduct>> products() async => const [];
  @override
  Future<BuyResult> buy(String productId) async => const BuyResult(PurchaseOutcome.failed);
  @override
  Future<RestoreOutcome> restore() async => RestoreOutcome.failed;
  @override
  bool get supported => false;
}

class FakePurchaseService implements PurchaseService {
  FakePurchaseService({
    this.grantOnInit = const [],
    List<StoreProduct>? catalog,
    List<PackRecord> history = const [],
    DateTime Function()? clock,
  }) : assert(grantOnInit.every((id) => AppInfo.packEach(id) == null), 'packs come through the history'),
       catalog = catalog ?? defaultCatalog,
       history = List.of(history),
       clock = clock ?? DateTime.now;

  /// The three products at their Turkish prices.
  static const defaultCatalog = [
    StoreProduct(AppInfo.productRemoveAds, '₺49,99', amount: 49.99, currencyCode: 'TRY'),
    StoreProduct(AppInfo.productPowerupsSmall, '₺19,99', amount: 19.99, currencyCode: 'TRY'),
    StoreProduct(AppInfo.productPowerupsLarge, '₺49,99', amount: 49.99, currencyCode: 'TRY'),
  ];

  /// Premium delivered as a restored grant when [init] runs, the way a store
  /// reports at launch what it already knows of (Premium bought before a
  /// reinstall). Tests use it for grants that arrive while the app model is
  /// still starting up. Packs belong in [history].
  final List<String> grantOnInit;

  /// The store's history of pack purchases on this account, oldest first:
  /// what RevenueCat lists as non-subscription transactions. [init], a
  /// purchased [buy] and [restore] emit it on [packHistory], as RevenueCat
  /// does; a test may change it and call [emitHistory], as the store's
  /// listener would.
  final List<PackRecord> history;

  /// When a purchase made now is dated.
  DateTime Function() clock;

  /// Whether a pack bought through [buy] joins [history] at once. False: a
  /// store slow to list it; it waits in [unlisted] until [listLate].
  bool listPurchases = true;

  /// Packs bought while [listPurchases] was false, not in [history] yet.
  final List<PackRecord> unlisted = [];

  /// Whether a purchased [buy] answers with the id its purchase has in
  /// [history]. False: the store's own id, which the history does not use,
  /// as RevenueCat's history may not.
  bool sameIdInReceipt = true;

  int _transactions = 0;

  /// A new purchase of [productId], dated now, with an id never used before.
  PackRecord newRecord(String productId) =>
      PackRecord(productId, transactionId: 'tx-${++_transactions}', purchasedAt: clock().toUtc());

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
  final _history = StreamController<List<PackRecord>>.broadcast();

  @override
  Future<void> init() async {
    for (final id in grantOnInit) {
      owned.add(id);
      _grants.add(PurchaseGrant(id, restored: true));
    }
    emitHistory();
  }

  @override
  bool get supported => true;
  @override
  Stream<PurchaseGrant> get grants => _grants.stream;
  @override
  Stream<List<PackRecord>> get packHistory => _history.stream;

  /// Emits [history] on [packHistory], as the store does whenever it may
  /// have changed (RevenueCat's customer info listener). With [records],
  /// they become the history first.
  void emitHistory([List<PackRecord>? records]) {
    if (records != null) {
      history
        ..clear()
        ..addAll(records);
    }
    _history.add(List.unmodifiable(history));
  }

  /// Premium is refunded: no longer owned, and the store says so, as
  /// RevenueCat does with the customer info that follows a refund.
  void refund(String productId) {
    owned.remove(productId);
    _grants.add(PurchaseGrant(productId, restored: true, revoked: true));
  }

  /// A purchase of [productId] whose payment waited ([buy] said pending: Ask
  /// to Buy, a slow card) is approved now, as the store tells the app: a
  /// pack joins the history, which is emitted; Premium is delivered.
  void deliverLater(String productId) {
    if (productId == AppInfo.productRemoveAds) {
      owned.add(productId);
      _grants.add(PurchaseGrant(productId, restored: true));
    } else {
      history.add(newRecord(productId));
    }
    emitHistory();
  }

  /// The store lists the packs it was slow to ([unlisted]) at last.
  void listLate() {
    history.addAll(unlisted);
    unlisted.clear();
    emitHistory();
  }

  @override
  Future<List<StoreProduct>> products() async {
    await hold;
    return List.of(catalog);
  }

  @override
  Future<BuyResult> buy(String productId) async {
    buyCalls++;
    await hold;
    final outcome = nextOutcome;
    if (outcome != PurchaseOutcome.purchased) return BuyResult(outcome);
    String? id;
    if (productId == AppInfo.productRemoveAds) {
      owned.add(productId);
      _grants.add(PurchaseGrant(productId, restored: false));
    } else if (AppInfo.packEach(productId) != null) {
      final record = newRecord(productId);
      (listPurchases ? history : unlisted).add(record);
      id = sameIdInReceipt ? record.transactionId : 'receipt-${record.transactionId}';
    }
    emitHistory(); // as RevenueCat does with the customer info a purchase brings
    return BuyResult(outcome, transactionId: id);
  }

  @override
  Future<RestoreOutcome> restore() async {
    await hold;
    if (restoreFails) return RestoreOutcome.failed;
    for (final id in owned) {
      _grants.add(PurchaseGrant(id, restored: true));
    }
    emitHistory();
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
///
/// Every customer info RevenueCat gives ([_sync]: at launch, on each update,
/// after a purchase or a restore) tells Premium, or its refund, through
/// [grants] and the whole pack history through [packHistory]. A purchased
/// [buy] also answers with the store's id of its transaction, which the
/// history may not use (it may list RevenueCat's own): the app's ledger
/// never relies on the two matching (karar 35).
class RevenueCatPurchaseService implements PurchaseService {
  RevenueCatPurchaseService({required this.apiKey, required this.crash});
  final String apiKey;
  final CrashReporter crash;
  final _grants = StreamController<PurchaseGrant>.broadcast();
  final _history = StreamController<List<PackRecord>>.broadcast();
  final Map<String, rc.Package> _packages = {};
  bool _ready = false;

  @override
  bool get supported => true;
  @override
  Stream<PurchaseGrant> get grants => _grants.stream;
  @override
  Stream<List<PackRecord>> get packHistory => _history.stream;

  @override
  Future<void> init() async {
    try {
      if (kDebugMode) await rc.Purchases.setLogLevel(rc.LogLevel.debug);
      await rc.Purchases.configure(rc.PurchasesConfiguration(apiKey));
      _ready = true;
      // Premium bought on another device or before a reinstall, and a pack
      // whose payment was approved later or that the app was closed during,
      // show up here.
      rc.Purchases.addCustomerInfoUpdateListener(_sync);
      _sync(await rc.Purchases.getCustomerInfo());
    } on Object catch (e, st) {
      crash.record(e, st, reason: 'revenuecat init');
    }
  }

  static bool _premiumActive(rc.CustomerInfo info) =>
      info.entitlements.active.containsKey(RevenueCatConfig.premiumEntitlement);

  /// Everything [info] tells: Premium while its entitlement is active
  /// ([restored] unless it was just bought), Premium revoked once the
  /// entitlement is known but no longer active (a refund), and the pack
  /// history. [info] is always an answer RevenueCat gave: an error never
  /// gets here, so it never takes Premium away.
  void _sync(rc.CustomerInfo info, {bool restored = true}) {
    if (_premiumActive(info)) {
      _grants.add(PurchaseGrant(AppInfo.productRemoveAds, restored: restored));
    } else if (info.entitlements.all[RevenueCatConfig.premiumEntitlement]?.isActive == false) {
      _grants.add(const PurchaseGrant(AppInfo.productRemoveAds, restored: true, revoked: true));
    }
    _history.add(_packRecords(info));
  }

  /// The pack purchases in [info], in its order (oldest first). One listed
  /// with no transaction id is known by its product and date instead, which
  /// stay the same each time it is listed.
  List<PackRecord> _packRecords(rc.CustomerInfo info) {
    final records = <PackRecord>[];
    for (final t in info.nonSubscriptionTransactions) {
      final id = _ourStoreId(t.productIdentifier);
      if (id == null || AppInfo.packEach(id) == null) continue;
      final at = DateTime.tryParse(t.purchaseDate);
      if (at == null) crash.log('revenuecat: unreadable purchase date "${t.purchaseDate}" of $id');
      final tx = t.transactionIdentifier.isEmpty ? '$id@${t.purchaseDate}' : t.transactionIdentifier;
      records.add(PackRecord(id, transactionId: tx, purchasedAt: at?.toUtc()));
    }
    return List.unmodifiable(records);
  }

  static const _ourIds = {AppInfo.productRemoveAds, AppInfo.productPowerupsSmall, AppInfo.productPowerupsLarge};

  /// Our product id for a store's product id, or null for one that is not
  /// ours: without the App Store's `harftas.` prefix, and without anything
  /// after a ':' (a Play base plan).
  static String? _ourStoreId(String storeId) {
    var id = storeId.split(':').first;
    if (id.startsWith(_appStorePrefix)) id = id.substring(_appStorePrefix.length);
    return _ourIds.contains(id) ? id : null;
  }

  static const _appStorePrefix = 'harftas.';

  /// Our product id for a package: the package identifier if it matches one
  /// (custom packages), otherwise its store product's ([_ourStoreId]).
  static String? _ourId(rc.Package p) =>
      _ourIds.contains(p.identifier) ? p.identifier : _ourStoreId(p.storeProduct.identifier);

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
  Future<BuyResult> buy(String productId) async {
    const failed = BuyResult(PurchaseOutcome.failed);
    if (!_ready) return failed;
    if (!_packages.containsKey(productId)) await products();
    final pkg = _packages[productId];
    if (pkg == null) return failed;
    try {
      final result = await rc.Purchases.purchase(rc.PurchaseParams.package(pkg));
      if (productId == AppInfo.productRemoveAds && !_premiumActive(result.customerInfo)) {
        // Grant only when the entitlement is really active.
        crash.log('revenuecat: $productId bought, but the premium entitlement is not active');
        return failed;
      }
      // Premium comes as a grant; the history this purchase brings lists a
      // pack (and the listener's again: the app grants it once).
      _sync(result.customerInfo, restored: productId != AppInfo.productRemoveAds);
      final tx = result.storeTransaction.transactionIdentifier;
      return BuyResult(PurchaseOutcome.purchased, transactionId: tx.isEmpty ? null : tx);
    } on PlatformException catch (e) {
      final code = rc.PurchasesErrorHelper.getErrorCode(e);
      switch (code) {
        case rc.PurchasesErrorCode.purchaseCancelledError:
          return const BuyResult(PurchaseOutcome.cancelled);
        case rc.PurchasesErrorCode.paymentPendingError:
          // iOS Ask to Buy, a pending Play payment: it comes once approved.
          return const BuyResult(PurchaseOutcome.pending);
        case rc.PurchasesErrorCode.productAlreadyPurchasedError when productId == AppInfo.productRemoveAds:
          // Owned already (bought on another device, or before a reinstall):
          // restoring brings it to this one.
          return BuyResult(
            await restore() == RestoreOutcome.premium ? PurchaseOutcome.purchased : PurchaseOutcome.failed,
          );
        default:
          crash.log('revenuecat purchase $productId failed: $code ${e.message}');
          return failed;
      }
    }
  }

  @override
  Future<RestoreOutcome> restore() async {
    if (!_ready) return RestoreOutcome.failed;
    try {
      final info = await rc.Purchases.restorePurchases();
      _sync(info);
      return _premiumActive(info) ? RestoreOutcome.premium : RestoreOutcome.none;
    } on PlatformException catch (e) {
      crash.log('revenuecat restore failed: ${rc.PurchasesErrorHelper.getErrorCode(e)} ${e.message}');
      return RestoreOutcome.failed;
    }
  }
}
