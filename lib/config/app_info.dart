/// App identity and product configuration.
abstract final class AppInfo {
  /// Build-time switch: `--dart-define=TEST_TOOLS=true` adds a "Test araçları"
  /// section to Settings (unlock every look, replay celebrations). Never set
  /// for store builds.
  static const bool testTools = bool.fromEnvironment('TEST_TOOLS');

  /// Chosen 2026-11-13 (karar 1), renamed to "Harf Kombo" 2026-11-21 (karar: ad
  /// iki mağazada da benzersiz). Hosted pages keep the owlidea.github.io/harftas
  /// URL, which the stores already link to. Native labels: AndroidManifest
  /// `android:label`, iOS `CFBundleDisplayName`, web index.html/manifest.
  static const String displayName = 'Harf Kombo';

  /// Logo placeholder lines (tile rows) until the SVG logo is delivered.
  static const List<String> logoLines = ['HARF', 'KOMBO'];

  /// Store / landing page shown in share texts. Set SHARE_URL in
  /// config/prod.json (docs/yayin_rehberi.md).
  static const String shareUrl = String.fromEnvironment('SHARE_URL', defaultValue: 'https://owlidea.github.io/harftas/');

  /// Hosted privacy policy (web/gizlilik.html once the web build is deployed).
  static const String privacyUrl = String.fromEnvironment(
    'PRIVACY_URL',
    defaultValue: 'https://owlidea.github.io/harftas/gizlilik.html',
  );
  static const String supportEmail = String.fromEnvironment('SUPPORT_EMAIL', defaultValue: 'support@owlidea.com');
  static const String version = '1.2.0';

  // In-app purchase product ids (create the same ids in App Store Connect /
  // Play Console).
  static const String productRemoveAds = 'remove_ads';
  static const String productPowerupsSmall = 'powerups_small';
  static const String productPowerupsLarge = 'powerups_large';

  /// Powerups granted per pack (each of the three types).
  static const int powerupsSmallAmount = 3;
  static const int powerupsLargeAmount = 10;

  /// Powerups of each type in pack [productId]; null for a product that is
  /// no pack.
  static int? packEach(String productId) => switch (productId) {
    productPowerupsSmall => powerupsSmallAmount,
    productPowerupsLarge => powerupsLargeAmount,
    _ => null,
  };

  /// How long a bought pack may take to show up in the store's purchase
  /// history before the app asks for the history again and, should it still
  /// be missing, grants the pack itself (AppModel.buy, karar 35).
  static const Duration packHistoryWait = Duration(seconds: 3);

  /// A pack purchase the store dates up to this long before the pack ledger
  /// began still counts: a device clock a little ahead of the store's must
  /// not lose a pack bought right after the first launch (karar 35).
  static const Duration packLedgerGrace = Duration(minutes: 10);
}

/// Harf Kombo Premium: the one-time [AppInfo.productRemoveAds] purchase
/// (entitlement [RevenueCatConfig.premiumEntitlement]). Every rewarded bonus
/// comes at once with no ad, under the same caps; these are its other perks,
/// given by the app. A refund takes Premium and its theme away, never the
/// power-ups already given.
abstract final class PremiumPerks {
  /// The colour-only theme only owners can pick: navy and champagne gold.
  static const String themeId = 'royal';

  /// The welcome gift: this many of each power-up, once per profile, also
  /// for owners from before 1.2.
  static const int welcomeEach = 5;

  /// What the daily gift box holds for owners; one for everyone else.
  static const int dailyGift = 2;
}

/// RevenueCat public SDK keys (Project settings -> API keys). They are meant
/// to ship inside the app; set them in config/prod.json. Empty = store hidden.
abstract final class RevenueCatConfig {
  static const String appleApiKey = String.fromEnvironment('REVENUECAT_APPLE_KEY');
  static const String googleApiKey = String.fromEnvironment('REVENUECAT_GOOGLE_KEY');

  /// Entitlement unlocked by `remove_ads` (create it in the dashboard).
  static const String premiumEntitlement = 'premium';
}

/// Ad configuration. Real AdMob ids come from config/prod.json
/// (`--dart-define-from-file`); without it Google's public TEST ids are used,
/// so a development build can never show live ads by accident.
///
/// One rewarded unit per platform and no other format: an ad only plays
/// after the player taps an optional reward (karar 34).
abstract final class AdConfig {
  static const String androidRewarded = String.fromEnvironment(
    'ADMOB_ANDROID_REWARDED',
    defaultValue: 'ca-app-pub-3940256099942544/5224354917',
  );
  static const String iosRewarded = String.fromEnvironment(
    'ADMOB_IOS_REWARDED',
    defaultValue: 'ca-app-pub-3940256099942544/1712485313',
  );

  /// True while any unit id is still one of Google's test ids.
  static bool get usingTestIds => [androidRewarded, iosRewarded].any((id) => id.startsWith(_testPublisher));
  static const String _testPublisher = 'ca-app-pub-3940256099942544/';

  /// Highest ad content rating requested, set before the SDK starts: 'G'
  /// (general audiences, google_mobile_ads' MaxAdContentRating.g) fits the
  /// 4+ / PEGI 3 store rating (Apple 2.5.18). 'PG' is the fallback should
  /// fill drop too far.
  static const String maxAdContentRating = 'G';

  /// How long a tap on a reward waits for an ad that is still loading
  /// before saying it is not ready yet.
  static const Duration rewardedWait = Duration(seconds: 4);

  /// A loaded ad older than this is replaced: AdMob ads expire after an
  /// hour.
  static const Duration rewardedMaxAge = Duration(minutes: 50);

  /// Free power-ups a day (Istanbul day), for everyone: the Shop row and
  /// the in-game refill share them. Premium owners get theirs at once, with
  /// no ad, under the same cap, so packs and records keep their meaning.
  static const int freePowerupsPerDay = 3;

  /// The free power-up may be taken inside a running classic game as well:
  /// for a free player it is the same opt-in rewarded ad, started only by
  /// the tap, out of the same daily budget (karar 34). False restores "no ad
  /// inside a running game": in a game only Premium owners can take it.
  static const bool rewardedInGame = true;
}
