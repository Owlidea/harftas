// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class L10nDe extends L10n {
  L10nDe([String locale = 'de']) : super(locale);

  @override
  String get play => 'Spielen';

  @override
  String get continueGame => 'Weiter';

  @override
  String get daily => 'Tagesrätsel';

  @override
  String dailyStreakChip(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count Tage', one: '1 Tag');
    return '$_temp0';
  }

  @override
  String get dailyDoneChip => 'Heute erledigt';

  @override
  String get wordbook => 'Wortsammlung';

  @override
  String get missions => 'Missionen';

  @override
  String get settings => 'Einstellungen';

  @override
  String get stats => 'Statistik';

  @override
  String get store => 'Shop';

  @override
  String get loading => 'Wörterbuch wird geladen…';

  @override
  String get loadError => 'Das Wörterbuch konnte nicht geladen werden.';

  @override
  String get retry => 'Nochmal versuchen';

  @override
  String get back => 'Zurück';

  @override
  String get close => 'Schließen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get ok => 'OK';

  @override
  String get dash => '—';

  @override
  String get score => 'Punkte';

  @override
  String get best => 'Rekord';

  @override
  String get lastWordLabel => 'Letztes Wort';

  @override
  String a11yLastWord(String word, int points) {
    return 'Letztes Wort: $word, +$points';
  }

  @override
  String streakMultiplier(String mult) {
    return 'Serie ×$mult';
  }

  @override
  String handOf(int n, int total) {
    return 'Hand $n/$total';
  }

  @override
  String get pause => 'Pause';

  @override
  String get powerupRefresh => 'Neu mischen';

  @override
  String get powerupJoker => 'Joker';

  @override
  String get powerupHammer => 'Hammer';

  @override
  String get powerupRefreshDesc => 'Tauscht die Blöcke in deiner Hand gegen eine neue Hand.';

  @override
  String get powerupJokerDesc => 'Setzt einen beliebigen Buchstaben in ein leeres Feld (0 Punkte).';

  @override
  String get powerupHammerDesc => 'Leert ein Feld deiner Wahl.';

  @override
  String get dailyNoPowerups => 'Keine Power-ups im Tagesrätsel – fair für alle.';

  @override
  String get jokerPickCell => 'Tippe auf ein leeres Feld für den Joker';

  @override
  String get jokerPickLetter => 'Wähle einen Buchstaben';

  @override
  String get hammerPickCell => 'Tippe auf ein volles Feld, um es zu leeren';

  @override
  String get noPowerupLeft => 'Du hast keine mehr von diesem Power-up';

  @override
  String get stuckTitle => 'Kein Platz mehr';

  @override
  String get stuckBody => 'Nutze ein Power-up, um weiterzuspielen.';

  @override
  String stuckStakeNew(int score) {
    return 'Dein neuer Rekord steht auf dem Spiel: $score';
  }

  @override
  String stuckStakeScore(int score) {
    return '$score Punkte stehen auf dem Spiel';
  }

  @override
  String stuckUse(String name) {
    return '$name einsetzen';
  }

  @override
  String get stuckOr => 'oder';

  @override
  String stuckScoreLine(int score, int best) {
    return 'Punkte $score / Rekord $best';
  }

  @override
  String get endGame => 'Spiel beenden';

  @override
  String wordPoints(int points) {
    return '+$points';
  }

  @override
  String comboLabel(int n) {
    return 'Kombo ×$n';
  }

  @override
  String get boardCleared => 'Feld leer geräumt! +100';

  @override
  String get paused => 'Pausiert';

  @override
  String get resume => 'Weiterspielen';

  @override
  String get restart => 'Neustart';

  @override
  String get restartConfirmTitle => 'Spiel neu starten?';

  @override
  String get restartConfirmBody => 'Deine Punkte in diesem Spiel gehen verloren.';

  @override
  String get mainMenu => 'Hauptmenü';

  @override
  String get sound => 'Sound';

  @override
  String get music => 'Musik';

  @override
  String get haptics => 'Vibration';

  @override
  String get gameOver => 'Spiel vorbei';

  @override
  String get dailyComplete => 'Tagesrätsel geschafft';

  @override
  String get newRecord => 'Neuer Rekord!';

  @override
  String get wordsBuilt => 'Wörter';

  @override
  String get bestWord => 'Bestes Wort';

  @override
  String xpGained(int xp) {
    return '+$xp XP';
  }

  @override
  String get playAgain => 'Nochmal spielen';

  @override
  String get continueFree => 'Weiter';

  @override
  String get continueHint => 'Leert die 2 vollsten Reihen. Einmal pro Spiel.';

  @override
  String get share => 'Teilen';

  @override
  String levelUp(int level) {
    return 'Level $level!';
  }

  @override
  String newWordsAdded(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n neue Wörter in deiner Sammlung',
      one: '1 neues Wort in deiner Sammlung',
    );
    return '$_temp0';
  }

  @override
  String get missionCompleted => 'Mission geschafft';

  @override
  String unlockedTheme(String name) {
    return 'Neues Design freigeschaltet: $name';
  }

  @override
  String unlockedTileStyle(String name) {
    return 'Neuer Steinstil: $name';
  }

  @override
  String earnedPowerup(String name) {
    return '+1 $name';
  }

  @override
  String streakBadge(int days) {
    return 'Abzeichen für $days Tage Serie!';
  }

  @override
  String get shieldUsedToast => 'Dein Serienschutz wurde eingesetzt – deine Serie läuft weiter.';

  @override
  String get moves => 'Züge';

  @override
  String get today => 'Heute';

  @override
  String get startDaily => 'Start';

  @override
  String get continueDaily => 'Weiterspielen, wo du warst';

  @override
  String get dailyRules => 'Alle bekommen dieselben Blöcke. Ein Versuch pro Tag, keine Power-ups.';

  @override
  String todayResult(int score, int words) {
    String _temp0 = intl.Intl.pluralLogic(words, locale: localeName, other: '$words Wörter', one: '1 Wort');
    return '$score Punkte · $_temp0';
  }

  @override
  String nextPuzzleIn(int hours, int minutes) {
    return 'Neues Rätsel in $hours Std. $minutes Min.';
  }

  @override
  String get streakCurrent => 'Serie';

  @override
  String get streakBest => 'Rekord';

  @override
  String daysUnit(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n Tage', one: '1 Tag');
    return '$_temp0';
  }

  @override
  String get shieldAvailable => 'Du hast diesen Monat 1 Serienschutz.';

  @override
  String get shieldUsed => 'Der Serienschutz für diesen Monat ist verbraucht.';

  @override
  String nextBadge(int n) {
    return 'Nächstes Abzeichen: $n Tage Serie';
  }

  @override
  String get calendarEmpty => 'Du hast noch kein Tagesrätsel gelöst. Dein erstes Ergebnis erscheint hier.';

  @override
  String get weekdaysShort => 'Mo,Di,Mi,Do,Fr,Sa,So';

  @override
  String get monthNames => 'Januar,Februar,März,April,Mai,Juni,Juli,August,September,Oktober,November,Dezember';

  @override
  String dayMonthYear(int day, String month, int year) {
    return '$day. $month $year';
  }

  @override
  String shareText(String app, String date, int score, int words, int longest, int streak, String url) {
    String _temp0 = intl.Intl.pluralLogic(words, locale: localeName, other: '$words Wörter', one: '1 Wort');
    String _temp1 = intl.Intl.pluralLogic(streak, locale: localeName, other: '$streak Tage', one: '1 Tag');
    return '$app · $date\nPunkte $score · $_temp0 · längstes Wort: $longest Buchstaben\nSerie: $_temp1\n$url';
  }

  @override
  String get shareCardLongest => 'Längstes Wort';

  @override
  String lettersUnit(int n) {
    return '$n Buchstaben';
  }

  @override
  String get wordbookTitle => 'Wortsammlung';

  @override
  String wordbookTotal(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n einzigartige Wörter',
      one: '1 einzigartiges Wort',
    );
    return '$_temp0';
  }

  @override
  String lettersGroup(int n) {
    return '$n Buchstaben';
  }

  @override
  String timesBuilt(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n-mal', one: 'einmal');
    return '$_temp0';
  }

  @override
  String firstBuilt(String date) {
    return 'Zuerst: $date';
  }

  @override
  String get recordLongest => 'Längstes';

  @override
  String get recordHighest => 'Meiste Punkte';

  @override
  String get wordbookEmpty => 'Deine Wortsammlung ist leer. Jedes Wort, das du bildest, wird hier gesammelt.';

  @override
  String get missionsTitle => 'Missionen';

  @override
  String levelN(int n) {
    return 'Level $n';
  }

  @override
  String xpProgress(int a, int b) {
    return '$a / $b XP';
  }

  @override
  String missionWordsOfLength(int length, int target) {
    return 'Bilde $target Wörter mit $length+ Buchstaben';
  }

  @override
  String missionCombo(int target) {
    String _temp0 = intl.Intl.pluralLogic(
      target,
      locale: localeName,
      other: 'Lass 2 Wörter in einem Zug platzen · $target-mal',
      one: 'Lass 2 Wörter in einem Zug platzen',
    );
    return '$_temp0';
  }

  @override
  String missionLetter(String letter, int target) {
    return 'Bilde $target Wörter mit $letter';
  }

  @override
  String missionScore(int target) {
    return 'Hol $target Punkte in einem Spiel';
  }

  @override
  String missionStreak(int target) {
    return 'Erreiche eine Serie von $target Zügen';
  }

  @override
  String get missionClear => 'Räume das ganze Feld leer';

  @override
  String missionNoPowerups(int target) {
    return 'Hol $target Punkte ohne Power-ups';
  }

  @override
  String missionDistinct(int target) {
    return 'Bilde $target verschiedene Wörter in einem Spiel';
  }

  @override
  String missionReward(int xp, String powerup) {
    return '+$xp XP · 1 $powerup';
  }

  @override
  String get missionsReset => 'Missionen erneuern sich jede Nacht um Mitternacht.';

  @override
  String get done => 'Erledigt';

  @override
  String get levelRewardsTitle => 'Level-Belohnungen';

  @override
  String get statsTitle => 'Statistik';

  @override
  String get statBestScore => 'Rekord';

  @override
  String get statGames => 'Gespielte Spiele';

  @override
  String get statWords => 'Wörter gesamt';

  @override
  String get statAvgLength => 'Durchschn. Wortlänge';

  @override
  String get statBestStreak => 'Beste Zugserie';

  @override
  String get statMostBuilt => 'Häufigstes Wort';

  @override
  String get statDailyBest => 'Längste Tagesserie';

  @override
  String get statLevel => 'Level';

  @override
  String get statsEmpty => 'Deine Statistik erscheint hier nach deinem ersten Spiel.';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get sectionSound => 'Sound & Gefühl';

  @override
  String get sectionLook => 'Aussehen';

  @override
  String get sectionPlay => 'Spiel';

  @override
  String get sectionAbout => 'Hilfe & Info';

  @override
  String get theme => 'Design';

  @override
  String get themeModeSystem => 'System';

  @override
  String get themeModeLight => 'Hell';

  @override
  String get themeModeDark => 'Dunkel';

  @override
  String get appearance => 'Hell oder dunkel';

  @override
  String get tileStyle => 'Steinstil';

  @override
  String get colorBlind => 'Farbenblind-Palette';

  @override
  String get colorBlindDesc => 'Blau-orange Hervorhebungen; Infos werden auch mit Formen gezeigt.';

  @override
  String get leftHanded => 'Linkshänder-Layout';

  @override
  String get leftHandedDesc => 'Verschiebt Power-ups und Pause-Taste nach links.';

  @override
  String get notifications => 'Benachrichtigungen';

  @override
  String get notificationsDesc => 'Erinnerungen an Tagesrätsel und Serie.';

  @override
  String get howToPlay => 'So wird gespielt';

  @override
  String get replayTutorial => 'Tutorial wiederholen';

  @override
  String get restorePurchases => 'Käufe wiederherstellen';

  @override
  String get restoreDone => 'Deine Käufe wurden überprüft.';

  @override
  String get privacy => 'Datenschutz';

  @override
  String get privacyOptions => 'Werbe-Einwilligung';

  @override
  String get about => 'Info & Lizenzen';

  @override
  String get locked => 'Gesperrt';

  @override
  String unlockAtLevel(int n) {
    return 'Ab Level $n';
  }

  @override
  String unlockAtStreak(int n) {
    return 'Freischaltung: $n Tage Serie';
  }

  @override
  String get themeClassic => 'Klassisch';

  @override
  String get themeOlive => 'Olive';

  @override
  String get themeLavender => 'Lavendel';

  @override
  String get themeAmber => 'Bernstein';

  @override
  String get themeDawn => 'Morgenrot';

  @override
  String get themeSea => 'Meer';

  @override
  String get themeMidnight => 'Mitternacht';

  @override
  String get themeRoyal => 'Royal';

  @override
  String get tileClassic => 'Klassisch';

  @override
  String get tileSoft => 'Weich';

  @override
  String get tileSharp => 'Kantig';

  @override
  String get tileGrain => 'Holzmaserung';

  @override
  String get tileMarble => 'Marmor';

  @override
  String get aboutTitle => 'Info';

  @override
  String aboutVersion(String v) {
    return 'Version $v';
  }

  @override
  String get aboutDictionary =>
      'Türkisches Wörterbuch: abgeleitet aus den Wörterbuchdaten von Zemberek-NLP (Apache License 2.0, © Ahmet A. Akın, Mehmet D. Akın). Die Liste häufiger Wörter stammt aus der Häufigkeitsliste von Zemberek-NLP.';

  @override
  String get aboutLicenses => 'Open-Source-Lizenzen';

  @override
  String get storeTitle => 'Shop';

  @override
  String get packSmall => 'Kleines Power-up-Paket';

  @override
  String get packLarge => 'Großes Power-up-Paket';

  @override
  String packDesc(int n) {
    return '$n von jedem Power-up';
  }

  @override
  String get buy => 'Kaufen';

  @override
  String get storeUnavailable => 'Der Shop ist gerade nicht verfügbar. Versuch es später noch mal.';

  @override
  String get yourPowerups => 'Deine Power-ups';

  @override
  String tutorialStep1(String start, String letter, String word) {
    return 'Zieh den Block in die Lücke: „$start“ + „$letter“ = $word';
  }

  @override
  String get tutorialStep2 => 'Wörter gelten auch von oben nach unten.';

  @override
  String get tutorialStep3 => 'Bilde zwei Wörter in einem Zug – Kombo!';

  @override
  String get tutorialStep4 => 'Power-ups helfen, wenn du feststeckst. Leere mit dem Hammer das markierte Feld.';

  @override
  String tutorialStepOf(int n) {
    return '$n/4';
  }

  @override
  String get tutorialSkip => 'Überspringen';

  @override
  String get tutorialGreat => 'Super!';

  @override
  String get tutorialDone => 'Du bist bereit!';

  @override
  String get tutorialStart => 'Los geht\'s';

  @override
  String get notifAskTitle => 'Verpass kein Tagesrätsel';

  @override
  String get notifAskBody =>
      'Dürfen wir dir Bescheid geben, wenn ein neues Rätsel bereit ist oder deine Serie bald endet?';

  @override
  String get notifAllow => 'Benachrichtigen';

  @override
  String get notifDeny => 'Nicht jetzt';

  @override
  String get notifDailyTitle => 'Das Tagesrätsel ist da';

  @override
  String get notifDailyBody => 'Die heutigen Blöcke warten auf dich.';

  @override
  String get notifStreakTitle => 'Deine Serie endet bald';

  @override
  String notifStreakBody(int n) {
    return 'Löse das heutige Rätsel, um deine Serie von $n Tagen zu halten.';
  }

  @override
  String a11yCell(int row, int col, String letter) {
    return 'Reihe $row, Spalte $col: $letter';
  }

  @override
  String a11yEmptyCell(int row, int col) {
    return 'Reihe $row, Spalte $col: leer';
  }

  @override
  String a11yBoard(int filled) {
    String _temp0 = intl.Intl.pluralLogic(
      filled,
      locale: localeName,
      other: '$filled volle Felder',
      one: '1 volles Feld',
    );
    return 'Spielfeld, $_temp0';
  }

  @override
  String a11yPiece(int n, String letters) {
    return 'Block mit $n Feldern: $letters. Zieh ihn aufs Spielfeld.';
  }

  @override
  String get a11yPlaced => 'Platziert';

  @override
  String a11yPowerup(String name, int count) {
    return '$name, noch $count';
  }

  @override
  String a11yScore(int score) {
    return 'Punkte $score';
  }

  @override
  String get genericError => 'Etwas ist schiefgelaufen.';

  @override
  String get emptyHand => 'Neue Hand kommt…';

  @override
  String get introNext => 'Weiter';

  @override
  String get introStart => 'Tutorial starten';

  @override
  String get introGotIt => 'Verstanden';

  @override
  String get introSkip => 'Überspringen';

  @override
  String introPage(int n, int total) {
    return 'Seite $n von $total';
  }

  @override
  String get introHelp => 'So wird gespielt';

  @override
  String get intro1Title => 'Ziel: Wörter bilden, platzen lassen';

  @override
  String get intro1Body =>
      'Setze die Buchstabenblöcke von unten auf das 8×8-Feld. Sobald sie ein Wort ergeben, platzen seine Buchstaben und du bekommst Punkte. Das Spiel läuft, solange du Platz auf dem Feld hast – hol dir den höchsten Punktestand.';

  @override
  String get intro2Title => 'Wie werden Wörter gelesen?';

  @override
  String get intro2Body =>
      'Buchstaben werden nur von links nach rechts und von oben nach unten gelesen, und ein Wort braucht mindestens 3 Buchstaben. Ein Wort quer und eins senkrecht können sich einen Buchstaben teilen.';

  @override
  String get dictNoteTr =>
      'Das türkische Wörterbuch enthält nur Grundformen wie KALEM, ARABA und GELMEK – gebeugte Formen wie EVLER oder GELDİ zählen nicht.';

  @override
  String get dictNoteEn =>
      'Im englischen Wörterbuch zählen auch Pluralformen und andere gebeugte Formen, etwa CATS und WALKED.';

  @override
  String get dictNoteDe =>
      'Im deutschen Wörterbuch zählen auch Pluralformen und andere gebeugte Formen, etwa HÄUSER und GING. ß wird als SS gespielt.';

  @override
  String get intro3Title => 'Punkte und Multiplikatoren';

  @override
  String get intro3Body =>
      'Die Punkte jedes Buchstabens stehen in der Ecke seines Steins. Längere Wörter bekommen einen Multiplikator: 4 Buchstaben ×2, 5 Buchstaben ×3, 6 Buchstaben ×4 … 8 Buchstaben ×6. Mehrere Wörter in einem Zug ergeben eine Kombo, und wenn du Zug um Zug Wörter bildest, wächst dein Serien-Multiplikator. Räum das ganze Feld leer für +100.';

  @override
  String get intro4Title => 'Wann endet das Spiel?';

  @override
  String get intro4Body =>
      'Du hast immer 3 Blöcke in der Hand, und Blöcke lassen sich nicht drehen. Passt keiner davon mehr aufs Feld, ist das Spiel vorbei – denk also beim Platzieren voraus. Wenn du feststeckst, helfen die Power-ups Neu mischen, Joker und Hammer. Außerdem wartet jeden Tag ein Tagesrätsel auf dich, das für alle gleich ist.';

  @override
  String get homeTagline => 'Blöcke setzen, Wörter knacken';

  @override
  String get playSubNew => 'Neues Spiel';

  @override
  String playSubContinue(int score) {
    return '$score Punkte · weiter, wo du warst';
  }

  @override
  String get dailyReadySub => 'Das heutige Rätsel ist bereit';

  @override
  String dailyDoneSub(int score) {
    return 'Erledigt · $score Punkte';
  }

  @override
  String bestChip(int n) {
    return 'Rekord $n';
  }

  @override
  String nextGoalRecord(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Punkte bis zu deinem Rekord',
      one: '1 Punkt bis zu deinem Rekord',
    );
    return '$_temp0';
  }

  @override
  String nextGoalLevel(int n, int xp) {
    return '$xp XP bis Level $n';
  }

  @override
  String nextGoalMission(String text) {
    return 'Mission: $text';
  }

  @override
  String get monthShort => 'JAN,FEB,MÄR,APR,MAI,JUN,JUL,AUG,SEP,OKT,NOV,DEZ';

  @override
  String get selected => 'Ausgewählt';

  @override
  String get dailyTodayTitle => 'Heutiges Rätsel';

  @override
  String timeLeft(int hours, int minutes) {
    return '$hours Std. $minutes Min.';
  }

  @override
  String get ruleSame => 'Für alle gleich';

  @override
  String get ruleOnce => 'Ein Versuch';

  @override
  String get ruleNoPowerups => 'Keine Power-ups';

  @override
  String dailyProgress(int n, int total, int score) {
    return 'Hand $n/$total · $score Punkte';
  }

  @override
  String get dailyStartSub => 'Etwa 3 Minuten';

  @override
  String get dailyContinueSub => 'Mach weiter, wo du warst';

  @override
  String streakToNext(int days, int left) {
    String _temp0 = intl.Intl.pluralLogic(left, locale: localeName, other: '$left Tage', one: '1 Tag');
    return 'Noch $_temp0 bis zum $days-Tage-Abzeichen';
  }

  @override
  String get allBadges => 'Alle Serien-Abzeichen freigeschaltet!';

  @override
  String get lastSevenDays => 'Letzte 7 Tage';

  @override
  String get streakTitle => 'Deine Serie';

  @override
  String get calendarHint => 'Gelöste Tage werden hier eingefärbt.';

  @override
  String get storeHeroTitle => 'Jede Belohnung sofort';

  @override
  String get storeHeroSub => 'Einmalig · für immer deins';

  @override
  String get storeBenefit1 => 'Keine Werbung: Weiter, 2× XP, Serie retten und Geschenke mit einem Tipp';

  @override
  String get storeBenefit2 => 'Dein Tagesgeschenk jeden Tag doppelt';

  @override
  String storeBenefit3(int n) {
    return 'Deine $n Gratis-Power-ups am Tag ohne Werbung';
  }

  @override
  String storeBenefit4(int n) {
    return 'Exklusives Royal-Design und ein Willkommensgeschenk: $n von jedem Power-up';
  }

  @override
  String get storeOwnedTitle => 'Du hast Premium';

  @override
  String get storeOwnedSub => 'Danke für deine Unterstützung.';

  @override
  String get packSmallShort => 'Kleines Paket';

  @override
  String get packLargeShort => 'Großes Paket';

  @override
  String packTotal(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n Power-ups', one: '1 Power-up');
    return '$_temp0';
  }

  @override
  String packEachShort(int n) {
    return '$n von jedem';
  }

  @override
  String get packBestValue => 'Bestes Angebot';

  @override
  String packPerUnit(String price) {
    return '$price pro Stück';
  }

  @override
  String packGranted(int n) {
    return 'Paket hinzugefügt: +$n von jedem';
  }

  @override
  String get purchasePending => 'Zahlung ausstehend. Kommt, sobald sie freigegeben ist.';

  @override
  String get purchaseRecovered => 'Dein ausstehender Kauf ist da.';

  @override
  String get packsTitle => 'Power-up-Pakete';

  @override
  String get freeTitle => 'Gratis-Power-up';

  @override
  String get storeFootnote =>
      'Zahlungen laufen über dein App-Store- bzw. Google-Play-Konto. Es gibt keine Abos; alle Käufe sind einmalig.';

  @override
  String get storeMobileOnly =>
      'Käufe gibt es in der Harf Kombo-App für iOS und Android. Im Web ist das ganze Spiel kostenlos spielbar.';

  @override
  String get privacyFullPolicy => 'Vollständige Datenschutzerklärung';

  @override
  String get privacyHeadline => 'Was wir nutzen und warum';

  @override
  String get privacyIntro =>
      'Du brauchst kein Konto. Deine Spieldaten bleiben auf deinem Gerät; für Werbung und Käufe werden begrenzte Daten verarbeitet.';

  @override
  String get privacyFactAccountTitle => 'Kein Konto';

  @override
  String get privacyFactAccountBody =>
      'Wir fragen nicht nach deinem Namen, deiner E-Mail, Telefonnummer oder deinem Standort.';

  @override
  String get privacyFactLocalTitle => 'Nur auf diesem Gerät';

  @override
  String get privacyFactLocalBody =>
      'Deine Punkte, dein Fortschritt und deine Wortsammlung werden auf diesem Gerät gespeichert.';

  @override
  String get privacyFactAdsTitle => 'Werbung';

  @override
  String get privacyFactAdsBody =>
      'Werbung startet nie von selbst, sondern nur, wenn du einen optionalen Bonus wählst. Google AdMob und seine Partner Unity Ads und Meta Audience Network können dafür deine Werbe-ID und Geräteinfos verarbeiten. Personalisierte Werbung kannst du ablehnen.';

  @override
  String get privacyFactPurchasesTitle => 'Käufe';

  @override
  String get privacyFactPurchasesBody =>
      'Apple oder Google wickelt die Zahlung ab; wir sehen deine Zahlungsdaten nicht. RevenueCat prüft deinen Kauf und speichert ihn mit einer anonymen ID.';

  @override
  String get privacyManage => 'Verwalten';

  @override
  String get privacyOptionsSub => 'Einwilligung prüfen oder ändern';

  @override
  String get privacyFullPolicySub => 'Öffnet sich im Browser';

  @override
  String get supportTitle => 'Support kontaktieren';

  @override
  String get reportAd => 'Unpassende Werbung melden';

  @override
  String get reportAdSub => 'Beschreib kurz, was du gesehen hast. Wir prüfen das.';

  @override
  String get reportAdSubject => 'Werbung melden';

  @override
  String supportEmailCopied(String email) {
    return 'Mail-App ließ sich nicht öffnen. Adresse kopiert: $email';
  }

  @override
  String get contactSupport => 'Support: Schreib uns';

  @override
  String get ruleSameSub => 'Alle lösen dasselbe Rätsel';

  @override
  String get ruleOnceSub => 'Einmal am Tag spielen';

  @override
  String get ruleNoPowerupsSub => 'Keine Power-ups erlaubt';

  @override
  String get storePremium => 'Harf Kombo Premium';

  @override
  String get freeCtaNoAds => 'Holen';

  @override
  String freeSubToday(String name, int n) {
    return '+1 $name · heute noch $n';
  }

  @override
  String get freeBackTomorrow => 'Für heute aufgebraucht. Morgen wieder.';

  @override
  String get missionsToday => 'Heutige Missionen';

  @override
  String missionsDoneCount(int a, int b) {
    return '$a/$b erledigt';
  }

  @override
  String missionsRenewIn(String time) {
    return 'Neue Missionen in $time';
  }

  @override
  String get nextReward => 'Nächste Belohnung';

  @override
  String rewardThemeShort(String name) {
    return 'Design $name';
  }

  @override
  String rewardTileShort(String name) {
    return 'Steine $name';
  }

  @override
  String xpToNext(int xp) {
    return '$xp XP bis zum nächsten Level';
  }

  @override
  String get ruleSameTitle => 'Gleiche Buchstaben';

  @override
  String get ruleSkillTitle => 'Reines Können';

  @override
  String missionScoreTotal(int target) {
    return 'Hol insgesamt $target Punkte';
  }

  @override
  String missionDailyPuzzles(int target) {
    return 'Schaffe $target Tagesrätsel';
  }

  @override
  String get weeklyTitle => 'Wochenziel';

  @override
  String weeklyDaysLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Noch $n Tage', one: 'Noch 1 Tag');
    return '$_temp0';
  }

  @override
  String get weeklyLastDay => 'Letzter Tag';

  @override
  String weeklyReward(int xp, int n) {
    return '+$xp XP · $n von jedem Power-up';
  }

  @override
  String get weeklyDone => 'Wochenziel geschafft';

  @override
  String rewardBoardShort(String name) {
    return 'Feld $name';
  }

  @override
  String get boardStyle => 'Spielfeld-Oberfläche';

  @override
  String get boardPlain => 'Schlicht';

  @override
  String get boardFelt => 'Filz';

  @override
  String get boardGrain => 'Holz';

  @override
  String get boardMarble => 'Marmor';

  @override
  String levelUpUnlock(int level, String reward) {
    return 'Level $level · $reward freigeschaltet';
  }

  @override
  String get achievementsTitle => 'Erfolge';

  @override
  String achievementsCount(int a, int b) {
    return '$a/$b';
  }

  @override
  String achievementUnlocked(String name) {
    return 'Erfolg: $name';
  }

  @override
  String get achWords => 'Wortmeister';

  @override
  String get achUnique => 'Sammler';

  @override
  String get achLength => 'Langer Atem';

  @override
  String get achCombo => 'Kombo-Künstler';

  @override
  String get achScore => 'Punktejäger';

  @override
  String get achMoveStreak => 'Serienmeister';

  @override
  String get achClears => 'Blitzblank';

  @override
  String get achGames => 'Stammgast';

  @override
  String get achRare => 'Seltener Buchstabe';

  @override
  String get achDaily => 'Täglich dabei';

  @override
  String achWordsDesc(int n) {
    return 'Bilde $n Wörter';
  }

  @override
  String achUniqueDesc(int n) {
    return 'Finde $n verschiedene Wörter';
  }

  @override
  String achLengthDesc(int n) {
    return 'Bilde ein Wort mit $n Buchstaben';
  }

  @override
  String achComboDesc(int n) {
    return 'Lass $n Wörter in einem Zug platzen';
  }

  @override
  String achScoreDesc(int n) {
    return 'Hol $n Punkte in einem Spiel';
  }

  @override
  String achMoveStreakDesc(int n) {
    return 'Erreiche eine Serie von $n Zügen';
  }

  @override
  String achClearsDesc(int n) {
    return 'Räum das ganze Feld $n-mal leer';
  }

  @override
  String achGamesDesc(int n) {
    return 'Beende $n Spiele';
  }

  @override
  String achRareDesc(String letters) {
    return 'Bilde ein Wort mit $letters';
  }

  @override
  String achDailyDesc(int n) {
    return 'Schaffe $n Tagesrätsel';
  }

  @override
  String get doubleXp => '2× XP';

  @override
  String get doubleXpA11y => 'Verdopple deine XP';

  @override
  String get xpDoubledLabel => 'XP ×2';

  @override
  String streakLostTitle(int n) {
    return 'Deine Serie von $n Tagen ist gerissen';
  }

  @override
  String get streakLostBody => 'Du kannst sie zurückholen, bevor du das heutige Rätsel spielst.';

  @override
  String get streakRepairFree => 'Serie retten';

  @override
  String streakRepaired(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n Tage', one: '1 Tag');
    return 'Deine Serie ist zurück: $_temp0';
  }

  @override
  String get giftChip => 'Geschenk';

  @override
  String get giftTitle => 'Tagesgeschenk';

  @override
  String giftGot(int n, String name) {
    return '+$n $name';
  }

  @override
  String get giftDoubleFree => 'Noch eins erhalten';

  @override
  String get giftTomorrow => 'Morgen wartet ein neues Geschenk auf dich.';

  @override
  String get giftPremiumDouble => 'Premium: doppelt';

  @override
  String get adTag => 'Werbung';

  @override
  String get adA11y => 'zeigt Werbung';

  @override
  String get premiumTag => 'Premium';

  @override
  String get premiumA11y => 'sofort mit Premium';

  @override
  String premiumWelcome(int n) {
    return 'Premium-Willkommensgeschenk: $n von jedem Power-up';
  }

  @override
  String get rewardNotReady => 'Gerade nicht bereit. Versuch es gleich noch mal.';

  @override
  String refillTitle(String name) {
    return '$name aufgebraucht';
  }

  @override
  String refillGift(int n, String name) {
    return 'Dein Tagesgeschenk ist bereit: +$n $name';
  }

  @override
  String refillFreeLeft(int n) {
    return 'Heute noch $n';
  }

  @override
  String refillPremium(int n) {
    return 'Premium: deine $n Gratis-Power-ups am Tag ohne Werbung';
  }

  @override
  String a11yPowerupEmpty(String name) {
    return '$name: keine mehr. Tippen, um mehr zu bekommen.';
  }

  @override
  String get wordLanguage => 'Wortsprache';

  @override
  String get wordLanguageDesc =>
      'Buchstaben, Wörterbuch, Tagesrätsel und Wortsammlung nutzen alle diese Sprache. Ein laufendes Spiel endet in seiner eigenen Sprache.';

  @override
  String get introLanguage => 'In welcher Sprache sollen die Wörter sein?';

  @override
  String get orWord => 'oder';

  @override
  String get aboutDictionaryEn =>
      'Englisches Wörterbuch: abgeleitet aus den Wortlisten SCOWL (© Kevin Atkinson) und 12dicts (Alan Beale). Details auf der Lizenzseite.';

  @override
  String get aboutDictionaryDe =>
      'Deutsches Wörterbuch: abgeleitet aus der Wortliste german-wordlist (enz, CC0); häufige Wörter aus FrequencyWords (Hermit Dave, CC BY-SA 4.0). Details auf der Lizenzseite.';

  @override
  String unlockStreakDays(int n) {
    return '$n Tage Serie';
  }

  @override
  String continueNearRecord(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Noch $n Punkte', one: 'Noch 1 Punkt');
    return '$_temp0 bis zum Rekord · leert die 2 vollsten Reihen';
  }

  @override
  String get continueClears => 'leert die 2 vollsten Reihen';

  @override
  String get nextRunPacks => 'Starte die nächste Runde mit Power-ups';

  @override
  String streakRepairHome(int n) {
    return 'Du kannst deine $n-Tage-Serie noch retten';
  }

  @override
  String get notifChannelName => 'Tagesrätsel';

  @override
  String get notifChannelDesc => 'Erinnerungen an Tagesrätsel und Serie';

  @override
  String get praise6 => 'Super!';

  @override
  String get praise7 => 'Fantastisch!';

  @override
  String get praise8 => 'Legendär!';

  @override
  String get newWordTag => 'Neu';

  @override
  String previousBest(int n, int gain) {
    return 'Vorher $n · +$gain';
  }
}
