# Onaylanan Kararlar (2026-11-13)

Kaynak: ana spesifikasyon + başlangıç soruları 1–18 ("hepsi önerin gibi").

1. Oyunun adı **Harftaş** (2026-11-13). Paket/proje kimliği teknik olarak `harfblok` kalıyor (kullanıcıya görünmez); görünen ad `AppInfo.displayName`.
2. Teknoloji: Flutter (Dart), Flame yok. Oyun ekranı CustomPainter + Ticker.
3. Yazı tipi kullanıcıdan gelecek (OFL vb., 4 ağırlık). Gelene kadar sistem fontu.
4. Arayüz simgelerini kullanıcı verecek; o zamana kadar kodla çizilmiş yer tutucular.
5. Günlük bulmaca: el dizisi yalnızca `(tarih, elNo)` ile belirlenir, ızgaradan bağımsız.
   Kolaylaştırıcı yalnızca Klasik modda. Her el için ayrı RNG akışı: `hash(seed, handNo)`.
6. Günlük bulmacada sabit hamle sınırı (varsayılan 20 el = 60 blok), ayar dosyasında.
7. Sesli oranı: alt sınır `floor(0.4·n)`, üst sınır `ceil(0.6·n)`, en az 1 sesli.
8. "Nadir harf" = seyrek grup: G Ç H C P V Ö F Ğ J.
9. Ğ yalnızca solunda VE üstünde aynı bloktan hücre bulunan hücreye konur; tekli blokta Ğ yok.
10. Çakışma çözümü açgözlü: (uzunluk ↓, harf puanı ↓, konum ↑) sırala, çakışmayanları al.
11. Uzun geçersiz segment içindeki kelimeler sayılır; simülatör sonrası yeniden değerlendirilir.
12. v1 yalnızca yalın kökler; öğretici ve "Nasıl oynanır"da açıkça belirtilir. Çekimler Aşama 2 sonrası değerlendirilir.
13. Seri: ilk kelimeli hamle ×1.0, sonra her biri +0.1, üst sınır ×2.0. Yenile/Çekiç seriyi değiştirmez;
    Joker kelime kurarsa kelimeli hamle, kurmazsa nötr.
14. ~~XP eşiği seviye başına: N → N+1 için `round(500 · N^1.5)`.~~ **Karar 21 ile değişti:** `250 + 150·N`.
15. Günlük bulmacada ödüllü "Devam Et" yok.
16. Şekil seçimi: hücre sayısı (%15/35/35/15) → aile (eşit) → yön (eşit).
17. Sözlük: Zemberek-NLP (Apache-2.0, Aşama 1'de doğrulanacak). Yaygın liste frekans kaynağından
    otomatik çıkarılıp kullanıcı tarafından elle gözden geçirilecek; kaynak lisansı seçilirken bildirilecek.
18. Sol el düzeni: güçlendirici çubuğu ve duraklat aynalanır, sürükleme ofseti hafif sağa kayar.
19. Uygulama adı 21 Kasım 2026'da **Harftaş → Harf Kombo** oldu (kısa adların çoğu en az bir mağazada
    alınmıştı; "Harf Kombo" iki mağazada da boştu). Mağaza adı "Harf Kombo: Kelime Bulmaca". Paket
    kimliği `com.owlidea.harftas`, ürün kimlikleri ve barındırılan sayfa adresleri
    (`owlidea.github.io/harftas/…`) değişmedi; kullanıcıya görünmezler ve mağazalar bu adresleri tutuyor.
20. Uzunluk çarpanı 24 Kasım 2026'da sadeleşti: **her fazladan harf +1 çarpan** (3 harf ×1, 4 ×2, 5 ×3,
    6 ×4, 7 ×5, 8 ×6; eski değerler 4 ×1,5 · 5 ×2 · 6 ×3 · 7 ×4). Amaç 3 harfli kelime baskınlığına
    karşı uzun kelimeyi daha ödüllü kılmak. Simülatör (1000 oyun): oyun süresi değişmedi (62,4 hamle),
    ortalama skor yaygın-kelime botunda 382 → 401, tam-sözlük botunda 989 → 1028.
21. Seviye eğrisi 24 Kasım 2026'da değişti (karar 14'ün yerine): N → N+1 için **250 + 150·N** XP.
    Eski `round(500·N^1.5)` eğrisinde günde ~300 XP kazanan (3 oyun + günlük görevler) bir oyuncu
    5. seviyeye ~1 ayda, 10. seviyeye ~6 ayda, 20. seviyeye ~3 yılda ulaşıyordu; tema ve karo ödüllerinin
    çoğu pratikte hiç açılmıyordu. Yeni eğride aynı oyuncu: seviye 3 → 3. gün, 5 → 8. gün, 10 → 30. gün,
    15 → 2 ay, 20 → 3,5 ay. Mevcut profiller toplam XP'den yeniden hesaplanır; atlanan seviyelerin
    tema/karo/zemin ödülleri açılışta verilir (`Progression.syncLevelUnlocks`), güçlendiriciler verilmez.
22. Seviye ödülleri: 3 Yumuşak karo · 4 Keçe zemin · 5 Zeytin teması · 7 Ahşap zemin · 8 Keskin karo ·
    10 Lavanta teması · 12 Ahşap damar karo · 14 Mermer zemin · 15 Kehribar teması · 20 Mermer karo;
    diğer seviyeler güçlendirici. Tahta zeminleri gri tonlu dokudur, tema rengiyle çarpılır.
23. Haftalık hedef: Pazartesi–Pazar (İstanbul), herkese aynı, 7 hedeflik döngü; ödül 300 XP + her
    güçlendiriciden 1. Günlük görevlerden ayrı tutulur ve hafta bitince sıfırlanır.
24. Başarımlar: 10 tür, 24 kademe; ilerleme kalıcı istatistiklerden türetilir, yalnızca kazanılan
    kimlikler saklanır. Oyun sonunda verilir; ödül 100 / 200 / 400 XP (kademe I / II / III).
25. Ödüllü reklam yerleri (24 Kasım 2026). İlke: ~~zorunlu reklam sayısı artmaz~~ (**karar 34 ile değişti:**
    zorunlu reklam yok); yeni yerlerin hepsi oyuncunun kendi isteğiyle açtığı reklamlardır ve "Reklamsız oyna"
    (1.2'de Harf Kombo Premium) sahiplerinde reklamsız çalışır.
    - **2× XP:** oyun sonunda XP rakamının altında küçük düğme; oyun başına bir kez, en az 10 XP varsa.
    - **Seri kurtarma:** en az 3 günlük seri bozulduysa, son oyundan en çok 4 gün geçtiyse ve bugünün
      bulmacası oynanmadıysa; haftada en fazla bir kez. Ayda bir ücretsiz koruma hakkı aynen duruyor.
    - **Günlük hediye:** günde bir güçlendirici **ücretsiz** (tür her gün değişir); isteğe bağlı bir reklamla
      ikincisi verilir. Ana ekranda "Hediye" çipi, alınınca kaybolur.
26. Envanter kuralı: klasik oyun sürerken güçlendirici sayılarının sahibi oyundur. Oyun dışından gelen
    her güçlendirici (görev, seviye, haftalık ödül, satın alma, hediye) oyuna `GrantAction` olarak
    kaydedilir. Önceden bu ödüller bir sonraki hamlede oyunun eski sayılarıyla eziliyor, satın alınan
    paketler de süren oyuna devam edilince kayboluyordu.
    1.2 eki (24 Aralık 2026): oyun ekranı `AppModel.inventoryVersion`'ı dinler; oyun açıkken gelen
    güçlendirici (ör. oyun içinde alınan paket) hamle beklemeden oyuna geçer (`GameController.adoptGrants`);
    hamle çözülürken, blok sürüklenirken ya da hedef seçilirken akış bozulmaz. Açılışta kayıtlı klasik oyun
    geri yüklenene kadar gelen güçlendiriciler onu bekler: mağazanın teslim ettiği paketler sıraya alınır,
    oyuncunun o arada kazandıkları (günlük hediye, ücretsiz güçlendirici) profile hemen yazılır ve oyuna
    saklanır. Yükleme başarısız olursa bekleyenler "Tekrar dene"yi bekler; ana menü de kayıtlı oyun gelmeden
    oyun başlatmaz. Oyun sonu ekranındayken gelen güçlendirici (ör. 2× XP'nin seviye ödülü) "Devam Et" ile
    geri gelen oyuna eklenir.
27. Dosya kayıtları belge başına sıraya alınır (`FileBackend`). Üst üste binen iki yazma aynı geçici
    dosyayı paylaşıyor ve bozuk kayıt (dolayısıyla profil sıfırlanması) üretebiliyordu.
28. Küçük ekran güvencesi (25 Kasım 2026): 360×640 ve 375×667'de, en büyük yazı boyutuyla (1,35) ana
    ekranlar taşmaz; `test/ui/small_screen_test.dart` bunu her test çalışmasında doğrular. Oyun sonu
    paneli sığmadığında kayar; dar ve büyük yazılı ekranda alt tepsi biraz kısalır (parçalar tepsiye
    göre ölçeklenir).
29. Çok dilli kelime desteği, çekirdek (25 Kasım 2026; tasarım `docs/cok_dilli_tasarim.md`). Kelime dili
    (`WordLanguage`: Türkçe, İngilizce) denge ayarına bağlıdır (`BalanceConfig.language`); her dilin kendi
    sözlüğü (`assets/dict/{words,common}_<kod>.bin`) ve denge dosyası (`assets/config/balance_<kod>.json`)
    vardır. Harf kodları bütün diller için ortaktır (`Letters`): ilk 29 kod Türk alfabesidir ve eskisiyle
    aynıdır, başka dillerin harfleri yalnızca sona eklenir (şimdilik Q, W, X). Kelime anahtarı harf başına
    6 bit (en çok 63 harf; sözlük biçimi HBD3). Türkçe davranış değişmedi: aynı tohumlarla simülatörün
    klasik, günlük ve yaygın-kelime botu çıktıları değişiklikten önce ve sonra birebir aynı. Kayıtlı oyun
    dilini taşır (`lang`; yoksa `tr`), motor başka dildeki oyunu reddeder. İngilizcede aksanlar katlanır
    (CAFÉ → CAFE), harf puanları klasik İngilizce karo değerleridir; ağırlıklar ilk tahmindir ve
    simülatörle ayarlanacaktır.
30. İngilizce kelime dili (25 Kasım 2026). Sözlük SCOWL 2020.12.07 boyut ≤ 60 (Amerikan ve İngiliz
    yazımları birlikte; özel adlar, kısaltmalar, kesme işaretli biçimler yok), 3–8 harf: 40.814 kelime.
    Çoğul ve çekimli biçimler geçerlidir (Türkçedeki yalın kök kuralı İngilizcede yok). Yaygın kelimeler
    12dicts `2+2+3frq` sınıf 1–12 kökleri ve çekimleri: 10.207. Engel listesi küfür, cinsel terim ve
    aşağılayıcı sözleri (masum anlamı olsa da) dışarıda tutar. Harf puanları klasik İngilizce karo
    değerleri; sesli oranı %30–45 ve kolaylaştırma denemesi 1, böylece yaygın-kelime botu Türkçedeki
    kadar sürer (`docs/denge_raporu.md`). Görevler dillerden bağımsızdır; harf görevi oynanan dilde
    olmayan harfi o dilin harfine katlar (Ş → S). Rekor, günlük sonuç ve Kelime Defteri dil başına; seri,
    XP, seviye, görev ve başarımlar ortak. Arayüz dili kelime dilinden bağımsız, cihazdan seçilir.
31. İlk iOS sürümü (1.0) **yalnız iPhone** (25 Kasım 2026, `TARGETED_DEVICE_FAMILY = 1`). Arayüz iPad'de telefon
    genişliğinde ortalanıp 13″ ekranda küçük kalıyordu; iPad desteği yayından sonra eklenebilir ama
    kaldırılamaz. iPad kullanıcıları iPhone sürümünü uyumluluk penceresinde kurabilir; iPad ekran görüntüsü
    gerekmez. Büyük ekran düzeni ileride ayrıca yapılır.
32. Mağaza yerelleştirmesi (26 Kasım 2026): 1.0'da **oyun Türkçe kalır**, mağaza sayfaları Türkçe +
    İngilizce olur. App Store'da English (U.S.) ve English (U.K.), Play'de en-US; İngilizce sayfa oyunun
    Türkçe olduğunu açıkça söyler (görsel başlığı "Pop Turkish words", açıklamada "the game is in
    Turkish"). **Varsayılan/birincil dil Türkçe** kalır: çevirisi olmayan dillerde Türkçe sayfa görünür;
    oyun Türkçe bilgisi gerektirdiği için doğru kitle bu. iOS derlemesi dil olarak yalnız Türkçe beyan
    eder (`CFBundleLocalizations = tr`, `developmentRegion = tr`); önceden App Store dil satırında
    "English" görünecekti. Oyun içi İngilizce (`cok-dilli`, karar 29–30) 1.1'de gelir.
33. Almanca kelime dili ve 1.1 çok dilli sürüm (29 Kasım 2026, sahibinin onayıyla: kelime dilleri Türkçe +
    İngilizce + Almanca, arayüz dilleri de aynı üçü; başka cihaz dillerinde arayüz İngilizce). Almanca sözlük
    enz/german-wordlist (CC0), 3–8 harf: 127.598 kelime, çekimli biçimler geçerli; Ä Ö Ü ayrı harf (Ä yeni
    harf kodu 33, Ö Ü Türkçe kodlarını paylaşır), ß → SS, öteki aksanlar katlanır. Yaygın kelimeler
    FrequencyWords `de_50k` ilk 30.000 sıradan geçerli olanlar: 13.293 (CC BY-SA 4.0; uyarlanan liste
    `sozluk/de_common.txt` olarak GitHub Pages'te yayımlanır ve Lisanslar sayfasında anılır). Engel listesi
    `tool/dict/de/blocklist_de.txt` (anadili konuşanın gözden geçirmesi önerilir). Harf puanları klasik Almanca
    karo değerleri, ağırlıklar yaygın kelimelerdeki harf sıklığı; sesli %30–45, kolaylaştırma 1 (denge raporu).
    iOS dil beyanı tr + en + de. Mağaza: 20 App Store dili (`tool/store/translations.py`), her açıklama oyunun
    üç dilini söyler; ekran görüntüleri ve önizleme videosu dil başına (`docs/store/README.md`).
34. Zorunlu reklam yok (24 Aralık 2026, 1.2; ayrıntılar 25 Aralık 2026). Spec 12'nin geçiş reklamı kurallarının
    ve karar 25'teki "zorunlu reklam sayısı artmaz" ilkesinin yerine geçer.
    - **Kural:** reklam asla kendiliğinden açılmaz; yalnızca oyuncu adı yazılı bir ödüle dokunduğunda oynar.
      Oyun sonundaki geçiş reklamı (spec 12: üçüncü oturumdan sonra her üç klasik oyunda bir), profil sayacı ve
      iki geçiş birimi koddan kaldırıldı; birimler AdMob'da arşivlenir. Geçiş, ödüllü geçiş, uygulama açılışı,
      banner ve yerel reklam biçimlerinin geri gelmesini `test/app/no_forced_ads_test.dart` engeller. Hiçbir şey
      zamanlayıcıyla, sürükleme ya da hamle sırasında açılmaz; teklifler ve satın almalar da yalnızca bir
      dokunuştan sonra görünür, geri sayım ve sahte indirim yok.
    - **Yerleşimler ve sınırlar:** "Devam Et" (klasik oyun sonu, yer kalmadığında; oyun başına 1; günlük bulmacada
      ve öğreticide yok, karar 15), "2× XP" (oyun sonu, en az 10 XP; oyun başına 1), günlük hediyenin ikincisi
      (İstanbul gününde 1), seri kurtarma (haftada 1), ücretsiz güçlendirici (Mağaza satırı ve oyun içi güçlendirici
      sayfasındaki "+1 {ad}" satırı; ikisi aynı bütçeden, İstanbul gününde herkese 3, Premium dahil:
      `AdConfig.freePowerupsPerDay`). Süren oyunda tek reklam bu "+1" satırıdır ve yalnızca boş bir güçlendiriciye
      dokunup sayfayı açan oyuncu ona dokunursa oynar (`AdConfig.rewardedInGame`; `false` olursa süren oyunda
      reklam kalmaz). "Yer kalmadı" paneli reklam başlatmaz, biten satırı sayfayı açar.
    - **Anı adlandıran teklifler (1.2):** Devam Et'in alt satırı rekora kalan puanı ya da yakın görevi yazar.
      Rekora yakın kayıpta, Devam Et sunulmuyorsa ve oyunda en çok 1 güçlendirici kaldıysa oyun sonunda tek bir
      sessiz bağlantı paket sayfasını açar (bir sonraki oyun için; İstanbul gününde en çok 1, `packOfferDay`).
      Seri kurtarma kartı Günlük ekranında "Başla"nın üstündedir; Ana ekranın Günlük kartı kurtarılabilir seriyi
      söyler.
    - **Açıklama:** düğme yalnızca ödülü yazar; yanında REKLAM / AD / WERBUNG rozeti (ekran ve oynat simgesi
      hep yazıyla, en az 10,5 pt), ekran okuyucu "reklam gösterilir / shows an ad / zeigt Werbung" der. Hiçbir
      dilde ve hiçbir metinde "izle / watch / ansehen / video" yok, reklam "kısa" diye anılmaz:
      `test/ui/ad_wording_test.dart` ARB'leri, 20 dildeki mağaza metnini ve web sayfalarını denetler. Reklam
      hazır değilse rozette küçük gösterge döner; dokununca en çok 4 sn beklenir, sonra "Şu an hazır değil.
      Birazdan tekrar dene." yazar. Erken kapatılan reklam ödül vermez, uyarı da çıkmaz. Gizlilik izni reklama
      izin vermiyorsa teklifler görünmez. İçerik derecesi G; Ayarlar → Gizlilik → "Uygunsuz bir reklamı bildir"
      (Apple 2.5.18).
    - **Harf Kombo Premium** (`remove_ads` / `harftas.remove_ads`, `premium` yetkisi; eski adı "Reklamsız Oyun"):
      hiç reklam yok, her bonus aynı sınırlarla anında (rozet PREMİUM); günlük hediye 2; herkesin günlük 3
      ücretsiz güçlendiricisi reklamsız ve anında, oyun içinde de (Premium ücretsiz güçlendirici eklemez, yalnız
      reklamı kaldırır; metinler de böyle söyler, oyun içi sayfa bugünküler bitince Premium'u önermez); yalnız sahiplere açık Kraliyet teması; bir kerelik hoş geldin hediyesi,
      her güçlendiriciden 5 (1.2'den önce alanlara ilk 1.2 açılışında). Sahiplere izin formu ve iOS izleme
      istemi hiç gösterilmez, reklam SDK'sı başlatılmaz; oturum içinde Premium alınınca reklam yüklemesi ve
      yeniden denemeleri durur, hazır tutulan reklam bırakılır; izin formu açıkken Premium gelirse ardından
      reklam SDK'sı başlatılmaz. İade Premium'u ve temayı kaldırır, verilmiş güçlendiriciler kalır; reklamlar
      döner. O açılışta izin daha önce sorulduysa reklamlar yeniden yüklenir; sorulmadıysa izin ve izleme
      istemi süren oyunun üstünde açılmaz, Ana ekran yeniden öne gelince ya da sonraki açılışta bir kez sorulur.
    - **İzin ve izleme istemi (1.2):** ilk açılışta logo, dil ve öğretici sırasında hiçbir sistem penceresi açılmaz.
      Google'ın izin formu (AEA, Birleşik Krallık, İsviçre) ve ardından iOS izleme istemi (ATT) öğretici bitince
      ya da atlanınca bir kez çıkar; öğretici hiç açılmadıysa ilk oyun başlarken ya da ilk ödüllü reklamdan önce
      (`AppModel.ensureAds`). Öğreticiyi bitirmiş oyuncuya her açılışta önceki gibi açılışta sorulur.
    - **Başlangıç:** yeni profil her güçlendiriciden 3 ile başlar; eski profillerin sayıları değişmez.
    - **Herkese açık metin:** mağaza (20 dil), gizlilik sayfası ve uygulamadaki gizlilik özeti aynı sözü verir:
      "Reklam asla kendiliğinden açılmaz; yalnızca isteğe bağlı bir bonusu sen seçtiğinde oynar." 1.1'in "Oyun
      sırasında asla reklam yok" sözü, süren oyundaki "+1" satırı nedeniyle kaldırıldı; yerine "Zorunlu reklam yok".
35. Paket defteri (25 Aralık 2026, 1.2; 1.2 incelemesinde yeniden yazıldı): parası ödenmiş paket kaybolmaz,
    iki kez verilmez ve bir kurulum yalnız kendi başlattığı satın almaların paketini verir. Mağaza penceresi
    açılmadan önce satın alma profile "açık deneme" olarak kaydedilir (`packAttempts`: ürün, deneme kimliği,
    başlama anı). Satın alma burada biterse paket hemen verilir ve deneme kapanır; vazgeçilirse paketsiz
    kapanır. Bekleyen (Ask to Buy, yavaş kart), hata veren ya da uygulama kapanırken yarıda kalan deneme açık
    kalır. RevenueCat'in her müşteri bilgisi (açılışta, satın almada, geri yüklemede, dinleyicide) tüketilebilir
    alımların tamamını işlem kimlikleriyle listeler (`nonSubscriptionTransactions`, uygulamada
    `PurchaseService.packHistory`). Her işlem kimliği bir kez işlenir (`packsSeen`): o ürün için açık bir deneme
    varsa (önce o an sürmekte olan, yoksa en eskisi) deneme kapanır ve paket verilir, her denemeye tek alım;
    yoksa işlem yalnız görüldü sayılır. Böylece 1.1'de alınmış, başka cihazda alınmış ya da geri yüklemeyle
    gelen alımlar yeniden verilmez; paketler yeniden kurulumla geri gelmez (Premium geri yüklenir). Hiçbir
    tarih cihaz saatiyle karşılaştırılmaz; geçmişin kısalması (iade) borç doğurmaz, verilmiş paket geri
    alınmaz. Açık deneme 30 gün sonra bırakılır. 1.1 profili hiçbir şey borçlu olmadan açılır. Sonradan gelen
    paket için oyuncuya bir kez "Bekleyen satın alman eklendi." denir. Profil, süren klasik oyundan önce
    kaydedilir; ikisinin arasında kapanan uygulamada profilin fazlası oyun geri yüklenince oyuna eklenir.
