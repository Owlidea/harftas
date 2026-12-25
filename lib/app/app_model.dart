import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../config/app_info.dart';
import '../core/core.dart';
import '../data/dictionary/dictionary_loader.dart';
import '../data/repositories.dart';
import '../progress/calendar.dart';
import '../progress/missions.dart';
import '../progress/profile.dart';
import '../progress/progression.dart';
import '../progress/summaries.dart';
import '../progress/wordbook.dart';
import '../services/ads_service.dart';
import '../services/analytics.dart';
import '../services/audio_service.dart';
import '../services/consent_service.dart';
import '../services/crash_reporter.dart';
import '../services/haptics_service.dart';
import '../services/notification_service.dart';
import '../services/purchase_service.dart';

class AppServices {
  AppServices({
    required this.games,
    required this.profiles,
    required this.audio,
    required this.haptics,
    required this.analytics,
    required this.crash,
    required this.ads,
    required this.purchases,
    required this.notifications,
    required this.consent,
  });

  final GameRepository games;
  final ProfileRepository profiles;
  final AudioService audio;
  final HapticsService haptics;
  final Analytics analytics;
  final CrashReporter crash;
  final AdsService ads;
  final PurchaseService purchases;
  final NotificationService notifications;
  final ConsentService consent;
}

/// Texts needed for scheduling reminders (keeps l10n out of this class).
class ReminderTexts {
  const ReminderTexts({
    required this.dailyTitle,
    required this.dailyBody,
    required this.streakTitle,
    required this.streakBody,
    required this.channelName,
    required this.channelDescription,
  });
  final String dailyTitle;
  final String dailyBody;
  final String streakTitle;
  final String Function(int days) streakBody;

  /// The Android notification channel's name and description in the
  /// player's language (system settings show them).
  final String channelName;
  final String channelDescription;
}

/// What the pack ledger knew of one pack's purchases as a purchase of it
/// began: [known] purchases granted or about to be, [listed] in the history.
typedef _PackMark = ({int known, int listed});

/// How a bought pack showed up in the store's history: [owed], so the
/// ledger grants it, or listed but [unowed]: a refund left the history
/// shorter than what was granted.
enum _PackSeen { owed, unowed }

/// App-wide state: settings, profile, wordbook, dictionary, saved games.
class AppModel extends ChangeNotifier {
  AppModel(this.services, {DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  final AppServices services;
  final DateTime Function() clock;

  AppSettings settings = const AppSettings();
  PlayerProfile profile = PlayerProfile();
  GameState? savedClassic;
  Object? loadError;
  StreamSubscription<PurchaseGrant>? _purchaseSub;
  StreamSubscription<List<PackRecord>>? _historySub;

  /// Bumped whenever power-ups are added to the inventory (a purchase, a
  /// gift, a reward), with or without a classic game in progress. A game
  /// screen listens, so a grant shows in its game at once and survives the
  /// next move (karar 26).
  final ValueNotifier<int> inventoryVersion = ValueNotifier(0);

  // Per word language (karar 29), loaded on first use.
  final Map<String, LoadedData> _data = {};
  final Map<String, GameEngine> _engines = {};
  final Map<String, Wordbook> _wordbooks = {};
  AssetBundle? _bundle;

  /// Language of new games and of the daily puzzle, Kelime Defteri and
  /// records shown. Players from before karar 29 have none set: Turkish.
  WordLanguage get wordLanguage => WordLanguage.byCode(settings.wordLanguage) ?? WordLanguage.turkish;

  /// Data and engine of [wordLanguage] (null while loading).
  LoadedData? get data => _data[wordLanguage.code];
  GameEngine? get engine => _engines[wordLanguage.code];

  /// A game is always played by the engine of its own language.
  GameEngine? engineFor(String language) => _engines[language];
  LoadedData? dataFor(String language) => _data[language];

  /// Kelime Defteri of [wordLanguage].
  Wordbook get wordbook => wordbookFor(wordLanguage.code);
  Wordbook wordbookFor(String language) => _wordbooks.putIfAbsent(language, Wordbook.new);

  /// Word language to suggest on first start: Turkish in Turkey or on a
  /// Turkish device, else the device language when it is playable, else
  /// English.
  static WordLanguage suggestedLanguage(Locale locale) {
    if (locale.countryCode == 'TR' || locale.languageCode == 'tr') return WordLanguage.turkish;
    return WordLanguage.byCode(locale.languageCode) ?? WordLanguage.english;
  }

  /// Games that ended while unrecorded (e.g. app closed on game-over) are
  /// recorded on next launch; their results are kept for one toast.
  GameEndResult? recoveredResult;

  /// True once settings/profile are read from storage.
  bool profileLoaded = false;

  DayKey get today => DayKey.istanbul(clock());

  /// The dictionaries of [wordLanguage] are loaded and the saved classic game
  /// is restored. Only then can a game start: one started earlier would be
  /// replaced by the saved game once it is restored.
  bool get ready => engine != null && _gamesRestored;

  Future<void> init(AssetBundle bundle) async {
    settings = await services.profiles.loadSettings();
    profile = await services.profiles.loadProfile();
    // The pack ledger begins with this install's first launch of 1.2, saved
    // below before the store starts: packs its history shows from before
    // were granted by an older version or belong to an earlier install.
    profile.packLedgerSince ??= clock().toUtc();
    Progression.syncLevelUnlocks(profile);
    // Owners from before 1.2 get Premium's perks on their first launch of it,
    // offline too: the theme now, the welcome gift once the saved game is
    // back.
    if (profile.adsRemoved) _unlockPremium();
    _wordbooks[wordLanguage.code] = await services.profiles.loadWordbook(wordLanguage.code);
    profile.sessions++;
    Progression.ensureMissions(profile, today);
    await services.profiles.saveProfile(profile);
    profileLoaded = true;
    _applySettings();
    notifyListeners();
    services.analytics.log(AnalyticsEvent.appOpen, {'session': profile.sessions});

    _purchaseSub = services.purchases.grants.listen(_onPurchase);
    _historySub = services.purchases.packHistory.listen(_onPackHistory);
    // Not awaited: prices are fetched once the store has started, so an
    // in-game offer can show them at once.
    _purchasesInit = _startStore();
    unawaited(services.audio.init().then((_) => _applySettings()));
    unawaited(_startNotifications());
    // Consent and the iOS tracking prompt wait until the tutorial is done,
    // so nothing covers the first-run intro ([ensureAds]).
    if (profile.tutorialDone) unawaited(ensureAds());
    await loadData(bundle);
  }

  Future<void>? _adsInit;
  bool _adsAllowed = false;
  bool _disposed = false;

  /// Completes once consent was asked and, if it allows ads, the ad SDK has
  /// started ([ensureAds]); at once while nobody has asked yet. The app
  /// never waits for it; tests do.
  Future<void> get adsStarted => _adsInit ?? Future<void>.value();

  /// Asks for consent (Google's form where required, then the iOS tracking
  /// prompt) and, if it allows ads, starts the ad SDK: once per launch,
  /// however often it is called. Called at launch when the tutorial is
  /// already done, when it ends or is skipped, as a fallback when a game
  /// starts, before a rewarded ad and after a Premium refund. Premium owners
  /// see no ads: they are never asked, and no ad SDK starts for them.
  Future<void> ensureAds() {
    if (profile.adsRemoved) return Future<void>.value();
    return _adsInit ??= _initAds();
  }

  Future<void> _initAds() async {
    try {
      final allowed = await services.consent.gather();
      if (!allowed) return;
      await services.ads.init();
      _adsAllowed = true;
      if (!_disposed) notifyListeners();
    } on Object catch (e, st) {
      services.crash.record(e, st, reason: 'consent/ads');
    } finally {
      _adsAsked = true;
    }
  }

  /// [ensureAds] has finished: consent was asked and answered.
  bool _adsAsked = false;

  Future<void> loadData(AssetBundle bundle) async {
    _bundle = bundle;
    loadError = null;
    notifyListeners();
    var restored = false;
    try {
      await _ensureLanguage(wordLanguage);
      // The saved classic game may be in another language than new games.
      final saved = await services.games.loadClassic();
      final savedLanguage = WordLanguage.byCode(saved?.language);
      if (saved == null) {
        savedClassic = null;
      } else if (savedLanguage == null) {
        await services.games.clearClassic(); // a language this version cannot play
      } else {
        final e = await _ensureLanguage(savedLanguage);
        if (saved.isOver) {
          recoveredResult = await recordGameEnd(saved);
          await services.games.clearClassic();
        } else {
          savedClassic = e.revalidate(saved);
        }
      }
      restored = true;
    } on Object catch (e, st) {
      loadError = e;
      services.crash.record(e, st, reason: 'data load');
    }
    // A failed load keeps what waits for the saved game until a retry
    // restores it: given to the profile alone now, it would be undone the
    // moment that game comes back with its old counts.
    if (restored) _onGamesRestored();
    notifyListeners();
  }

  // ------------------------------------------------ grants during startup

  /// True once [loadData] has restored the saved classic game, or found none
  /// to restore. Before that a power-up given to the profile alone would be
  /// lost: the saved game comes back with its old counts, and its next move
  /// copies them over the profile.
  bool _gamesRestored = false;

  /// Store grants that arrived before that, in order ([_whenGamesRestored]).
  final List<void Function()> _queuedGrants = [];

  /// Power-ups given before that (the gift and the Shop work while the
  /// dictionaries load). The profile has them already; the saved game gets
  /// them as soon as it is restored.
  final Map<PowerupType, int> _heldForSavedGame = {};

  /// Runs [grant] once the saved classic game is restored, or at once when
  /// it already is. Packs the store delivers go through here: nothing of
  /// them is applied or saved before that, so the app closing meanwhile
  /// never leaves one half-granted. Flags such as Premium do not wait.
  void _whenGamesRestored(void Function() grant) {
    if (_gamesRestored) {
      grant();
    } else {
      _queuedGrants.add(grant);
    }
  }

  /// The saved classic game is back, or there is none: the power-ups held
  /// for it go in, then the queued grants, in the order they came.
  void _onGamesRestored() {
    if (_heldForSavedGame.isNotEmpty) {
      _grantRunningGame(Map.of(_heldForSavedGame));
      _heldForSavedGame.clear();
    }
    _gamesRestored = true;
    final queued = List.of(_queuedGrants);
    _queuedGrants.clear();
    for (final grant in queued) {
      try {
        grant();
      } on Object catch (e, st) {
        services.crash.record(e, st, reason: 'queued grant');
      }
    }
  }

  /// Loads the dictionaries, engine and Kelime Defteri of [language] once.
  Future<GameEngine> _ensureLanguage(WordLanguage language) async {
    final have = _engines[language.code];
    if (have != null) return have;
    final d = await DataLoader.load(_bundle!, language);
    _wordbooks[language.code] ??= await services.profiles.loadWordbook(language.code);
    _data[language.code] = d;
    return _engines[language.code] = GameEngine(config: d.config, dictionary: d.words, common: d.common);
  }

  /// Switches the language of new games, the daily puzzle and the Kelime
  /// Defteri shown. A classic game in progress keeps its own language.
  Future<void> setWordLanguage(WordLanguage language) async {
    if (language == wordLanguage && settings.wordLanguage != null) return;
    await updateSettings(settings.copyWith(wordLanguage: language.code), key: 'wordLanguage');
    if (_bundle == null) return; // init() has not loaded data yet; it will
    try {
      await _ensureLanguage(language);
    } on Object catch (e, st) {
      loadError = e;
      services.crash.record(e, st, reason: 'language load');
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ settings

  Future<void> updateSettings(AppSettings s, {String? key}) async {
    settings = s;
    _applySettings();
    notifyListeners();
    await services.profiles.saveSettings(s);
    if (key != null) services.analytics.log(AnalyticsEvent.settingsChanged, {'key': key});
  }

  void _applySettings() {
    services.audio
      ..soundEnabled = settings.sound
      ..musicEnabled = settings.music;
    services.haptics.enabled = settings.haptics;
  }

  // ------------------------------------------------------------- profile

  Future<void> saveProfile() async {
    notifyListeners();
    await services.profiles.saveProfile(profile);
  }

  // ------------------------------------------------------------ purchases

  /// Completes once the store has started ([PurchaseService.init]); price
  /// fetches wait for it.
  final Completer<void> _storeStarted = Completer<void>();
  Future<void>? _purchasesInit;
  List<StoreProduct> _products = const [];
  Future<void>? _productsFetch;
  String? _purchasing;
  Future<RestoreOutcome>? _restoring;

  /// Completes once the store has started and its products were first
  /// fetched. The app never waits for it; tests do.
  Future<void> get purchasesStarted => _purchasesInit ?? Future<void>.value();

  Future<void> _startStore() async {
    try {
      await services.purchases.init();
    } on Object catch (e, st) {
      services.crash.record(e, st, reason: 'purchases init');
    }
    if (!_storeStarted.isCompleted) _storeStarted.complete();
    await refreshProducts();
  }

  /// What the store sells, with live prices, fetched at launch and whenever
  /// a screen asks ([refreshProducts]), so any offer can show its price at
  /// once. Empty until the first fetch, and while the store has had nothing
  /// to sell.
  List<StoreProduct> get products => _products;

  /// True once a fetch has finished, even an empty one: with no [products]
  /// then, the store is unavailable.
  bool get productsLoaded => _productsLoaded;
  bool _productsLoaded = false;

  /// A fetch is running.
  bool get productsLoading => _productsFetch != null;

  /// Product [id] as the store sells it, or null (not sold, or not fetched).
  StoreProduct? productFor(String id) => _products.where((p) => p.id == id).firstOrNull;

  /// The store's localised price of [id], e.g. "₺19,99", or null.
  String? priceOf(String id) => productFor(id)?.price;

  /// Fetches [products] again once the store has started; a call while a
  /// fetch runs joins it. An empty answer keeps what an earlier fetch found:
  /// the store can still sell it. Listeners hear only after the fetch, so a
  /// screen may call this from initState.
  Future<void> refreshProducts() => _productsFetch ??= _fetchProducts();

  Future<void> _fetchProducts() async {
    try {
      if (!_storeStarted.isCompleted) await _storeStarted.future;
      // Future.sync: even a store that throws at once answers later, never
      // during the caller's build.
      final fresh = await Future.sync(services.purchases.products);
      if (fresh.isNotEmpty || _products.isEmpty) _products = List.unmodifiable(fresh);
    } on Object catch (e, st) {
      services.crash.record(e, st, reason: 'products');
    } finally {
      _productsLoaded = true;
      _productsFetch = null;
      if (!_disposed) notifyListeners();
    }
  }

  /// The product whose purchase is running, or null. One purchase at a
  /// time: every buy button waits meanwhile.
  String? get purchasing => _purchasing;

  /// Buys [id] ([PurchaseService.buy]). Premium is on once the purchase
  /// returns (its grant from the store changes nothing more); a pack comes
  /// through the store's history ([_onPackHistory]), and its purchase ends
  /// only once the history has listed it, or it was granted without
  /// ([_receivePack]). Logged with [entry], the place the offer was opened
  /// from ('store', ...) and how it ended. While another purchase runs
  /// nothing is asked of the store: cancelled.
  Future<PurchaseOutcome> buy(String id, {required String entry}) async {
    if (_purchasing != null) return PurchaseOutcome.cancelled;
    _purchasing = id;
    if (!_disposed) notifyListeners();
    final before = (known: _packsKnown(id), listed: _packsListed[id] ?? 0);
    var outcome = PurchaseOutcome.failed;
    try {
      outcome = await services.purchases.buy(id);
      if (outcome == PurchaseOutcome.purchased) {
        // Premium is purchased only with its entitlement active: on at once,
        // so whoever says how the purchase went finds its perks in place.
        if (id == AppInfo.productRemoveAds) _onPremium();
        if (AppInfo.packEach(id) != null) await _receivePack(id, before);
      }
    } on Object catch (e, st) {
      services.crash.record(e, st, reason: 'purchase $id');
    } finally {
      _purchasing = null;
      if (!_disposed) notifyListeners();
    }
    services.analytics.log(AnalyticsEvent.purchase, {'product': id, 'entry': entry, 'outcome': outcome.name});
    return outcome;
  }

  /// Asks the store what this account owns ([PurchaseService.restore]);
  /// Premium found is on once this returns, as its grant would have it. A
  /// call while one runs joins it.
  Future<RestoreOutcome> restorePurchases() => _restoring ??= _restore().whenComplete(() => _restoring = null);

  Future<RestoreOutcome> _restore() async {
    try {
      final outcome = await services.purchases.restore();
      if (outcome == RestoreOutcome.premium) _onPremium();
      return outcome;
    } on Object catch (e, st) {
      services.crash.record(e, st, reason: 'restore');
      return RestoreOutcome.failed;
    }
  }

  /// Premium bought, found again or refunded. Packs come through the
  /// history instead ([_onPackHistory]).
  void _onPurchase(PurchaseGrant g) {
    if (g.productId != AppInfo.productRemoveAds) return;
    if (g.revoked) {
      _revokePremium();
    } else {
      _onPremium();
    }
  }

  // -------------------------------------------------------------- Premium
  //
  // Harf Kombo Premium (the remove_ads product): every rewarded bonus at
  // once with no ad, under the same caps; the daily gift doubled
  // ([dailyGiftCount]); the Royal theme; and a welcome gift of
  // [PremiumPerks.welcomeEach] of each power-up, once per profile.

  /// Premium is on: bought, restored, found by the store at launch. Every
  /// way it comes calls this; once on, a second call changes nothing.
  void _onPremium() {
    if (_disposed) return;
    if (_unlockPremium()) unawaited(saveProfile());
  }

  /// Turns Premium's perks on: no ads, the Royal theme and, unless given
  /// before, the welcome gift, which waits for the saved game as every store
  /// grant does ([_whenGamesRestored]). Returns whether the profile changed.
  bool _unlockPremium() {
    final wasOwner = profile.adsRemoved;
    profile.adsRemoved = true;
    final themeAdded = profile.unlockedThemes.add(PremiumPerks.themeId);
    if (!profile.premiumWelcomeGiven && !_welcomeQueued) {
      _welcomeQueued = true;
      _whenGamesRestored(_giveWelcome);
    }
    return !wasOwner || themeAdded;
  }

  /// The welcome gift waits in [_whenGamesRestored].
  bool _welcomeQueued = false;

  bool _welcomePending = false;

  /// Premium's welcome gift has just been given, and nobody has said so yet.
  /// The purchase or restore that brought Premium says it; otherwise Home
  /// does, over whatever screen is open ([takePremiumWelcome]).
  bool get premiumWelcomePending => _welcomePending;

  /// Returns [premiumWelcomePending] and clears it: the caller tells the
  /// player.
  bool takePremiumWelcome() {
    final pending = _welcomePending;
    _welcomePending = false;
    return pending;
  }

  /// The welcome gift, saved with its flag: unless it was given before, or
  /// Premium was refunded while it waited. It reaches a game in progress.
  void _giveWelcome() {
    _welcomeQueued = false;
    if (!profile.adsRemoved || profile.premiumWelcomeGiven) return;
    profile.premiumWelcomeGiven = true;
    _addAllPowerups(PremiumPerks.welcomeEach);
    _welcomePending = true;
    services.analytics.log(AnalyticsEvent.premiumWelcome, {'each': PremiumPerks.welcomeEach});
    unawaited(saveProfile());
  }

  /// The store says Premium was refunded: ads come back, and the Royal
  /// theme goes (the app falls back to the classic look). Power-ups already
  /// given, the welcome gift's too, stay; the gift is never given again.
  void _revokePremium() {
    if (_disposed) return;
    final wasOwner = profile.adsRemoved;
    final themeRemoved = profile.unlockedThemes.remove(PremiumPerks.themeId);
    profile.adsRemoved = false;
    _welcomePending = false;
    if (!wasOwner && !themeRemoved) return;
    services.analytics.log(AnalyticsEvent.premiumRevoked);
    unawaited(saveProfile());
    // Ads are back: consent is asked now, as for anyone else.
    unawaited(ensureAds());
  }

  // ---------------------------------------------------------- pack ledger
  //
  // A paid pack is never lost and never granted twice (karar 35). Every pack
  // purchase the store's history lists since [PlayerProfile.packLedgerSince]
  // is owed once: what the history holds beyond [PlayerProfile.packsGranted]
  // is granted, however often the same purchase is listed (by the purchase,
  // the store's listener, the next launch). So a payment approved later or
  // a purchase the app was closed during arrives by itself, and history
  // from before 1.2 or before a reinstall never does.

  /// Each pack's purchases in the latest history, counted as the ledger
  /// does ([_ledgerCounts]); granted once the saved game is restored.
  final Map<String, int> _packsListed = {};

  /// Purchases waiting for the history to list them ([_packSeen]).
  final List<VoidCallback> _historyWaiters = [];

  int _recoveredPacks = 0;

  /// Packs the history delivered while no purchase of them ran here: a
  /// payment approved later (Ask to Buy, a slow card), a purchase the app
  /// was closed during. Home tells the player once ([takeRecoveredPacks]).
  int get recoveredPacks => _recoveredPacks;

  /// Returns [recoveredPacks] and starts counting from 0 again: the caller
  /// tells the player.
  int takeRecoveredPacks() {
    final n = _recoveredPacks;
    _recoveredPacks = 0;
    return n;
  }

  /// How long a bought pack may take to show up in the history before it is
  /// asked for again ([AppInfo.packHistoryWait]); a test shortens it.
  @visibleForTesting
  Duration packHistoryWait = AppInfo.packHistoryWait;

  /// The store's history ([PurchaseService.packHistory]): what it lists
  /// beyond what was granted is granted, like every pack once the saved game
  /// is back ([_whenGamesRestored]).
  void _onPackHistory(List<PackRecord> history) {
    final counts = _ledgerCounts(history);
    // A history that comes while a pack is being bought brings that purchase
    // (asked now: the grant may wait for the saved game, the purchase not).
    final buying = _purchasing;
    _packsListed
      ..clear()
      ..addAll(counts);
    _whenGamesRestored(() => _settlePacks(counts, buying: buying));
    for (final waiter in List.of(_historyWaiters)) {
      waiter();
    }
  }

  /// Purchases of each pack in [history] dated from the ledger's start (less
  /// [AppInfo.packLedgerGrace]) on.
  Map<String, int> _ledgerCounts(List<PackRecord> history) {
    final from = (profile.packLedgerSince ?? clock().toUtc()).subtract(AppInfo.packLedgerGrace);
    final counts = <String, int>{};
    for (final r in history) {
      if (AppInfo.packEach(r.productId) == null || r.purchasedAt.isBefore(from)) continue;
      counts[r.productId] = (counts[r.productId] ?? 0) + 1;
    }
    return counts;
  }

  /// Grants what [counts] holds beyond [PlayerProfile.packsGranted], and
  /// saves the ledger with the power-ups. A shorter history (a refund) takes
  /// nothing back: the count is never lowered. Every pack granted is
  /// [recoveredPacks] but one of [buying], which its purchase announces.
  void _settlePacks(Map<String, int> counts, {String? buying}) {
    var each = 0;
    for (final MapEntry(key: id, value: count) in counts.entries) {
      final owed = count - (profile.packsGranted[id] ?? 0);
      if (owed <= 0) continue;
      profile.packsGranted[id] = count;
      each += AppInfo.packEach(id)! * owed;
      final recovered = id == buying ? owed - 1 : owed;
      if (recovered > 0) {
        _recoveredPacks += recovered;
        services.analytics.log(AnalyticsEvent.packRecovered, {'product': id, 'count': recovered});
      }
    }
    if (each == 0) return;
    _addAllPowerups(each);
    unawaited(saveProfile());
  }

  /// Purchases of pack [id] the ledger knows of: granted, or listed by the
  /// latest history and granted once the saved game is restored.
  int _packsKnown(String id) {
    final listed = _packsListed[id] ?? 0;
    final granted = profile.packsGranted[id] ?? 0;
    return listed > granted ? listed : granted;
  }

  /// Pack [id] was bought ([buy]); [before] is what the ledger knew of it as
  /// the purchase began. It comes in the history the purchase brings. A
  /// store slow to list it gets [packHistoryWait] and is asked once more;
  /// should its history still not list it (one that leaves consumables out),
  /// the pack is granted here, once, and counted as granted: when the
  /// history catches up, it owes nothing. So is one the history lists but
  /// the ledger does not owe: a refund left the history shorter than what
  /// was granted.
  Future<void> _receivePack(String id, _PackMark before) async {
    var seen = await _packSeen(id, before, packHistoryWait);
    if (seen == null && !_disposed) {
      try {
        await services.purchases.refreshHistory();
      } on Object catch (e, st) {
        services.crash.record(e, st, reason: 'pack history');
      }
      // What the refresh found comes through the history stream: let it in.
      seen = await _packSeen(id, before, Duration.zero);
    }
    if (_disposed || seen == _PackSeen.owed) return;
    if (seen == null) {
      services.crash.log('pack history missing: $id');
      services.analytics.log(AnalyticsEvent.packHistoryMissing, {'product': id});
    }
    _whenGamesRestored(() {
      profile.packsGranted[id] = (profile.packsGranted[id] ?? 0) + 1;
      _addAllPowerups(AppInfo.packEach(id)!);
      unawaited(saveProfile());
    });
  }

  /// How a history after [before] shows pack [id]'s purchase, as soon as one
  /// does: owed (the ledger grants it), or listed but [_PackSeen.unowed];
  /// null if none did within [wait] (zero still lets in a history already
  /// on its way). Decided as the history comes, as its grant is.
  Future<_PackSeen?> _packSeen(String id, _PackMark before, Duration wait) async {
    _PackSeen? seen() => _packsKnown(id) > before.known
        ? _PackSeen.owed
        : (_packsListed[id] ?? 0) > before.listed
        ? _PackSeen.unowed
        : null;
    final now = seen();
    if (now != null) return now;
    final done = Completer<_PackSeen?>();
    void check() {
      final s = seen();
      if (s != null && !done.isCompleted) done.complete(s);
    }

    _historyWaiters.add(check);
    final timer = Timer(wait, () {
      if (!done.isCompleted) done.complete(null);
    });
    try {
      return await done.future;
    } finally {
      timer.cancel();
      _historyWaiters.remove(check);
    }
  }

  void _addAllPowerups(int n) => _inventory(() {
    for (final t in PowerupType.values) {
      profile.powerups[t] = (profile.powerups[t] ?? 0) + n;
    }
  });

  void addPowerup(PowerupType t, [int n = 1]) {
    _inventory(() => profile.powerups[t] = (profile.powerups[t] ?? 0) + n);
    unawaited(saveProfile());
  }

  /// Runs [change], which may add powerups to the profile, then records
  /// whatever it added in the classic game in progress. That game owns the
  /// counts while it runs ([saveGame] copies them back after every move), so
  /// without this a reward or purchase would vanish on the next move. Until
  /// init has restored the saved game they are held for it instead. Either
  /// way [inventoryVersion] tells an open game screen.
  T _inventory<T>(T Function() change) {
    final before = Map.of(profile.powerups);
    final out = change();
    final added = {
      for (final t in PowerupType.values)
        if ((profile.powerups[t] ?? 0) > (before[t] ?? 0)) t: (profile.powerups[t] ?? 0) - (before[t] ?? 0),
    };
    if (added.isEmpty) return out;
    if (_gamesRestored) {
      _grantRunningGame(added);
    } else {
      added.forEach((t, n) => _heldForSavedGame[t] = (_heldForSavedGame[t] ?? 0) + n);
    }
    if (!_disposed) inventoryVersion.value++;
    return out;
  }

  /// Records [added] in the classic game in progress, if there is one.
  void _grantRunningGame(Map<PowerupType, int> added) {
    final running = savedClassic;
    final e = running == null ? null : _engines[running.language];
    if (running == null || running.isOver || e == null) return;
    final next = e.apply(running, GrantAction(added)).state;
    savedClassic = next;
    unawaited(services.games.saveClassic(next));
  }

  /// XP earned outside a game result (rewarded "2x XP", gifts). Returns the
  /// level-ups it caused.
  List<LevelUpReward> grantBonusXp(int xp) {
    final ups = _inventory(() => Progression.addXp(profile, xp));
    for (final l in ups) {
      services.analytics.log(AnalyticsEvent.levelUp, {'level': l.level});
    }
    unawaited(saveProfile());
    return ups;
  }

  // ------------------------------------------------------ rewarded extras

  /// Whether rewarded offers (Devam Et, 2× XP, the gift double, streak
  /// repair, the Shop's free power-up) are shown at all: always for Premium
  /// owners, who get them without an ad, otherwise only where ads exist and
  /// consent allowed them. A hidden offer is never a failing button.
  bool get rewardOffersVisible => profile.adsRemoved || (services.ads.supported && _adsAllowed);

  /// True while a rewarded ad is loaded; reward badges show a spinner while
  /// it is false (karar 34).
  ValueListenable<bool> get rewardedReady => services.ads.rewardedReady;

  /// The daily streak that was just lost and can still be repaired, or 0.
  int get repairableStreak => profileLoaded ? profile.streak.repairable(today) : 0;

  /// Rewarded "seri kurtarma": brings a just-broken daily streak back so
  /// today's puzzle continues it. Null when there is nothing to repair;
  /// otherwise the streak comes back only when the outcome is rewarded.
  /// [stillWanted]: see [AdsService.showRewarded].
  Future<RewardOutcome?> repairStreak({bool Function()? stillWanted}) async {
    if (repairableStreak == 0) return null;
    final outcome = await watchRewarded(RewardPlacement.streakRepair, stillWanted: stillWanted);
    if (outcome != RewardOutcome.rewarded) return outcome;
    profile.streak = profile.streak.repair(today);
    services.analytics.log(AnalyticsEvent.streakRepaired, {'streak': profile.streak.current});
    await saveProfile();
    _replanReminder(); // the streak is at risk again, not lost
    return outcome;
  }

  bool get dailyGiftAvailable => profileLoaded && profile.giftDay != today.toString();

  /// Today's gift: a powerup of a different kind each day.
  PowerupType get dailyGiftType => PowerupType.values[today.dayIndex % PowerupType.values.length];

  /// How many of [dailyGiftType] today's box holds: [PremiumPerks.dailyGift]
  /// for Premium owners, one for everyone else.
  int get dailyGiftCount => profile.adsRemoved ? PremiumPerks.dailyGift : 1;

  /// Opens today's gift (free, once per Istanbul day): [dailyGiftCount] of
  /// [dailyGiftType]. Returns the type, or null when it was already taken.
  PowerupType? openDailyGift() {
    if (!dailyGiftAvailable) return null;
    final t = dailyGiftType;
    final n = dailyGiftCount;
    profile.giftDay = today.toString();
    services.analytics.log(AnalyticsEvent.dailyGift, {'type': t.name, 'count': n});
    addPowerup(t, n);
    _replanReminder();
    return t;
  }

  /// Rewarded: one more of today's gift, granted only when the outcome is
  /// rewarded. Offered to free players only: an owner's box holds two
  /// already ([dailyGiftCount]). [stillWanted]: see [AdsService.showRewarded].
  Future<RewardOutcome> doubleDailyGift(PowerupType t, {bool Function()? stillWanted}) async {
    final outcome = await watchRewarded(RewardPlacement.dailyGift, stillWanted: stillWanted);
    if (outcome == RewardOutcome.rewarded) addPowerup(t);
    return outcome;
  }

  /// [AdConfig.rewardedInGame]; a test may turn it off.
  @visibleForTesting
  bool rewardedInGame = AdConfig.rewardedInGame;

  /// A [claimFreePowerup] call is running.
  bool _claimingFree = false;

  /// Free power-ups left today, out of [AdConfig.freePowerupsPerDay]. The
  /// Shop row and the in-game refill share them, for free players and
  /// Premium owners alike; the budget is whole again each Istanbul day.
  int get freePowerupsLeft {
    if (profile.freePowerupDay != today.toString()) return AdConfig.freePowerupsPerDay;
    final left = AdConfig.freePowerupsPerDay - profile.freePowerupsUsed;
    return left > 0 ? left : 0;
  }

  /// What a free power-up gives when no type is asked for: the kind the
  /// player has fewest of, ties in enum order (Yenile, Joker, Çekiç). A row
  /// reads it to name the reward before the tap.
  PowerupType get scarcestPowerup {
    int n(PowerupType t) => profile.powerups[t] ?? 0;
    return PowerupType.values.reduce((a, b) => n(a) <= n(b) ? a : b);
  }

  /// Whether a free power-up can be had now: rewarded offers are shown
  /// ([rewardOffersVisible]), today's budget is not spent, and [inGame]
  /// (inside a running game) also needs [AdConfig.rewardedInGame] for a
  /// free player's ad; Premium owners need no ad.
  bool freePowerupOffered({bool inGame = false}) =>
      rewardOffersVisible && freePowerupsLeft > 0 && (!inGame || profile.adsRemoved || rewardedInGame);

  /// One of today's free power-ups: an opt-in rewarded ad for a free player,
  /// at once for Premium owners. Only a rewarded outcome grants [type]
  /// (default [scarcestPowerup], read before the ad), uses one of today's
  /// [freePowerupsLeft] and reaches a running game at once. Null, with no ad
  /// asked for, when [freePowerupOffered] says no or another claim is still
  /// running. [stillWanted]: see [AdsService.showRewarded].
  Future<RewardOutcome?> claimFreePowerup({
    PowerupType? type,
    bool inGame = false,
    bool Function()? stillWanted,
  }) async {
    if (_claimingFree || !freePowerupOffered(inGame: inGame)) return null;
    final t = type ?? scarcestPowerup;
    _claimingFree = true;
    final outcome = await watchRewarded(
      RewardPlacement.earnPowerup,
      stillWanted: stillWanted,
    ).whenComplete(() => _claimingFree = false);
    if (outcome != RewardOutcome.rewarded) return outcome;
    // Counted on the day it is granted, should the day turn during the ad.
    final day = today.toString();
    profile.freePowerupsUsed = (profile.freePowerupDay == day ? profile.freePowerupsUsed : 0) + 1;
    profile.freePowerupDay = day;
    _inventory(() => profile.powerups[t] = (profile.powerups[t] ?? 0) + 1);
    services.analytics.log(AnalyticsEvent.freePowerup, {'type': t.name, 'inGame': inGame});
    await saveProfile();
    return outcome;
  }

  /// One opt-in rewarded ad for [placement]; Premium owners get
  /// [RewardOutcome.rewarded] at once, with no ad. The caller grants the
  /// reward only on rewarded, stays silent on closedEarly, and on
  /// unavailable says rewardNotReady if the player is still there.
  /// [stillWanted]: see [AdsService.showRewarded].
  Future<RewardOutcome> watchRewarded(RewardPlacement placement, {bool Function()? stillWanted}) async {
    if (profile.adsRemoved) return RewardOutcome.rewarded;
    final where = {'placement': placement.name};
    // Consent comes before any ad; a player not asked yet is asked now. No
    // ad is requested where it does not allow them. (Once answered, not
    // awaited again: the tap goes straight to the ad.)
    if (!_adsAsked) await ensureAds();
    if (!_adsAllowed) {
      services.analytics.log(AnalyticsEvent.adUnavailable, where);
      return RewardOutcome.unavailable;
    }
    final outcome = await services.ads.showRewarded(placement, stillWanted: stillWanted);
    // 'ad_shown' only when an ad really opened.
    if (outcome == RewardOutcome.unavailable) {
      services.analytics.log(AnalyticsEvent.adUnavailable, where);
    } else {
      services.analytics.log(AnalyticsEvent.adShown, {'type': 'rewarded', ...where});
    }
    if (outcome == RewardOutcome.rewarded) services.analytics.log(AnalyticsEvent.adRewarded, where);
    return outcome;
  }

  // --------------------------------------------------------------- games

  /// Starts a classic game. Inventory powerups are moved into the game.
  GameState newClassicGame() {
    final e = engine!;
    final seed = Rng.mix(clock().microsecondsSinceEpoch & 0x7FFFFFFF, profile.totalGames);
    final s = e.newGame(seed: seed, mode: GameMode.classic, startedAt: clock(), powerups: Map.of(profile.powerups));
    savedClassic = s;
    services.analytics.log(AnalyticsEvent.gameStart, {'mode': 'classic', 'lang': wordLanguage.code});
    unawaited(services.games.saveClassic(s));
    unawaited(ensureAds()); // in case the tutorial never asked
    return s;
  }

  Future<GameState> dailyGame() async {
    unawaited(ensureAds()); // in case the tutorial never asked
    final e = engine!;
    final language = wordLanguage.code;
    final d = today;
    final saved = await services.games.loadDaily(d, language);
    if (saved != null) return e.revalidate(saved);
    final s = e.newGame(
      seed: Rng.dailySeedFor(d.year, d.month, d.day, language),
      mode: GameMode.daily,
      startedAt: clock(),
    );
    services.analytics.log(AnalyticsEvent.gameStart, {'mode': 'daily', 'lang': language});
    await services.games.saveDaily(d, s);
    return s;
  }

  bool get dailyDoneToday => profile.dailyFor(today, wordLanguage.code) != null;

  /// Persists an in-progress game and syncs the classic powerup inventory.
  /// A game that Devam Et brought back is saved with what the profile gained
  /// meanwhile: the state saved may then be [s] plus a grant, which the game
  /// screen takes over at once (GameController.adoptGrants).
  Future<void> saveGame(GameState s, DayKey? dailyDay) async {
    var game = s;
    if (game.mode == GameMode.classic) {
      if (savedClassic == null && !game.isOver && game.actions.lastOrNull is ContinueAction) {
        game = _withProfileSurplus(game);
      }
      savedClassic = game.isOver ? null : game;
      for (final t in PowerupType.values) {
        profile.powerups[t] = game.powerup(t);
      }
      unawaited(services.profiles.saveProfile(profile));
    }
    await services.games.save(game, dailyDay);
  }

  /// [s] with a grant of whatever the profile holds beyond it. While a game
  /// sits on its game-over sheet none is running, so a power-up granted then
  /// (a 2× XP level-up reward, a purchase approved late) reaches only the
  /// profile, which had the game's counts; Devam Et must not undo it.
  GameState _withProfileSurplus(GameState s) {
    final e = _engines[s.language];
    final extra = {
      for (final t in PowerupType.values)
        if ((profile.powerups[t] ?? 0) > s.powerup(t)) t: (profile.powerups[t] ?? 0) - s.powerup(t),
    };
    return e == null || extra.isEmpty ? s : e.apply(s, GrantAction(extra)).state;
  }

  /// Missions progress after each action.
  ({List<Mission> missions, WeeklyGoal? weekly, List<LevelUpReward> levelUps}) recordMove(MoveSummary m) {
    final r = _inventory(() => Progression.applyMove(profile, m, today));
    for (final mission in r.missions) {
      services.analytics.log(AnalyticsEvent.missionCompleted, {'id': mission.type.name, 'tier': mission.tier.name});
    }
    for (final l in r.levelUps) {
      services.analytics.log(AnalyticsEvent.levelUp, {'level': l.level});
    }
    if (r.weekly != null) {
      services.analytics.log(AnalyticsEvent.missionCompleted, {'id': r.weekly!.mission.type.name, 'tier': 'weekly'});
    }
    if (r.missions.isNotEmpty || r.weekly != null || r.levelUps.isNotEmpty) unawaited(saveProfile());
    return r;
  }

  /// Replays a finished game to build its summary (exact, also for games
  /// resumed from storage).
  GameSummary summarize(GameState s) {
    final e = _engines[s.language]!;
    var st = e.newGame(seed: s.seed, mode: s.mode, startedAt: s.startedAt, powerups: s.initialPowerups);
    final words = <WordResult>[];
    var usedPowerups = false;
    var clears = 0;
    for (final a in s.actions) {
      final r = e.apply(st, a);
      final m = MoveSummary.fromEvents(a, r.events, language: s.language);
      words.addAll(m.words);
      if (m.powerup != null) usedPowerups = true;
      if (m.clearedBoard) clears++;
      st = r.state;
    }
    var duration = clock().difference(s.startedAt);
    if (duration.isNegative || duration > const Duration(hours: 3)) duration = Duration.zero;
    return GameSummary(
      language: s.language,
      mode: s.mode,
      score: s.score,
      moves: s.actions.whereType<PlaceAction>().length,
      duration: duration,
      words: words,
      usedPowerups: usedPowerups,
      bestStreak: s.bestStreak,
      boardClears: clears,
      continued: s.continueUsed,
    );
  }

  /// What [recordGameEnd] would award, without changing anything.
  GameEndResult previewGameEnd(GameState s) {
    final p = PlayerProfile.fromJson(profile.toJson());
    final w = Wordbook.fromJson(wordbookFor(s.language).toJson());
    return Progression.applyGameEnd(p, w, summarize(s), today);
  }

  Future<GameEndResult> recordGameEnd(GameState s) async {
    final g = summarize(s);
    // A classic game may be paused while the daily puzzle pays out rewards.
    final book = wordbookFor(s.language);
    final r = _inventory(() => Progression.applyGameEnd(profile, book, g, today));
    services.analytics.log(AnalyticsEvent.gameOver, {
      'mode': g.mode.name,
      'lang': g.language,
      'score': g.score,
      'moves': g.moves,
      'duration': g.duration.inSeconds,
      'words': g.wordCount,
      'longest': g.longestLength,
    });
    if (r.dailyResult != null) {
      services.analytics.log(AnalyticsEvent.dailyCompleted, {'score': g.score, 'streak': profile.streak.current});
    }
    for (final reward in r.rewards) {
      if (reward is LevelUpReward) services.analytics.log(AnalyticsEvent.levelUp, {'level': reward.level});
    }
    if (s.mode == GameMode.classic) {
      savedClassic = null;
      await services.games.clearClassic();
    }
    await services.profiles.saveWordbook(book, s.language);
    await saveProfile();
    // Today's puzzle is solved: no "streak at risk" this evening.
    if (r.dailyResult != null) _replanReminder();
    return r;
  }

  // ------------------------------------------------------- notifications

  /// Starts the reminders. A player who blocked 1.1's reminders in the system
  /// settings had them on here: 1.2's new channel would bring them back, so
  /// they are turned off, as the player wanted.
  Future<void> _startNotifications() async {
    try {
      final blocked = await services.notifications.init();
      if (!blocked || _disposed || !settings.notifications) return;
      await updateSettings(settings.copyWith(notifications: false));
      await services.notifications.cancelAll();
    } on Object catch (e, st) {
      services.crash.record(e, st, reason: 'notifications init');
    }
  }

  Future<bool> enableNotifications(ReminderTexts texts) async {
    profile.notificationAsked = true;
    unawaited(saveProfile());
    final granted = await services.notifications.requestPermission();
    await updateSettings(settings.copyWith(notifications: granted), key: 'notifications');
    if (granted) await rescheduleReminder(texts);
    return granted;
  }

  /// The texts of the reminder planned last ([rescheduleReminder]), so the
  /// model can plan it again by itself when what it says changes.
  ReminderTexts? _reminderTexts;

  /// Plans the reminder again with the last texts, if one was ever planned:
  /// after today's daily, a streak repair, the gift.
  void _replanReminder() {
    final t = _reminderTexts;
    if (t != null && !_disposed) unawaited(rescheduleReminder(t));
  }

  /// At most one reminder pending (spec 8), on the device's clock
  /// ([ReminderTimes]): "streak at risk" this evening if the streak, shared
  /// by every word language, would break without today's puzzle, otherwise
  /// "new puzzle" the morning after it changes. Planned again whenever that
  /// changes, so a puzzle solved in the morning never gets the evening
  /// alarm.
  Future<void> rescheduleReminder(ReminderTexts t) async {
    _reminderTexts = t;
    if (!settings.notifications) {
      await services.notifications.cancelAll();
      return;
    }
    final now = clock().toUtc();
    final d = today;
    final evening = ReminderTimes.evening(now, d);
    if (profile.streak.atRisk(d) && evening != null && evening.isAfter(now)) {
      await services.notifications.scheduleOnce(
        atUtc: evening,
        title: t.streakTitle,
        body: t.streakBody(profile.streak.displayed(d)),
        channelName: t.channelName,
        channelDescription: t.channelDescription,
      );
    } else {
      await services.notifications.scheduleOnce(
        atUtc: ReminderTimes.morning(d),
        title: t.dailyTitle,
        body: t.dailyBody,
        channelName: t.channelName,
        channelDescription: t.channelDescription,
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _purchaseSub?.cancel();
    _historySub?.cancel();
    _historyWaiters.clear();
    services.audio.dispose();
    inventoryVersion.dispose();
    super.dispose();
  }
}

/// Lets widgets reach the [AppModel].
class AppScope extends InheritedNotifier<AppModel> {
  const AppScope({super.key, required AppModel model, required super.child}) : super(notifier: model);

  static AppModel of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppModel read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
