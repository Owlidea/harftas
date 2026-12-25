import '../core/model/game_state.dart';
import 'calendar.dart';
import 'missions.dart';
import 'streak.dart';

class DailyResult {
  const DailyResult({required this.score, required this.words, required this.longestLength, required this.streakAfter});

  factory DailyResult.fromJson(Map<String, dynamic> j) => DailyResult(
    score: j['score'] as int,
    words: j['words'] as int,
    longestLength: j['longest'] as int,
    streakAfter: j['streak'] as int? ?? 0,
  );

  final int score;
  final int words;
  final int longestLength;
  final int streakAfter;

  Map<String, dynamic> toJson() => {'score': score, 'words': words, 'longest': longestLength, 'streak': streakAfter};
}

/// A pack purchase this install started (AppModel.buy) and has not granted
/// yet: saved before the store's sheet opens, closed by its grant or by a
/// cancel. A pending, failed or interrupted one stays open (for
/// AppInfo.packAttemptLifetime), so its pack still arrives when the store's
/// history lists it. One purchase in the history is granted per attempt;
/// purchases with none (1.1's, another device's, a restored account's) never
/// are (karar 35).
class PackAttempt {
  PackAttempt({required this.id, required this.productId, required DateTime startedAt}) : startedAt = startedAt.toUtc();

  factory PackAttempt.fromJson(Map<String, dynamic> j) => PackAttempt(
    id: j['id'] as String,
    productId: j['product'] as String,
    startedAt: DateTime.parse(j['at'] as String),
  );

  final String id;
  final String productId;

  /// In UTC, on the device's clock: only to let an attempt expire.
  final DateTime startedAt;

  Map<String, dynamic> toJson() => {'id': id, 'product': productId, 'at': startedAt.toIso8601String()};
}

/// Everything persistent about the player except the wordbook and saved games.
class PlayerProfile {
  PlayerProfile({
    this.totalXp = 0,
    Map<PowerupType, int>? powerups,
    this.adsRemoved = false,
    this.sessions = 0,
    this.tutorialDone = false,
    this.introSeen = false,
    this.notificationAsked = false,
    this.bestScore = 0,
    Map<String, int>? bestScores,
    this.totalGames = 0,
    this.totalWords = 0,
    this.totalLetters = 0,
    this.bestMoveStreak = 0,
    this.streak = const DailyStreak(),
    Map<String, DailyResult>? daily,
    Set<String>? badges,
    Set<String>? unlockedThemes,
    Set<String>? unlockedTileStyles,
    Set<String>? unlockedBoardStyles,
    this.missionsDay,
    List<Mission>? missions,
    this.weekly,
    this.bestCombo = 0,
    this.boardClears = 0,
    Set<String>? achievements,
    this.giftDay,
    this.freePowerupDay,
    this.freePowerupsUsed = 0,
    List<PackAttempt>? packAttempts,
    Set<String>? packsSeen,
    this.premiumWelcomeGiven = false,
    this.packOfferDay,
  }) : powerups = powerups ?? {for (final t in PowerupType.values) t: starterPowerups},
       packAttempts = packAttempts ?? [],
       packsSeen = packsSeen ?? {},
       bestScores = bestScores ?? {},
       daily = daily ?? {},
       badges = badges ?? {},
       unlockedThemes = unlockedThemes ?? {'classic'},
       unlockedTileStyles = unlockedTileStyles ?? {'classic'},
       unlockedBoardStyles = unlockedBoardStyles ?? {'plain'},
       achievements = achievements ?? {},
       missions = missions ?? [];

  factory PlayerProfile.fromJson(Map<String, dynamic> j) {
    final v = j['v'] as int? ?? 0;
    if (v > schemaVersion) throw FormatException('profile version $v');
    Set<String> strings(Object? o) => {for (final s in (o as List? ?? const [])) s as String};
    return PlayerProfile(
      totalXp: j['xp'] as int? ?? 0,
      // Not [starterPowerups]: loading an old save never adds power-ups.
      powerups: {for (final t in PowerupType.values) t: ((j['powerups'] as Map?)?[t.name] as int?) ?? 1},
      adsRemoved: j['adsRemoved'] as bool? ?? false,
      sessions: j['sessions'] as int? ?? 0,
      tutorialDone: j['tutorialDone'] as bool? ?? false,
      // Older saves: players who finished the tutorial already know the rules.
      introSeen: j['introSeen'] as bool? ?? (j['tutorialDone'] as bool? ?? false),
      notificationAsked: j['notifAsked'] as bool? ?? false,
      bestScore: j['bestScore'] as int? ?? 0,
      bestScores: {
        for (final e in ((j['bestScores'] as Map<String, dynamic>?) ?? const {}).entries) e.key: e.value as int,
      },
      totalGames: j['games'] as int? ?? 0,
      totalWords: j['words'] as int? ?? 0,
      totalLetters: j['letters'] as int? ?? 0,
      bestMoveStreak: j['bestMoveStreak'] as int? ?? 0,
      streak: j['streak'] == null ? const DailyStreak() : DailyStreak.fromJson(j['streak'] as Map<String, dynamic>),
      daily: {
        for (final e in ((j['daily'] as Map<String, dynamic>?) ?? const {}).entries)
          e.key: DailyResult.fromJson(e.value as Map<String, dynamic>),
      },
      badges: strings(j['badges']),
      unlockedThemes: {'classic', ...strings(j['themes'])},
      unlockedTileStyles: {'classic', ...strings(j['tileStyles'])},
      unlockedBoardStyles: {'plain', ...strings(j['boardStyles'])},
      missionsDay: j['missionsDay'] as String?,
      missions: [for (final m in (j['missions'] as List? ?? const [])) Mission.fromJson(m as Map<String, dynamic>)],
      weekly: j['weekly'] == null ? null : WeeklyGoal.fromJson(j['weekly'] as Map<String, dynamic>),
      bestCombo: j['bestCombo'] as int? ?? 0,
      boardClears: j['boardClears'] as int? ?? 0,
      achievements: strings(j['achievements']),
      giftDay: j['giftDay'] as String?,
      freePowerupDay: j['freePuDay'] as String?,
      freePowerupsUsed: j['freePuUsed'] as int? ?? 0,
      packAttempts: [
        for (final a in (j['packAttempts'] as List? ?? const [])) PackAttempt.fromJson(a as Map<String, dynamic>),
      ],
      packsSeen: strings(j['packsSeen']),
      premiumWelcomeGiven: j['premiumGift'] as bool? ?? false,
      packOfferDay: j['packOfferDay'] as String?,
    );
  }

  /// Power-ups of each kind a new player starts with (1.2): enough to try
  /// all three before they run short. Saved profiles keep their own counts;
  /// a count missing from an old save still reads as 1, as it always did.
  static const int starterPowerups = 3;

  /// v1: initial. Older files (v0 = no field) are read with defaults. Keys no
  /// longer read (1.1's end-of-game ad counter) are ignored and dropped on
  /// the next save.
  static const int schemaVersion = 1;

  int totalXp;
  final Map<PowerupType, int> powerups;
  bool adsRemoved;
  int sessions;
  bool tutorialDone;

  /// First-run "how to play" intro shown.
  bool introSeen;
  bool notificationAsked;

  /// Classic record of Turkish games (the only language before karar 29).
  int bestScore;

  /// Classic records of the other word languages, by `WordLanguage.code`.
  final Map<String, int> bestScores;
  int totalGames;
  int totalWords;
  int totalLetters;
  int bestMoveStreak;
  DailyStreak streak;
  final Map<String, DailyResult> daily;
  final Set<String> badges;
  final Set<String> unlockedThemes;
  final Set<String> unlockedTileStyles;
  final Set<String> unlockedBoardStyles;
  String? missionsDay;
  List<Mission> missions;

  /// This week's goal (null until the first move after an update).
  WeeklyGoal? weekly;

  /// Most words exploded by a single move, ever.
  int bestCombo;

  /// Times the board was emptied, in total.
  int boardClears;

  /// Ids of achievements already earned and rewarded.
  final Set<String> achievements;

  /// Day ([DayKey.toString]) the daily gift was last opened.
  String? giftDay;

  /// Day ([DayKey.toString]) of the last free power-up, and how many were
  /// claimed that day: the Shop row and the in-game refill share one daily
  /// budget (AdConfig.freePowerupsPerDay, AppModel.freePowerupsLeft).
  String? freePowerupDay;
  int freePowerupsUsed;

  /// Pack purchases this install started and has not granted yet, oldest
  /// first (karar 35).
  final List<PackAttempt> packAttempts;

  /// Store transaction ids of pack purchases the ledger has dealt with:
  /// granted, or listed with no attempt of this install waiting for them
  /// and so never granted here. Each purchase is dealt with once.
  final Set<String> packsSeen;

  /// Harf Kombo Premium's welcome gift (`PremiumPerks.welcomeEach` of each
  /// power-up) was given: once per profile, never again, not even after a
  /// refund and a second purchase.
  bool premiumWelcomeGiven;

  /// Day ([DayKey.toString]) the near-record link to the packs for the next
  /// run was last shown on the game-over sheet: at most once a day.
  String? packOfferDay;

  double get averageWordLength => totalWords == 0 ? 0 : totalLetters / totalWords;

  int bestScoreFor(String language) => language == 'tr' ? bestScore : (bestScores[language] ?? 0);

  void setBestScore(String language, int score) {
    if (language == 'tr') {
      bestScore = score;
    } else {
      bestScores[language] = score;
    }
  }

  /// Highest classic record in any language.
  int get bestScoreAnyLanguage => bestScores.values.fold(bestScore, (m, s) => s > m ? s : m);

  /// Key of a daily result: the day for Turkish (as before karar 29),
  /// `<code>:<day>` for the other languages.
  static String dailyKey(DayKey d, String language) => language == 'tr' ? d.toString() : '$language:$d';

  DailyResult? dailyFor(DayKey d, [String language = 'tr']) => daily[dailyKey(d, language)];

  /// Daily results of one language, by day.
  Map<DayKey, DailyResult> dailyResultsOf(String language) => {
    for (final e in daily.entries)
      if (language == 'tr' ? !e.key.contains(':') : e.key.startsWith('$language:'))
        DayKey.parse(language == 'tr' ? e.key : e.key.substring(language.length + 1)): e.value,
  };

  Map<String, dynamic> toJson() => {
    'v': schemaVersion,
    'xp': totalXp,
    'powerups': {for (final e in powerups.entries) e.key.name: e.value},
    'adsRemoved': adsRemoved,
    'sessions': sessions,
    'tutorialDone': tutorialDone,
    'introSeen': introSeen,
    'notifAsked': notificationAsked,
    'bestScore': bestScore,
    'bestScores': bestScores,
    'games': totalGames,
    'words': totalWords,
    'letters': totalLetters,
    'bestMoveStreak': bestMoveStreak,
    'streak': streak.toJson(),
    'daily': {for (final e in daily.entries) e.key: e.value.toJson()},
    'badges': badges.toList()..sort(),
    'themes': unlockedThemes.toList()..sort(),
    'tileStyles': unlockedTileStyles.toList()..sort(),
    'boardStyles': unlockedBoardStyles.toList()..sort(),
    'missionsDay': missionsDay,
    'missions': [for (final m in missions) m.toJson()],
    'weekly': weekly?.toJson(),
    'bestCombo': bestCombo,
    'boardClears': boardClears,
    'achievements': achievements.toList()..sort(),
    'giftDay': giftDay,
    'freePuDay': freePowerupDay,
    'freePuUsed': freePowerupsUsed,
    'packAttempts': [for (final a in packAttempts) a.toJson()],
    'packsSeen': packsSeen.toList()..sort(),
    'premiumGift': premiumWelcomeGiven,
    'packOfferDay': packOfferDay,
  };
}

enum AppThemeMode { system, light, dark }

class AppSettings {
  const AppSettings({
    this.sound = true,
    this.music = false,
    this.haptics = true,
    this.themeMode = AppThemeMode.system,
    this.themeId = 'classic',
    this.tileStyleId = 'classic',
    this.boardStyleId = 'plain',
    this.colorBlind = false,
    this.leftHanded = false,
    this.notifications = false,
    this.wordLanguage,
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    sound: j['sound'] as bool? ?? true,
    music: j['music'] as bool? ?? false,
    haptics: j['haptics'] as bool? ?? true,
    themeMode: AppThemeMode.values.asNameMap()[j['themeMode']] ?? AppThemeMode.system,
    themeId: j['themeId'] as String? ?? 'classic',
    tileStyleId: j['tileStyleId'] as String? ?? 'classic',
    boardStyleId: j['boardStyleId'] as String? ?? 'plain',
    colorBlind: j['colorBlind'] as bool? ?? false,
    leftHanded: j['leftHanded'] as bool? ?? false,
    notifications: j['notifications'] as bool? ?? false,
    wordLanguage: j['wordLanguage'] as String?,
  );

  final bool sound;
  final bool music;
  final bool haptics;
  final AppThemeMode themeMode;
  final String themeId;
  final String tileStyleId;
  final String boardStyleId;
  final bool colorBlind;
  final bool leftHanded;
  final bool notifications;

  /// `WordLanguage.code` the board is played in (karar 29). Null until the
  /// app picks one from the device region on first start.
  final String? wordLanguage;

  AppSettings copyWith({
    bool? sound,
    bool? music,
    bool? haptics,
    AppThemeMode? themeMode,
    String? themeId,
    String? tileStyleId,
    String? boardStyleId,
    bool? colorBlind,
    bool? leftHanded,
    bool? notifications,
    String? wordLanguage,
  }) => AppSettings(
    sound: sound ?? this.sound,
    music: music ?? this.music,
    haptics: haptics ?? this.haptics,
    themeMode: themeMode ?? this.themeMode,
    themeId: themeId ?? this.themeId,
    tileStyleId: tileStyleId ?? this.tileStyleId,
    boardStyleId: boardStyleId ?? this.boardStyleId,
    colorBlind: colorBlind ?? this.colorBlind,
    leftHanded: leftHanded ?? this.leftHanded,
    notifications: notifications ?? this.notifications,
    wordLanguage: wordLanguage ?? this.wordLanguage,
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'sound': sound,
    'music': music,
    'haptics': haptics,
    'themeMode': themeMode.name,
    'themeId': themeId,
    'tileStyleId': tileStyleId,
    'boardStyleId': boardStyleId,
    'colorBlind': colorBlind,
    'leftHanded': leftHanded,
    'notifications': notifications,
    'wordLanguage': wordLanguage,
  };
}
