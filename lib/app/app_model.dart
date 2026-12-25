import 'dart:async';
import 'dart:math';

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
    // Pack purchases started here long ago and never ended are given up
    // (saved below, before the store starts).
    final started = clock().toUtc();
    profile.packAttempts.removeWhere((a) => started.difference(a.startedAt) > AppInfo.packAttemptLifetime);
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
  /// starts and before a rewarded ad. Premium owners see no ads: they are
  /// never asked, and no ad SDK starts for them. After a refund nobody is
  /// asked until Home is in front ([homeInFront]) or the next launch.
  Future<void> ensureAds() {
    if (profile.adsRemoved || _consentAfterRefund) return Future<void>.value();
    return _adsInit ??= _initAds();
  }

  Future<void> _initAds() async {
    try {
      final allowed = await services.consent.gather();
      if (!allowed) return;
      // Premium came while the form was up: no ad SDK for an owner. A
      // refund later asks again ([_revokePremium]).
      if (profile.adsRemoved) {
        _adsInit = null;
        return;
      }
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

  /// Premium was refunded before consent was asked this launch: the form
  /// and the tracking prompt wait for Home ([homeInFront]), never over a
  /// game or a sheet.
  bool _consentAfterRefund = false;

  /// Home is the screen in front. After a Premium refund, consent is asked
  /// now, as it would be at launch (only once the tutorial is done, which
  /// asks itself otherwise).
  void homeInFront() {
    if (!_consentAfterRefund || _disposed) return;
    _consentAfterRefund = false;
    if (profile.tutorialDone) unawaited(ensureAds());
  }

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
        await _writeClassic(null, profileFirst: false); // a language this version cannot play
      } else {
        final e = await _ensureLanguage(savedLanguage);
        if (saved.isOver) {
          recoveredResult = await recordGameEnd(saved);
          await _writeClassic(null, profileFirst: false);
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
  /// to restore. Power-ups given before that (the gift, the Shop and the
  /// store work while the dictionaries load) go to the profile alone, which
  /// is saved with them; the saved game gets them once it is back
  /// ([_onGamesRestored]).
  bool _gamesRestored = false;

  /// Grants that arrived before that, in order ([_whenGamesRestored]).
  final List<void Function()> _queuedGrants = [];

  /// Runs [grant] once the saved classic game is restored, or at once when
  /// it already is: Premium's welcome gift, said by whoever is on screen
  /// then. Flags such as Premium do not wait.
  void _whenGamesRestored(void Function() grant) {
    if (_gamesRestored) {
      grant();
    } else {
      _queuedGrants.add(grant);
    }
  }

  /// The saved classic game is back, or there is none. What the profile
  /// holds beyond it goes in: power-ups given while it was away, this launch
  /// or one closed before the game was saved with them (the profile is saved
  /// first, [_writeClassic]). Then the queued grants, in the order they came.
  void _onGamesRestored() {
    final running = savedClassic;
    if (running != null) {
      final extra = _surplusOver(running);
      if (extra.isNotEmpty) _grantRunningGame(extra);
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
  /// returns (its grant from the store changes nothing more). A pack is
  /// granted once it is purchased, or later, when the store's history lists
  /// it, if it was left pending or the app was closed during it (the pack
  /// ledger: [_startAttempt], [_endAttempt], [_onPackHistory]). Logged with
  /// [entry], the place the offer was opened from ('store', ...) and how it
  /// ended. While another purchase runs nothing is asked of the store:
  /// cancelled.
  Future<PurchaseOutcome> buy(String id, {required String entry}) async {
    if (_purchasing != null) return PurchaseOutcome.cancelled;
    _purchasing = id;
    if (!_disposed) notifyListeners();
    var outcome = PurchaseOutcome.failed;
    PackAttempt? attempt;
    var asked = false;
    try {
      if (AppInfo.packEach(id) != null) attempt = await _startAttempt(id);
      asked = true;
      final result = await services.purchases.buy(id);
      outcome = result.outcome;
      // Premium is purchased only with its entitlement active: on at once,
      // so whoever says how the purchase went finds its perks in place.
      if (outcome == PurchaseOutcome.purchased && id == AppInfo.productRemoveAds) _onPremium();
      if (attempt != null) _endAttempt(attempt, outcome, result.transactionId);
    } on Object catch (e, st) {
      services.crash.record(e, st, reason: 'purchase $id');
      // Not saved, so the store was never asked: nothing to wait for.
      if (attempt != null && !asked) profile.packAttempts.remove(attempt);
    } finally {
      _purchasing = null;
      _buying = null;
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
    // No more ads are fetched or retried for an owner.
    services.ads.suspend();
    if (_unlockPremium()) unawaited(saveProfile());
  }

  /// Turns Premium's perks on: no ads, the Royal theme and, unless given
  /// before, the welcome gift, which waits for the saved game
  /// ([_whenGamesRestored]). Returns whether the profile changed.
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
    // Ads are back: they load again where consent allowed them this launch.
    // If nobody was asked yet, the form waits for Home ([homeInFront]): a
    // refund may arrive mid-game.
    services.ads.resume();
    if (_adsInit == null) _consentAfterRefund = true;
  }

  // ---------------------------------------------------------- pack ledger
  //
  // A paid pack is never lost and never granted twice, and this install
  // grants only packs it set out to buy (karar 35). Before the store's sheet
  // opens, [buy] saves an open attempt ([PlayerProfile.packAttempts]). A
  // purchase that ends here is granted at once and closes it; a cancel
  // closes it with nothing; a pending, failed or interrupted one stays open
  // ([AppInfo.packAttemptLifetime]). Each purchase in the store's history is
  // dealt with once, by its transaction id ([PlayerProfile.packsSeen]): an
  // open attempt for that pack takes it and is granted (one purchase per
  // attempt); with none open it is only marked as seen. So a payment
  // approved later or a purchase the app was closed during arrives by
  // itself, purchases from 1.1, another device or a restored account are
  // never granted here, and a refund that shortens the history owes
  // nothing. No date is compared with the device's clock.

  /// The attempt of the purchase running now ([buy]), once saved.
  PackAttempt? _buying;

  final _attemptIds = Random();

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

  /// Opens and saves the attempt of buying pack [productId], before the
  /// store is asked: a purchase the app is closed during is still known at
  /// the next launch as one this install started.
  Future<PackAttempt> _startAttempt(String productId) async {
    final now = clock().toUtc();
    final attempt = PackAttempt(
      id: '${now.microsecondsSinceEpoch.toRadixString(36)}-${_attemptIds.nextInt(1 << 32).toRadixString(36)}',
      productId: productId,
      startedAt: now,
    );
    profile.packAttempts.add(attempt);
    _buying = attempt;
    await services.profiles.saveProfile(profile);
    return attempt;
  }

  /// The purchase of [attempt] ended here with [outcome]. Purchased: the pack
  /// is granted now, unless the history this very purchase brought has
  /// granted it already ([_onPackHistory]), and the store's [transactionId]
  /// is marked as seen, should the history list the purchase under it.
  /// Cancelled: nothing was bought. Pending or failed (the store may still
  /// charge it): left open for the history.
  void _endAttempt(PackAttempt attempt, PurchaseOutcome outcome, String? transactionId) {
    if (_disposed) return;
    switch (outcome) {
      case PurchaseOutcome.purchased:
        if (transactionId != null) profile.packsSeen.add(transactionId);
        // The ledger first, so the save the grant makes holds it too.
        if (profile.packAttempts.remove(attempt)) _addAllPowerups(AppInfo.packEach(attempt.productId)!);
        unawaited(saveProfile());
      case PurchaseOutcome.cancelled:
        if (profile.packAttempts.remove(attempt)) unawaited(saveProfile());
      case PurchaseOutcome.pending || PurchaseOutcome.failed:
        break;
    }
  }

  /// The store's history ([PurchaseService.packHistory]): each purchase not
  /// seen before is taken by an open attempt for its pack and granted, or
  /// only marked as seen. Granted to the profile at once, saved with the
  /// ledger, and into the saved game as soon as it is back.
  void _onPackHistory(List<PackRecord> history) {
    if (_disposed) return;
    var each = 0;
    var changed = false;
    final recovered = <String, int>{};
    for (final r in history) {
      final n = AppInfo.packEach(r.productId);
      if (n == null || !profile.packsSeen.add(r.transactionId)) continue;
      changed = true;
      final attempt = _openAttempt(r.productId);
      if (attempt == null) continue; // not bought here: seen, never granted
      profile.packAttempts.remove(attempt);
      each += n;
      // The purchase running now says so itself; any other was waiting.
      if (!identical(attempt, _buying)) recovered.update(r.productId, (c) => c + 1, ifAbsent: () => 1);
    }
    if (!changed) return;
    for (final MapEntry(key: id, value: count) in recovered.entries) {
      _recoveredPacks += count;
      services.analytics.log(AnalyticsEvent.packRecovered, {'product': id, 'count': count});
    }
    // The ledger first, so the save the grant makes holds it too.
    if (each > 0) _addAllPowerups(each);
    unawaited(saveProfile());
  }

  /// The open attempt a new purchase of [productId] in the history belongs
  /// to: the one being bought now, else the oldest.
  PackAttempt? _openAttempt(String productId) {
    PackAttempt? oldest;
    for (final a in profile.packAttempts) {
      if (a.productId != productId) continue;
      if (identical(a, _buying)) return a;
      oldest ??= a;
    }
    return oldest;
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
  /// init has restored the saved game they stay in the profile, and the
  /// restore hands them over ([_onGamesRestored]). Either way
  /// [inventoryVersion] tells an open game screen.
  T _inventory<T>(T Function() change) {
    final before = Map.of(profile.powerups);
    final out = change();
    final added = {
      for (final t in PowerupType.values)
        if ((profile.powerups[t] ?? 0) > (before[t] ?? 0)) t: (profile.powerups[t] ?? 0) - (before[t] ?? 0),
    };
    if (added.isEmpty) return out;
    if (_gamesRestored) _grantRunningGame(added);
    if (!_disposed) inventoryVersion.value++;
    return out;
  }

  /// Records [added] in the classic game in progress, if there is one, and
  /// saves the profile, then that game ([_writeClassic]).
  void _grantRunningGame(Map<PowerupType, int> added) {
    final running = savedClassic;
    final e = running == null ? null : _engines[running.language];
    if (running == null || running.isOver || e == null) return;
    final next = e.apply(running, GrantAction(added)).state;
    savedClassic = next;
    unawaited(_writeClassic(next));
  }

  /// The last write of the classic game still running, if any.
  Future<void>? _classicWrites;

  /// Saves [game] as the classic game (null clears it), after every write of
  /// it asked for before. With [profileFirst], the profile as it is now is
  /// saved first, and the game only once that has landed. The profile holds
  /// the pack ledger and the power-up counts, so an app closed between the
  /// two leaves a profile ahead of the saved game, whose surplus the next
  /// restore hands to the game ([_onGamesRestored]): never a game ahead of a
  /// ledger that would grant the same pack again, or of counts that would
  /// give back a power-up just used.
  Future<void> _writeClassic(GameState? game, {bool profileFirst = true}) {
    final profileSaved = profileFirst ? (services.profiles.saveProfile(profile)..ignore()) : null;
    final before = _classicWrites;
    Future<void> write() async {
      // Waits only while a write runs, so an idle model starts at once.
      if (before != null) await before;
      await profileSaved;
      await (game == null ? services.games.clearClassic() : services.games.saveClassic(game));
    }

    final written = write();
    late final Future<void> settled;
    settled = written.then(
      (_) {
        if (identical(_classicWrites, settled)) _classicWrites = null;
      },
      onError: (Object _) {
        if (identical(_classicWrites, settled)) _classicWrites = null;
      },
    );
    _classicWrites = settled;
    return written;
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
    unawaited(_writeClassic(s, profileFirst: false));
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

  /// Persists an in-progress game and syncs the classic powerup inventory:
  /// the profile is saved first, then the game ([_writeClassic]). A game that
  /// Devam Et brought back is saved with what the profile gained meanwhile:
  /// the state saved may then be [s] plus a grant, which the game screen
  /// takes over at once (GameController.adoptGrants).
  Future<void> saveGame(GameState s, DayKey? dailyDay) async {
    var game = s;
    if (game.mode != GameMode.classic) return services.games.save(game, dailyDay);
    if (savedClassic == null && !game.isOver && game.actions.lastOrNull is ContinueAction) {
      game = _withProfileSurplus(game);
    }
    savedClassic = game.isOver ? null : game;
    for (final t in PowerupType.values) {
      profile.powerups[t] = game.powerup(t);
    }
    await _writeClassic(game);
  }

  /// [s] with a grant of whatever the profile holds beyond it. While a game
  /// sits on its game-over sheet none is running, so a power-up granted then
  /// (a 2× XP level-up reward, a purchase approved late) reaches only the
  /// profile, which had the game's counts; Devam Et must not undo it.
  GameState _withProfileSurplus(GameState s) {
    final e = _engines[s.language];
    final extra = _surplusOver(s);
    return e == null || extra.isEmpty ? s : e.apply(s, GrantAction(extra)).state;
  }

  /// What the profile holds of each power-up beyond the game [s].
  Map<PowerupType, int> _surplusOver(GameState s) => {
    for (final t in PowerupType.values)
      if ((profile.powerups[t] ?? 0) > s.powerup(t)) t: (profile.powerups[t] ?? 0) - s.powerup(t),
  };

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
      // Cleared before the rewards are saved: closed in between, the game is
      // lost, never recorded twice.
      await _writeClassic(null, profileFirst: false);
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
