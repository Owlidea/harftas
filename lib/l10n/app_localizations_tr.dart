// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class L10nTr extends L10n {
  L10nTr([String locale = 'tr']) : super(locale);

  @override
  String get play => 'Oyna';

  @override
  String get continueGame => 'Devam Et';

  @override
  String get daily => 'Günlük Bulmaca';

  @override
  String dailyStreakChip(int count) {
    return '$count gün';
  }

  @override
  String get dailyDoneChip => 'Bugünkü tamam';

  @override
  String get wordbook => 'Defter';

  @override
  String get missions => 'Görevler';

  @override
  String get settings => 'Ayarlar';

  @override
  String get stats => 'İstatistikler';

  @override
  String get store => 'Mağaza';

  @override
  String get loading => 'Sözlük hazırlanıyor…';

  @override
  String get loadError => 'Sözlük yüklenemedi.';

  @override
  String get retry => 'Tekrar dene';

  @override
  String get back => 'Geri';

  @override
  String get close => 'Kapat';

  @override
  String get cancel => 'Vazgeç';

  @override
  String get ok => 'Tamam';

  @override
  String get dash => '—';

  @override
  String get score => 'Skor';

  @override
  String get best => 'En iyi';

  @override
  String get lastWordLabel => 'Son kelime';

  @override
  String a11yLastWord(String word, int points) {
    return 'Son kelime: $word, +$points';
  }

  @override
  String streakMultiplier(String mult) {
    return 'Seri ×$mult';
  }

  @override
  String handOf(int n, int total) {
    return 'El $n/$total';
  }

  @override
  String get pause => 'Duraklat';

  @override
  String get powerupRefresh => 'Yenile';

  @override
  String get powerupJoker => 'Joker';

  @override
  String get powerupHammer => 'Çekiç';

  @override
  String get powerupRefreshDesc => 'Eldeki blokları yeni bir elle değiştirir.';

  @override
  String get powerupJokerDesc => 'Boş bir hücreye istediğin harfi koyar (0 puan).';

  @override
  String get powerupHammerDesc => 'Seçtiğin tek hücreyi siler.';

  @override
  String get dailyNoPowerups => 'Günlük bulmacada güçlendirici yok — herkes için adil.';

  @override
  String get jokerPickCell => 'Joker için boş bir hücreye dokun';

  @override
  String get jokerPickLetter => 'Harf seç';

  @override
  String get hammerPickCell => 'Silmek için dolu bir hücreye dokun';

  @override
  String get noPowerupLeft => 'Bu güçlendiriciden kalmadı';

  @override
  String get stuckTitle => 'Yer kalmadı';

  @override
  String get stuckBody => 'Bir güçlendirici kullanarak devam edebilirsin.';

  @override
  String stuckStakeNew(int score) {
    return 'Yeni rekorun tehlikede: $score puan';
  }

  @override
  String stuckStakeScore(int score) {
    return '$score puanın tehlikede';
  }

  @override
  String stuckUse(String name) {
    return '$name kullan';
  }

  @override
  String get stuckOr => 'ya da';

  @override
  String stuckScoreLine(int score, int best) {
    return 'Skor $score / Rekor $best';
  }

  @override
  String get endGame => 'Oyunu bitir';

  @override
  String wordPoints(int points) {
    return '+$points';
  }

  @override
  String comboLabel(int n) {
    return 'Kombo ×$n';
  }

  @override
  String get boardCleared => 'Izgara temiz! +100';

  @override
  String get paused => 'Duraklatıldı';

  @override
  String get resume => 'Devam';

  @override
  String get restart => 'Yeniden başlat';

  @override
  String get restartConfirmTitle => 'Yeniden başlatılsın mı?';

  @override
  String get restartConfirmBody => 'Bu oyundaki skorun kaybolacak.';

  @override
  String get mainMenu => 'Ana menü';

  @override
  String get sound => 'Ses';

  @override
  String get music => 'Müzik';

  @override
  String get haptics => 'Titreşim';

  @override
  String get gameOver => 'Oyun bitti';

  @override
  String get dailyComplete => 'Bugünkü bulmaca tamam';

  @override
  String get newRecord => 'Yeni rekor!';

  @override
  String get wordsBuilt => 'Kelime';

  @override
  String get bestWord => 'En iyi kelime';

  @override
  String xpGained(int xp) {
    return '+$xp XP';
  }

  @override
  String get playAgain => 'Tekrar Oyna';

  @override
  String get continueFree => 'Devam Et';

  @override
  String get continueHint => 'En dolu 2 satır temizlenir. Oyun başına bir kez.';

  @override
  String get share => 'Paylaş';

  @override
  String levelUp(int level) {
    return 'Seviye $level!';
  }

  @override
  String newWordsAdded(int n) {
    return '$n yeni kelime deftere eklendi';
  }

  @override
  String get missionCompleted => 'Görev tamam';

  @override
  String unlockedTheme(String name) {
    return 'Yeni tema açıldı: $name';
  }

  @override
  String unlockedTileStyle(String name) {
    return 'Yeni karo stili: $name';
  }

  @override
  String earnedPowerup(String name) {
    return '+1 $name';
  }

  @override
  String streakBadge(int days) {
    return '$days günlük seri rozeti!';
  }

  @override
  String get shieldUsedToast => 'Seri koruman kullanıldı, serin devam ediyor.';

  @override
  String get moves => 'Hamle';

  @override
  String get today => 'Bugün';

  @override
  String get startDaily => 'Başla';

  @override
  String get continueDaily => 'Kaldığın yerden devam et';

  @override
  String get dailyRules => 'Herkes aynı blokları görür. Günde tek deneme, güçlendirici yok.';

  @override
  String todayResult(int score, int words) {
    return '$score puan · $words kelime';
  }

  @override
  String nextPuzzleIn(int hours, int minutes) {
    return 'Yeni bulmaca $hours sa $minutes dk sonra';
  }

  @override
  String get streakCurrent => 'Seri';

  @override
  String get streakBest => 'En iyi';

  @override
  String daysUnit(int n) {
    return '$n gün';
  }

  @override
  String get shieldAvailable => 'Bu ay 1 seri koruma hakkın var.';

  @override
  String get shieldUsed => 'Bu ayın seri koruması kullanıldı.';

  @override
  String nextBadge(int n) {
    return 'Sıradaki rozet: $n gün';
  }

  @override
  String get calendarEmpty => 'Henüz günlük bulmaca çözmedin. İlk sonucun burada görünecek.';

  @override
  String get weekdaysShort => 'Pzt,Sal,Çar,Per,Cum,Cmt,Paz';

  @override
  String get monthNames => 'Ocak,Şubat,Mart,Nisan,Mayıs,Haziran,Temmuz,Ağustos,Eylül,Ekim,Kasım,Aralık';

  @override
  String dayMonthYear(int day, String month, int year) {
    return '$day $month $year';
  }

  @override
  String shareText(String app, String date, int score, int words, int longest, int streak, String url) {
    return '$app · $date\nSkor $score · $words kelime · en uzun $longest harf\nSeri: $streak gün\n$url';
  }

  @override
  String get shareCardLongest => 'En uzun kelime';

  @override
  String lettersUnit(int n) {
    return '$n harf';
  }

  @override
  String get wordbookTitle => 'Kelime Defteri';

  @override
  String wordbookTotal(int n) {
    return '$n farklı kelime';
  }

  @override
  String lettersGroup(int n) {
    return '$n harfli';
  }

  @override
  String timesBuilt(int n) {
    return '$n kez';
  }

  @override
  String firstBuilt(String date) {
    return 'İlk: $date';
  }

  @override
  String get recordLongest => 'En uzun';

  @override
  String get recordHighest => 'En yüksek puanlı';

  @override
  String get wordbookEmpty => 'Defterin boş. Kurduğun her kelime burada toplanır.';

  @override
  String get missionsTitle => 'Görevler';

  @override
  String levelN(int n) {
    return 'Seviye $n';
  }

  @override
  String xpProgress(int a, int b) {
    return '$a / $b XP';
  }

  @override
  String missionWordsOfLength(int length, int target) {
    return 'En az $length harfli $target kelime kur';
  }

  @override
  String missionCombo(int target) {
    return 'Tek hamlede 2 kelime patlat · $target kez';
  }

  @override
  String missionLetter(String letter, int target) {
    return 'İçinde $letter geçen $target kelime kur';
  }

  @override
  String missionScore(int target) {
    return 'Tek oyunda $target puan yap';
  }

  @override
  String missionStreak(int target) {
    return '$target hamlelik seri yap';
  }

  @override
  String get missionClear => 'Izgarayı tamamen boşalt';

  @override
  String missionNoPowerups(int target) {
    return 'Güçlendirici kullanmadan $target puan yap';
  }

  @override
  String missionDistinct(int target) {
    return 'Bir oyunda $target farklı kelime kur';
  }

  @override
  String missionReward(int xp, String powerup) {
    return '+$xp XP · 1 $powerup';
  }

  @override
  String get missionsReset => 'Görevler her gece yarısı yenilenir.';

  @override
  String get done => 'Tamam';

  @override
  String get levelRewardsTitle => 'Seviye ödülleri';

  @override
  String get statsTitle => 'İstatistikler';

  @override
  String get statBestScore => 'En yüksek skor';

  @override
  String get statGames => 'Toplam oyun';

  @override
  String get statWords => 'Toplam kelime';

  @override
  String get statAvgLength => 'Ortalama kelime uzunluğu';

  @override
  String get statBestStreak => 'En iyi hamle serisi';

  @override
  String get statMostBuilt => 'En çok kurulan kelime';

  @override
  String get statDailyBest => 'En uzun günlük seri';

  @override
  String get statLevel => 'Seviye';

  @override
  String get statsEmpty => 'İlk oyunundan sonra istatistiklerin burada.';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get sectionSound => 'Ses ve his';

  @override
  String get sectionLook => 'Görünüm';

  @override
  String get sectionPlay => 'Oynanış';

  @override
  String get sectionAbout => 'Destek ve hakkında';

  @override
  String get theme => 'Tema';

  @override
  String get themeModeSystem => 'Sistem';

  @override
  String get themeModeLight => 'Açık';

  @override
  String get themeModeDark => 'Koyu';

  @override
  String get appearance => 'Görünüm modu';

  @override
  String get tileStyle => 'Karo stili';

  @override
  String get colorBlind => 'Renk körlüğü paleti';

  @override
  String get colorBlindDesc => 'Mavi–turuncu vurgu; bilgi ayrıca şekille de verilir.';

  @override
  String get leftHanded => 'Sol el düzeni';

  @override
  String get leftHandedDesc => 'Güçlendiriciler ve duraklat düğmesi sola alınır.';

  @override
  String get notifications => 'Bildirimler';

  @override
  String get notificationsDesc => 'Günlük bulmaca ve seri hatırlatmaları.';

  @override
  String get howToPlay => 'Nasıl oynanır';

  @override
  String get replayTutorial => 'Öğreticiyi tekrar oyna';

  @override
  String get restorePurchases => 'Satın almaları geri yükle';

  @override
  String get restoreDone => 'Satın almalar kontrol edildi.';

  @override
  String get privacy => 'Gizlilik';

  @override
  String get privacyOptions => 'Reklam izin tercihleri';

  @override
  String get about => 'Hakkında ve lisanslar';

  @override
  String get locked => 'Kilitli';

  @override
  String unlockAtLevel(int n) {
    return 'Açılır: Seviye $n';
  }

  @override
  String unlockAtStreak(int n) {
    return 'Açılır: $n günlük seri';
  }

  @override
  String get themeClassic => 'Klasik';

  @override
  String get themeOlive => 'Zeytin';

  @override
  String get themeLavender => 'Lavanta';

  @override
  String get themeAmber => 'Kehribar';

  @override
  String get themeDawn => 'Şafak';

  @override
  String get themeSea => 'Deniz';

  @override
  String get themeMidnight => 'Gece Yarısı';

  @override
  String get themeRoyal => 'Kraliyet';

  @override
  String get tileClassic => 'Klasik';

  @override
  String get tileSoft => 'Yumuşak';

  @override
  String get tileSharp => 'Keskin';

  @override
  String get tileGrain => 'Ahşap damar';

  @override
  String get tileMarble => 'Mermer';

  @override
  String get aboutTitle => 'Hakkında';

  @override
  String aboutVersion(String v) {
    return 'Sürüm $v';
  }

  @override
  String get aboutDictionary =>
      'Türkçe sözlük: Zemberek-NLP sözlük verisinden türetildi (Apache License 2.0, © Ahmet A. Akın, Mehmet D. Akın). Yaygın kelime listesi Zemberek-NLP frekans listesinden alındı.';

  @override
  String get aboutLicenses => 'Açık kaynak lisansları';

  @override
  String get storeTitle => 'Mağaza';

  @override
  String get packSmall => 'Küçük güçlendirici paketi';

  @override
  String get packLarge => 'Büyük güçlendirici paketi';

  @override
  String packDesc(int n) {
    return 'Her güçlendiriciden $n adet';
  }

  @override
  String get buy => 'Satın al';

  @override
  String get storeUnavailable => 'Mağaza şu an kullanılamıyor. Daha sonra tekrar dene.';

  @override
  String get yourPowerups => 'Güçlendiricilerin';

  @override
  String tutorialStep1(String start, String letter, String word) {
    return 'Bloğu sürükle ve boşluğa bırak: “$start” + “$letter” = $word';
  }

  @override
  String get tutorialStep2 => 'Kelimeler yukarıdan aşağıya da okunur.';

  @override
  String get tutorialStep3 => 'Tek hamlede iki kelime kur — kombo!';

  @override
  String get tutorialStep4 => 'Takıldığında güçlendiriciler yardım eder. Çekiç ile işaretli hücreyi sil.';

  @override
  String tutorialStepOf(int n) {
    return '$n/4';
  }

  @override
  String get tutorialSkip => 'Atla';

  @override
  String get tutorialGreat => 'Harika!';

  @override
  String get tutorialDone => 'Hazırsın!';

  @override
  String get tutorialStart => 'Oynamaya başla';

  @override
  String get notifAskTitle => 'Günlük bulmacayı kaçırma';

  @override
  String get notifAskBody => 'Yeni bulmaca hazır olduğunda ya da serin bozulmak üzereyken haber verelim mi?';

  @override
  String get notifAllow => 'Haber ver';

  @override
  String get notifDeny => 'Şimdi değil';

  @override
  String get notifDailyTitle => 'Günlük bulmaca hazır';

  @override
  String get notifDailyBody => 'Bugünün blokları seni bekliyor.';

  @override
  String get notifStreakTitle => 'Serin bozulmak üzere';

  @override
  String notifStreakBody(int n) {
    return '$n günlük serini korumak için bugünkü bulmacayı çöz.';
  }

  @override
  String a11yCell(int row, int col, String letter) {
    return 'Satır $row, sütun $col: $letter';
  }

  @override
  String a11yEmptyCell(int row, int col) {
    return 'Satır $row, sütun $col: boş';
  }

  @override
  String a11yBoard(int filled) {
    return 'Oyun ızgarası, $filled dolu hücre';
  }

  @override
  String a11yPiece(int n, String letters) {
    return '$n hücreli blok: $letters. Sürükleyip ızgaraya bırak.';
  }

  @override
  String get a11yPlaced => 'Yerleştirildi';

  @override
  String a11yPowerup(String name, int count) {
    return '$name, $count adet';
  }

  @override
  String a11yScore(int score) {
    return 'Skor $score';
  }

  @override
  String get genericError => 'Bir şeyler ters gitti.';

  @override
  String get emptyHand => 'Yeni el geliyor…';

  @override
  String get introNext => 'İleri';

  @override
  String get introStart => 'Öğreticiyle başla';

  @override
  String get introGotIt => 'Anladım';

  @override
  String get introSkip => 'Atla';

  @override
  String introPage(int n, int total) {
    return 'Sayfa $n / $total';
  }

  @override
  String get introHelp => 'Nasıl oynanır';

  @override
  String get intro1Title => 'Amaç: kelime kur, patlat';

  @override
  String get intro1Body =>
      'Alttan gelen harfli blokları 8×8 ızgaraya yerleştir. Bir kelime oluştuğu anda harfleri patlar ve puan kazanırsın. Izgarada yer açık tuttukça oyun sürer — hedefin en yüksek skoru yapmak.';

  @override
  String get intro2Title => 'Kelimeler nasıl okunur?';

  @override
  String get intro2Body =>
      'Harfler yalnızca soldan sağa ve yukarıdan aşağıya okunur; en az 3 harf gerekir. Yatay ve dikey iki kelime aynı harfi paylaşabilir.';

  @override
  String get dictNoteTr =>
      'Sözlükte temel biçimler var: KALEM, ARABA, GELMEK gibi — EVLER ya da GELDİ gibi çekimli hâller sayılmaz.';

  @override
  String get dictNoteEn => 'İngilizce sözlükte çoğul ve çekimli hâller de sayılır: CATS, WALKED gibi.';

  @override
  String get dictNoteDe =>
      'Almanca sözlükte çoğul ve çekimli hâller de sayılır: HÄUSER, GING gibi. ß, SS olarak yazılır.';

  @override
  String get intro3Title => 'Puan ve çarpanlar';

  @override
  String get intro3Body =>
      'Her harfin puanı karonun köşesinde yazar. Uzun kelimeler katlanır: 4 harf ×2, 5 harf ×3, 6 harf ×4… 8 harf ×6. Tek hamlede birden çok kelime kombo yapar; art arda kelime kurarsan seri çarpanın büyür. Izgarayı tamamen boşaltırsan +100.';

  @override
  String get intro4Title => 'Oyun ne zaman biter?';

  @override
  String get intro4Body =>
      'Elinde her seferinde 3 blok olur ve bloklar döndürülemez. Hiçbiri ızgaraya sığmazsa oyun biter — o yüzden yerleştirirken ileriyi düşün. Takılırsan Yenile, Joker ve Çekiç güçlendiricileri yardım eder. Her gün herkes için aynı olan bir Günlük Bulmaca da seni bekler.';

  @override
  String get homeTagline => 'Blokları diz, kelimeyi patlat';

  @override
  String get playSubNew => 'Yeni oyun';

  @override
  String playSubContinue(int score) {
    return 'Skor $score · kaldığın yerden';
  }

  @override
  String get dailyReadySub => 'Bugünün bulmacası hazır';

  @override
  String dailyDoneSub(int score) {
    return 'Tamamlandı · $score puan';
  }

  @override
  String bestChip(int n) {
    return 'En iyi $n';
  }

  @override
  String nextGoalRecord(int n) {
    return 'Rekora $n puan kaldı';
  }

  @override
  String nextGoalLevel(int n, int xp) {
    return 'Seviye $n için $xp XP kaldı';
  }

  @override
  String nextGoalMission(String text) {
    return 'Görev: $text';
  }

  @override
  String get monthShort => 'OCA,ŞUB,MAR,NİS,MAY,HAZ,TEM,AĞU,EYL,EKİ,KAS,ARA';

  @override
  String get selected => 'Seçili';

  @override
  String get dailyTodayTitle => 'Bugünün bulmacası';

  @override
  String timeLeft(int hours, int minutes) {
    return '$hours sa $minutes dk';
  }

  @override
  String get ruleSame => 'Herkese aynı';

  @override
  String get ruleOnce => 'Tek deneme';

  @override
  String get ruleNoPowerups => 'Güçlendirici yok';

  @override
  String dailyProgress(int n, int total, int score) {
    return 'El $n/$total · $score puan';
  }

  @override
  String get dailyStartSub => 'Yaklaşık 3 dakika';

  @override
  String get dailyContinueSub => 'Kaldığın yerden';

  @override
  String streakToNext(int days, int left) {
    return '$days günlük rozete $left gün kaldı';
  }

  @override
  String get allBadges => 'Tüm seri rozetleri açıldı!';

  @override
  String get lastSevenDays => 'Son 7 gün';

  @override
  String get streakTitle => 'Serin';

  @override
  String get calendarHint => 'Çözdüğün günler burada renklenir.';

  @override
  String get storeHeroTitle => 'Her ödül anında';

  @override
  String get storeHeroSub => 'Tek seferlik · hep senin';

  @override
  String get storeBenefit1 => 'Reklam yok: Devam Et, 2× XP, seri kurtarma ve hediye tek dokunuşla';

  @override
  String get storeBenefit2 => 'Günlük hediyen her gün iki kat';

  @override
  String storeBenefit3(int n) {
    return 'Günlük $n ücretsiz güçlendirici reklamsız ve anında';
  }

  @override
  String storeBenefit4(int n) {
    return 'Sana özel Kraliyet teması ve hoş geldin hediyesi: her güçlendiriciden $n';
  }

  @override
  String get storeOwnedTitle => 'Premium sende';

  @override
  String get storeOwnedSub => 'Desteğin için teşekkürler.';

  @override
  String get packSmallShort => 'Küçük paket';

  @override
  String get packLargeShort => 'Büyük paket';

  @override
  String packTotal(int n) {
    return '$n güçlendirici';
  }

  @override
  String packEachShort(int n) {
    return 'her birinden $n';
  }

  @override
  String get packBestValue => 'En avantajlı';

  @override
  String packPerUnit(String price) {
    return 'tanesi $price';
  }

  @override
  String packGranted(int n) {
    return 'Paket eklendi: her birinden +$n';
  }

  @override
  String get purchasePending => 'Ödeme onay bekliyor; onaylanınca eklenecek.';

  @override
  String get purchaseRecovered => 'Bekleyen satın alman eklendi.';

  @override
  String get packsTitle => 'Güçlendirici paketleri';

  @override
  String get freeTitle => 'Ücretsiz güçlendirici';

  @override
  String get storeFootnote =>
      'Ödemeler App Store / Google Play hesabın üzerinden alınır. Abonelik yoktur; tüm satın almalar tek seferliktir.';

  @override
  String get storeMobileOnly =>
      'Satın almalar Harf Kombo\'nun iOS ve Android uygulamasında. Web sürümünde oyunun tamamı ücretsiz oynanır.';

  @override
  String get privacyFullPolicy => 'Gizlilik politikasının tamamı';

  @override
  String get privacyHeadline => 'Neyi neden kullanıyoruz';

  @override
  String get privacyIntro =>
      'Hesap açman gerekmez. Oyun verilerin cihazında kalır; reklam ve satın almalar için sınırlı veri işlenir.';

  @override
  String get privacyFactAccountTitle => 'Hesap yok';

  @override
  String get privacyFactAccountBody => 'Ad, e-posta, telefon numarası ya da konum istenmez.';

  @override
  String get privacyFactLocalTitle => 'Yalnızca bu cihazda';

  @override
  String get privacyFactLocalBody => 'Skorların, ilerlemen ve kelime defterin bu cihazda saklanır.';

  @override
  String get privacyFactAdsTitle => 'Reklamlar';

  @override
  String get privacyFactAdsBody =>
      'Reklam asla kendiliğinden açılmaz; yalnızca isteğe bağlı bir bonusu sen seçtiğinde oynar. Google AdMob ve iş ortakları Unity Ads ile Meta Audience Network bunun için reklam kimliğini ve cihaz bilgisini işleyebilir. Kişiselleştirilmiş reklamı reddedebilirsin.';

  @override
  String get privacyFactPurchasesTitle => 'Satın almalar';

  @override
  String get privacyFactPurchasesBody =>
      'Ödemeyi Apple veya Google alır; ödeme bilgini görmeyiz. RevenueCat satın almanı doğrular ve anonim bir kimlikle saklar.';

  @override
  String get privacyManage => 'Yönet';

  @override
  String get privacyOptionsSub => 'İzinleri gör ya da değiştir';

  @override
  String get privacyFullPolicySub => 'Tarayıcıda açılır';

  @override
  String get supportTitle => 'Destek ekibine yaz';

  @override
  String get reportAd => 'Uygunsuz bir reklamı bildir';

  @override
  String get reportAdSub => 'Ne gördüğünü kısaca yaz, inceleyelim.';

  @override
  String get reportAdSubject => 'Reklam bildirimi';

  @override
  String supportEmailCopied(String email) {
    return 'Posta uygulaması açılamadı. Adres kopyalandı: $email';
  }

  @override
  String get contactSupport => 'Destek: bize yazın';

  @override
  String get ruleSameSub => 'Herkes aynı bulmacayı çözer';

  @override
  String get ruleOnceSub => 'Günde bir kez oynanır';

  @override
  String get ruleNoPowerupsSub => 'Güçlendirici kullanılmaz';

  @override
  String get storePremium => 'Harf Kombo Premium';

  @override
  String get freeCtaNoAds => 'Al';

  @override
  String freeSubToday(String name, int n) {
    return '+1 $name · bugün $n hak kaldı';
  }

  @override
  String get freeBackTomorrow => 'Bugünlük bitti, yarın yenilenir';

  @override
  String get missionsToday => 'Günün görevleri';

  @override
  String missionsDoneCount(int a, int b) {
    return '$a/$b tamamlandı';
  }

  @override
  String missionsRenewIn(String time) {
    return '$time sonra yenilenir';
  }

  @override
  String get nextReward => 'Sonraki ödül';

  @override
  String rewardThemeShort(String name) {
    return '$name teması';
  }

  @override
  String rewardTileShort(String name) {
    return '$name karolar';
  }

  @override
  String xpToNext(int xp) {
    return 'Sonraki seviyeye $xp XP';
  }

  @override
  String get ruleSameTitle => 'Aynı harfler';

  @override
  String get ruleSkillTitle => 'Saf beceri';

  @override
  String missionScoreTotal(int target) {
    return 'Toplam $target puan topla';
  }

  @override
  String missionDailyPuzzles(int target) {
    return '$target günlük bulmaca tamamla';
  }

  @override
  String get weeklyTitle => 'Haftalık hedef';

  @override
  String weeklyDaysLeft(int n) {
    return '$n gün kaldı';
  }

  @override
  String get weeklyLastDay => 'Son gün';

  @override
  String weeklyReward(int xp, int n) {
    return '+$xp XP · her güçlendiriciden $n';
  }

  @override
  String get weeklyDone => 'Haftalık hedef tamam';

  @override
  String rewardBoardShort(String name) {
    return '$name zemin';
  }

  @override
  String get boardStyle => 'Tahta zemini';

  @override
  String get boardPlain => 'Düz';

  @override
  String get boardFelt => 'Keçe';

  @override
  String get boardGrain => 'Ahşap';

  @override
  String get boardMarble => 'Mermer';

  @override
  String levelUpUnlock(int level, String reward) {
    return 'Seviye $level · $reward açıldı';
  }

  @override
  String get achievementsTitle => 'Başarımlar';

  @override
  String achievementsCount(int a, int b) {
    return '$a/$b';
  }

  @override
  String achievementUnlocked(String name) {
    return 'Başarım: $name';
  }

  @override
  String get achWords => 'Kelime Ustası';

  @override
  String get achUnique => 'Koleksiyoncu';

  @override
  String get achLength => 'Uzun Soluk';

  @override
  String get achCombo => 'Kombocu';

  @override
  String get achScore => 'Skor Avcısı';

  @override
  String get achMoveStreak => 'Seri Ustası';

  @override
  String get achClears => 'Tertemiz';

  @override
  String get achGames => 'Müdavim';

  @override
  String get achRare => 'Nadir Harf';

  @override
  String get achDaily => 'Günlük Sadık';

  @override
  String achWordsDesc(int n) {
    return '$n kelime kur';
  }

  @override
  String achUniqueDesc(int n) {
    return '$n farklı kelime bul';
  }

  @override
  String achLengthDesc(int n) {
    return '$n harfli bir kelime kur';
  }

  @override
  String achComboDesc(int n) {
    return 'Tek hamlede $n kelime patlat';
  }

  @override
  String achScoreDesc(int n) {
    return 'Bir oyunda $n puan yap';
  }

  @override
  String achMoveStreakDesc(int n) {
    return '$n hamlelik seri yap';
  }

  @override
  String achClearsDesc(int n) {
    return 'Izgarayı $n kez tamamen boşalt';
  }

  @override
  String achGamesDesc(int n) {
    return '$n oyun bitir';
  }

  @override
  String achRareDesc(String letters) {
    return '$letters içeren bir kelime kur';
  }

  @override
  String achDailyDesc(int n) {
    return '$n günlük bulmaca tamamla';
  }

  @override
  String get doubleXp => '2× XP';

  @override
  String get doubleXpA11y => 'XP\'yi ikiye katla';

  @override
  String get xpDoubledLabel => 'XP ×2';

  @override
  String streakLostTitle(int n) {
    return '$n günlük serin bozuldu';
  }

  @override
  String get streakLostBody => 'Bugünün bulmacasını oynamadan önce geri alabilirsin.';

  @override
  String get streakRepairFree => 'Seriyi kurtar';

  @override
  String streakRepaired(int n) {
    return 'Serin geri geldi: $n gün';
  }

  @override
  String get giftChip => 'Hediye';

  @override
  String get giftTitle => 'Günlük hediye';

  @override
  String giftGot(int n, String name) {
    return '+$n $name';
  }

  @override
  String get giftDoubleFree => 'Bir tane daha al';

  @override
  String get giftTomorrow => 'Yarın yeni bir hediye seni bekliyor.';

  @override
  String get giftPremiumDouble => 'Premium: iki kat';

  @override
  String get adTag => 'Reklam';

  @override
  String get adA11y => 'reklam gösterilir';

  @override
  String get premiumTag => 'Premium';

  @override
  String get premiumA11y => 'Premium ile anında';

  @override
  String premiumWelcome(int n) {
    return 'Premium hoş geldin hediyen: her güçlendiriciden $n';
  }

  @override
  String get rewardNotReady => 'Şu an hazır değil. Birazdan tekrar dene.';

  @override
  String refillTitle(String name) {
    return '$name bitti';
  }

  @override
  String refillGift(int n, String name) {
    return 'Günlük hediyen hazır: +$n $name';
  }

  @override
  String refillFreeLeft(int n) {
    return 'Bugün $n hak kaldı';
  }

  @override
  String refillPremium(int n) {
    return 'Premium: günlük $n ücretsiz güçlendirici reklamsız ve anında';
  }

  @override
  String a11yPowerupEmpty(String name) {
    return '$name: kalmadı. Daha fazlası için dokun.';
  }

  @override
  String get wordLanguage => 'Kelime dili';

  @override
  String get wordLanguageDesc =>
      'Harfler, sözlük, Günlük Bulmaca ve Kelime Defteri bu dilde olur. Süren oyun kendi dilinde biter.';

  @override
  String get introLanguage => 'Kelimeler hangi dilde olsun?';

  @override
  String get orWord => 'veya';

  @override
  String get aboutDictionaryEn =>
      'İngilizce sözlük: SCOWL (© Kevin Atkinson) ve 12dicts (Alan Beale) kelime listelerinden türetildi. Ayrıntılar Lisanslar sayfasında.';

  @override
  String get aboutDictionaryDe =>
      'Almanca sözlük: german-wordlist (enz, CC0) kelime listesinden türetildi; yaygın kelimeler FrequencyWords\'ten (Hermit Dave, CC BY-SA 4.0). Ayrıntılar Lisanslar sayfasında.';

  @override
  String unlockStreakDays(int n) {
    return '$n gün seri';
  }

  @override
  String continueNearRecord(int n) {
    return 'Rekora $n puan kaldı · en dolu 2 satır temizlenir';
  }

  @override
  String get continueClears => 'en dolu 2 satır temizlenir';

  @override
  String get nextRunPacks => 'Bir sonraki oyuna güçlendiricilerle başla';

  @override
  String streakRepairHome(int n) {
    return '$n günlük serini hâlâ kurtarabilirsin';
  }

  @override
  String get notifChannelName => 'Günlük bulmaca';

  @override
  String get notifChannelDesc => 'Günlük bulmaca ve seri hatırlatmaları';

  @override
  String get praise6 => 'Harika!';

  @override
  String get praise7 => 'Muhteşem!';

  @override
  String get praise8 => 'Efsane!';

  @override
  String get newWordTag => 'Yeni';

  @override
  String previousBest(int n, int gain) {
    return 'Önceki $n · +$gain';
  }
}
