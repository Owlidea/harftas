# Elle test listesi (spec 17)

Her maddeyi iOS ve Android'de; küçük telefon (iPhone SE / 360 dp), büyük telefon
(6,9″) ve tablette; açık ve koyu temada deneyin.

## Ekranlar
- [ ] Ana menü: süren oyun varken birincil düğme "Devam Et" ve skor gösterir.
- [ ] İlk "Oyna": öğretici açılır; 4 adım oynanarak geçilir; "Atla" çalışır; sonra oyun başlar.
- [ ] Oyun: sürükle–bırak, parmağın ~60 pt üstünde büyümüş blok, ızgarada yarı saydam önizleme,
      kelime vurgusu ve "+N" etiketi; geçersiz bırakmada blok yay hareketiyle geri döner.
- [ ] Bloğa dokun → seçili halka; ızgaraya dokun → yerleşir (erişilebilir yol).
- [ ] Kelime patlaması: harfler sırayla patlar, puan süzülür, skor sayarak artar.
- [ ] Kelime patlarken kelimenin kendisi bir hapın içinde belirir (1.2): kelimenin üstünde (en üst satırlarda altında),
      tahtanın kenarında kesilmeden; harfler patlayınca kaybolur. "+N" ondan ayrı yükselir, hapın üstüne binmez.
      Koyu temada "+N" açık karoların üstünde de okunur (tahta renginde çerçeve).
- [ ] Kelime Defteri'nde olmayan bir kelimede hapın üstünde "YENİ" ("NEW", "NEU") etiketi ve hafif bir çınlama; aynı
      kelime aynı oyunda yeniden kurulunca ikisi de yok. Hamlenin en uzun kelimesi 6, 7, 8 harfliyse "Harika!",
      "Muhteşem!", "Efsane!" ("Great!/Amazing!/Legendary!", "Super!/Fantastisch!/Legendär!"). Kombo: en uzun en çok
      3 kelime, haplar birbirinin üstüne binmez.
- [ ] Açık, koyu ve renk körlüğü paletlerinde, Türkçe, İngilizce ve Almanca arayüzde hap yazısı okunur; hareketi azalt
      açıkken haplar büyüyerek değil solarak gelir. Düşük seviye bir Android telefonda 3 kelimelik kombo takılmaz.
- [ ] TalkBack / VoiceOver: kelime kuran hamlede skor kelimeyle okunur ("kar, +12. Skor 130").
- [ ] Kombo ×2/×3: ayrı ses, daha çok parçacık, ×3'te hafif sarsıntı.
- [ ] Izgara tamamen boşalınca +100 etiketi ve ses.
- [ ] Yenile / Joker (hücre + harf seçici) / Çekiç; sayılar düşer; günlükte uyarı.
- [ ] Yer kalmayınca önce kısa bir an (~1 sn, 1.2): sığmayan bloklar tepside sırayla hafifçe sallanır, dolu karolar
      sol üstten çapraz bir dalgayla kararır, tahtanın ortasında "Yer kalmadı" yazısı belirir, alçak bir ses ve uyarı
      titreşimi gelir. Son hamle yeni bir el dağıttıysa önce el yerine oturur, sonra başlar. Bu arada bloklar,
      güçlendiriciler ve duraklat dokunmaya kapalı. Sonra güçlendirici varsa "Yer kalmadı" paneli, yoksa oyun sonu.
- [ ] "Yer kalmadı" panelinde (bu andan sonra; güçlendirici yoksa doğrudan oyun sonu) her güçlendirici
      3D resmi ve ne yaptığını anlatan satırla; elde olan "Joker · 1" gibi kullanılır, biten "+ Çekiç" olur ve
      güçlendirici sayfasını açar. Panelde reklam rozeti yok; "Oyunu bitir" sade bir yazı düğmesi.
- [ ] Bu an sürerken geri tuşu: ana ekrana dönülür; oyun sonu paneli ya da oyun sonu sesi arkadan gelmez, oyun
      istatistiklere bir kez yazılır.
- [ ] Hareketi azalt açık: sallanma ve kararma yok, yalnızca "Yer kalmadı" yazısı ~0,6 sn görünür (sesi ve titreşimi
      sürer).
- [ ] Günlük bulmacanın son elini oynayınca oyun sonu hemen gelir ve görev sesi çalar (düşen oyun sonu sesi değil).
      Günlükte yer kalmazsa kısa an ve oyun sonu sesi.
- [ ] Rekor anı (1.2): klasik oyunda skor rekorun %70'ine gelince üstteki "En iyi {rekor}" satırının altında ince bir
      çubuk belirir ve skor saydıkça rekora doğru dolar. Skor rekoru geçtiği an satır, temanın vurgu renginde taçlı
      "Yeni rekor!" çipine döner (hafifçe büyüyerek gelir), skorun üstünde küçük bir taç patlayıp kaybolur, rekor
      sesi ve başarı titreşimi gelir. Bu oyunda bir kez; sonraki hamlelerde yok. Tahta ve altı yerinden oynamaz.
- [ ] Rekoru geçen hamle oyunu bitirirse oyun içinde taç ve ses yok; "Yer kalmadı" anından sonra sonuç ekranı kutlar
      (taç, konfeti, ses) ve skorun altında geçilen rekoru yazar ("Önceki 1840 · +60"). "Tekrar Oyna": yeni oyunda
      satır yeni rekoru gösterir, çip yok.
- [ ] Rekoru geçmiş yarım bir oyuna dönünce çip baştan görünür; taç ve ses yok. İlk oyunda (henüz rekor yok),
      günlük bulmacada ve öğreticide çubuk, çip ve taç yok.
- [ ] Rekor anı, hareketi azalt açık: çubuk yok; çip büyümeden hemen gelir, taç yok, ses ve titreşim sürer. Küçük
      telefonda (360 dp) en büyük yazıyla "Yeni rekor!" / "New best score!" / "Neuer Rekord!" çipi sığar, duraklat
      düğmesine ve tahtaya binmez. TalkBack / VoiceOver çip belirince "Yeni rekor!" okur.
- [ ] Oyun sonu: skor, yeni rekor, kelime sayısı, en iyi kelime, XP, görev ilerlemesi;
      "Devam Et" (oyun başına 1), "Tekrar Oyna", "Paylaş".
- [ ] Duraklat: devam, yeniden başlat (onaylı), ses/müzik/titreşim, ana menü.
- [ ] Günlük: kart, takvim (önceki aylara geçiş), seri, koruma hakkı, rozetler; bitince paylaşım
      kartında kelimeler yok, yalnızca en uzun kelimenin harf sayısı var.
- [ ] İlk günlük bitince bildirim izni bağlamıyla sorulur (ilk açılışta değil).
- [ ] Hatırlatma doğru söyler (1.2): canlı bir seriyle günlüğü sabah çöz → o akşam "Serin bozulmak üzere"
      gelmez, ertesi sabah 09:00'da "Yeni bulmaca" gelir. Çözmeden bırakınca akşam 20:00'de seri hatırlatması.
      Cihaz saat dilimi New York: yeni bulmaca hatırlatması gece 01:00'de değil, sabah 09:00'da; seri
      hatırlatması en geç İstanbul gece yarısından 2 saat önce. Android → Ayarlar → Bildirimler → Harf Kombo:
      kanal İngilizcede "Daily puzzle", Almancada "Tagesrätsel"; 1.1'in Türkçe "Günlük bulmaca" kanalı yok.
      Android 8+ temiz kurulum: hatırlatmayı aç, saati ileri al → bildirim gerçekten gelir (kanal planlamadan
      önce oluşturulur). Cihaz New York saatinde, gece 22:00'de seri canlı ve günlük oynanmamışken: seri
      hatırlatması ertesi gün 14:00'te gelir, yeni bulmaca sabahını beklemez.
- [ ] 1.1'de bildirimleri açıp Android ayarlarından "Günlük bulmaca" kanalını kapat → 1.2'ye güncelle: oyunun
      Ayarlar → Bildirimler anahtarı kapalı gelir, hiçbir hatırlatma gelmez. Kanal açıkken güncellenirse anahtar açık
      kalır.
- [ ] Ayarlar → Kelime dili English ya da Deutsch: ana ekrandaki rekor çipi, oyundaki "Best"/"Rekord" sayısı,
      duraklatma ve oyun sonu o dilin rekorunu gösterir, Türkçe rekoru değil; o dilde rekor yoksa çip görünmez.
      Rekorun yakınında bitince alt satır o dilin rekoruna kalanı yazar ("140 points to your best score").
      Günlük ekranı o dilin yarım kalan bulmacasını gösterir ("Hand 5/20 · … points", "Continue"). Türkçeye
      dönünce rekor ve günlük ilerleme eskisi gibi.
- [ ] Görevler, Kelime Defteri, İstatistikler, Ayarlar, Mağaza, Hakkında/Lisanslar.
- [ ] Boş durumlar: yeni kurulumda Defter ve İstatistikler.

## Dokunuş ve ses (1.2)
Ayarlar → Titreşim açık; bir iPhone'da ve orta sınıf bir Android telefonda deneyin.
- [ ] Bloğu tepsiye geri bırak (ya da tahtadan uzakta herhangi bir yere): blok yerine süzülür; titreşim de ses de yok.
- [ ] Bloğu tahtanın üstünde sığmadığı bir yere bırak: hafif bir dokunuş ve kısık bir ses; uzun titreşim yok.
- [ ] Bloğu seç, sığmadığı bir hücreye dokun: uyarı titreşimi (iPhone'da kısa çift vuruş); uzun titreşim yok.
- [ ] iPhone: bloğu kaldırınca ve sürüklerken her yeni hücreye oturduğunda ince bir tık; hızlı sürüklemede tıklar
      birleşir, vızıltıya dönmez. Android'de sürüklerken tık yok.
- [ ] Tek kelime orta bir vuruş; iki kelime birden (kombo) belirgin biçimde daha güçlü: iPhone'da tek sert vuruş,
      Android'de art arda iki vuruş.
- [ ] Tahta tamamen boşalınca, oyun içinde rekor geçilince ve oyun sonunda yeni rekorda "başarı" titreşimi (iPhone'da
      başarı bildirimi; Android'de biraz uzun bir titreşim, oyunda yalnızca bu üçünde).
- [ ] Oyun sırasında görev ya da haftalık hedef tamamlanınca, hamle oturduktan hemen sonra görev sesi ve hafif bir
      dokunuş; seviye de atlanırsa onun yerine seviye sesi. Oyunu bitiren hamlede bu ses yok, sonuç ekranının
      sesleri çalar.
- [ ] Ayarlar → Titreşim kapalı: bunların hiçbiri titremez, sesler sürer.

## Efektler, bağlılık ve ödüllü reklamlar (24 Kasım 2026 eklemeleri)
Hızlı denemek için `--dart-define=TEST_TOOLS=true` ile derleyin: Ayarlar → Test araçları.
- [ ] Kelime patlayınca karolar parçalanır; iki kelime birden patlayınca "×2" rakamı ve altın patlama çıkar.
- [ ] Çekiç: tokmak iner, karo **vuruş anında** kırılır (önce değil). Joker: hücrede yıldız patlar.
      Yenile: alt tepside iki ok döner.
- [ ] Yerleşen karonun çevresinde ince bir halka genişleyip kaybolur.
- [ ] Ödüllü her düğme önce ödülü yazar, yanında ya da altında çerçeveli "REKLAM" rozeti durur (küçük ekran
      simgesi hiçbir zaman yazısız değil). Premium'da onun yerine lacivert-altın "PREMİUM" rozeti; ödül
      reklamsız, anında gelir. Küçük telefonda / büyük yazıda rozet alt satıra iner, kesilmez.
- [ ] Oyun sonu: XP sayısının altında "2× XP" hapı, onun altında REKLAM rozeti. Reklamı yalnızca hap açar;
      "+NN" sayısına dokunmak hiçbir şey açmaz. Reklamdan sonra XP ikiye katlanır ve hap kaybolur.
      "Sıradaki hedef" satırı ve çubuğu görünür.
- [ ] Oyun sonu "Devam Et": "Tekrar Oyna"nın altında çerçeveli düğme, başlığın yanında REKLAM rozeti.
- [ ] Ana ekran "Hediye" çipi: kutu açılır, +1 güçlendirici gelir. Önde "Tamam", altında REKLAM rozetli
      "Bir tane daha al" ikinciyi verir. Çip aynı gün bir daha görünmez, ertesi gün geri gelir. Premium'da kutu
      hemen +2 verir, altında "Premium: iki kat" ve PREMIUM rozeti; "Bir tane daha al" düğmesi yok.
- [ ] Seri kurtarma: en az 3 günlük seriyi boz (cihaz tarihini 3 gün ilerlet) → Günlük ekranında
      "serin bozuldu" kartında REKLAM rozetli "Seriyi kurtar"; reklamdan sonra seri geri gelir ve bugünkü
      bulmaca seriyi sürdürür. Aynı hafta ikinci kez sunulmaz.
- [ ] Mağaza "Ücretsiz güçlendirici": solda gelecek türün 3D resmi; alt satır ne geleceğini ve bugün kalan
      hakkı yazar ("+1 Joker · bugün 3 hak kaldı" gibi, en az olan tür). "Al" düğmesinde REKLAM rozeti; dokununca
      tam o tür gelir. Günde 3 hak, herkese: sayı 3 → 2 → 1 iner, sonra satır sadeleşir, "Bugünlük bitti, yarın
      yenilenir" yazar; rozet ve "Al" kalkar, dokunmak hiçbir şey açmaz. İstanbul gece yarısından sonra (cihaz
      saatini ilerlet) yine 3 hak. Premium'da aynı sınır; rozet yerine taçlı PREMIUM, reklam yok. Reklam hazır
      değilken ya da erken kapatılınca hak düşmez. Web sürümünde bu satır yok.
- [ ] Yeni kurulum her güçlendiriciden 3 ile başlar (Mağaza envanteri ve ilk klasik oyunun çubuğu). Eski
      sürümden güncelleyen oyuncunun sayıları değişmez.
- [ ] **Envanter:** oyun sürerken mağazadan paket al / reklamla güçlendirici kazan → oyuna dön, bir hamle
      yap → sayılar düşmemiş olmalı; uygulamayı kapatıp aç → hâlâ doğru.
- [ ] Oyun sırasında görev tamamla → kazanılan güçlendirici hemen sayaca eklenir ve sonraki hamlede kalır.
- [ ] Oyun sonunda "2× XP" seviye atlatır ve seviye ödülü bir güçlendiriciyse, ardından "Devam Et" de → o
      güçlendirici oyunun çubuğunda görünür ve sonraki hamlede kalır.
- [ ] Görevler: "Haftalık hedef" kartı, kalan gün; tamamlanınca 300 XP + her güçlendiriciden 1.
- [ ] İstatistikler → Başarımlar: ilerleme çubukları; kazanılan başarım oyun sonunda satır olarak görünür.
- [ ] Ayarlar → Tahta zemini: kilitliler seviye yazısıyla; seçilen zemin oyunda görünür (açık ve koyu tema).
- [ ] Seviye atlayınca yıldız animasyonu; bildirimde açılan görünümün adı yazar.
- [ ] Günlük ekranında seri varken alev canlıdır; "Hareketi azalt" açıkken sabittir.
- [ ] Küçük telefon + en büyük yazı: oyun sonu paneli taşmaz, gerekirse kayar.
- [ ] Küçük telefon (360 dp, 640 yükseklik) + en büyük yazı, Premium ve canlı bir seriyle (Hediye, Premium, Seviye,
      seri, rekor çipleri): ana ekran taşmaz; gerekince logo küçülür, "Günlük Bulmaca" tek satırda kalır, alt çubuk
      tam görünür. Normal yazıda logo eski boyunda.

## Reklam kuralı, yerleşim yerleşim (1.2, karar 34)
Her satırda: reklam yalnızca o düğmeye dokununca açılır, düğme ödülü yazar ve yanında REKLAM rozeti durur;
Premium'da rozet PREMİUM olur, ödül reklamsız ve anında gelir, sınır aynı kalır.
- [ ] Zorunlu reklam yok: 5 klasik oyunu bitir; "Ana menü", "Tekrar Oyna" ve geri tuşuyla çık, uygulamayı arka
      plana alıp geri aç. Hiçbir anda kendiliğinden reklam açılmaz (geçiş, banner, açılış reklamı yok).
- [ ] Devam Et: klasik oyun sonunda, yalnızca yer kalmadığında; oyun başına 1. Günlük bulmacada ve öğreticide yok.
      Rekora yakın kaybedince alt satır "Rekora 42 puan kaldı · en dolu 2 satır temizlenir" (İngilizce "42 points
      from your best · clears the 2 fullest rows"); yakın bir görev varsa "Görev: … · en dolu 2 satır temizlenir".
- [ ] Rekora yakın kayıp, Devam Et kullanılmış (ya da yok) ve oyunda en çok 1 güçlendirici: "Ana menü / Paylaş"
      altında sessiz "Bir sonraki oyuna güçlendiricilerle başla" bağlantısı; dokununca paketler açılır, reklam
      yok. İstanbul gününde en çok bir kez; Devam Et sunulurken ya da 2+ güçlendirici varken görünmez. Alınan
      paket bir sonraki oyunun çubuğunda.
- [ ] 2× XP: oyun sonunda (klasik ve günün ilk günlük bitişi), en az 10 XP varsa; oyun başına 1.
- [ ] Günlük hediyenin ikincisi: Ana ekran "Hediye" çipi → "Bir tane daha al"; İstanbul gününde 1.
- [ ] Seri kurtarma: Günlük ekranında, bozulan seri için "Seriyi kurtar"; haftada en çok 1. Kart bugünün
      panelinde, "Başla"nın hemen üstünde; Ana ekrandaki Günlük kartı "9 günlük serini hâlâ kurtarabilirsin" der.
- [ ] Ücretsiz güçlendirici, Mağaza: "+1 {tür} · bugün {n} hak kaldı"; günde 3, oyun içi sayfayla ortak.
- [ ] Ücretsiz güçlendirici, oyun içi: yalnızca boş bir güçlendiriciye dokununca açılan sayfadaki "+1 {tür}"
      satırı. Sayfayı açmak reklam göstermez; "Yer kalmadı" panelindeki hiçbir satır reklam başlatmaz.
- [ ] Herkese açık metinler: App Store / Play açıklamasında "Zorunlu reklam yok" ve "Reklam asla kendiliğinden
      açılmaz; yalnızca isteğe bağlı bir bonusu sen seçtiğinde oynar."; Ayarlar → Gizlilik → Reklamlar özeti aynı
      sözle başlar ve Unity Ads ile Meta Audience Network'ü anar (İngilizce ve Almanca da). Ayarlar'da sürüm 1.2.0.

## Mağaza ve satın alma (1.2)
- [ ] Fiyatlar mağazadan gelir; her paketin altında tek güçlendiricinin fiyatı yazar ("tanesi ₺1,67" gibi).
      Büyük pakette "EN AVANTAJLI" etiketi yalnızca tanesi en az %10 ucuzsa görünür; "EN BÜYÜK" etiketi yok.
      Envanterde her güçlendiricinin 3D resmi ve ne yaptığını anlatan tek satır var.
- [ ] Fiyatlar yüklenirken düğmelerde "…" yok: fiyatın yerinde kıpırdamayan yuvarlak bir çubuk durur, düğmeler
      basılmaz.
- [ ] Lisans test hesabıyla paket al: "Paket eklendi: her birinden +3" (büyükte +10), hediye kutusu açılır,
      sayılar hemen artar. "Hareketi azalt" açıkken kutu açılmaz, yazı yine çıkar.
- [ ] Premium al (temiz kurulum, sandbox / lisans test hesabı): "Premium sende" penceresi açılır (hediye kutusu
      bir taca açılır, dört ayrıcalık dolu altın tiklerle), üstte taçlı "Premium hoş geldin hediyen: her
      güçlendiriciden 5"; envanter her birinden +5. "Tamam" ile kapanınca kart "Premium sende" olur ve aynı dört
      ayrıcalığı listeler. Ana ekranda taçlı "Premium" çipi; ödüllü düğmelerde PREMIUM rozeti, ödül hemen gelir;
      günlük hediye +2. "Hareketi azalt" açıkken kutu açılmaz, taç hemen görünür.
- [ ] Ayarlar → Tema: Premium'suz hesapta "Kraliyet" kilitli, altında "Premium" yazar; dokununca Mağaza açılır.
      Premium'dan sonra seçilebilir: lacivert-altın (koyu) ve fildişi-antik altın (açık) görünüm, renk körü
      paletinde de okunur.
- [ ] Hoş geldin hediyesi bir kez: geri yükle'ye birkaç kez bas, uygulamayı kapatıp aç; +5 tekrar gelmez.
      1.1'de Premium almış hesapta 1.2'yi üstüne kur ve uçak modunda aç: Kraliyet açılır, ana ekranda bir kez
      taçlı hoş geldin yazısı ve hediye kutusu, her güçlendirici +5.
- [ ] Silip yeniden kur, "Satın almaları geri yükle": Premium ve Kraliyet geri gelir, hediye kutusu ve hoş geldin
      yazısı çıkar (profil cihazda tutulduğu için yeni kurulumda hediye bir kez daha verilir).
- [ ] İade: sandbox'ta Premium'u iade et (iOS: StoreKit iade testi; Play: Console'dan iade et ve hakkı kaldır).
      Uygulama açılınca ya da geri yükle'den sonra REKLAM rozetleri geri gelir, Kraliyet kilitlenir ve görünüm
      Klasik'e döner; verilmiş güçlendiriciler kalır. Çevrimdışı açılış ya da mağaza hatası Premium'u kaldırmaz.
- [ ] Satın alma penceresini kapat (iptal): hiçbir uyarı çıkmaz, hiçbir şey verilmez.
- [ ] Bekleyen ödeme (Play'de "Slow test card", iOS'ta Ask to Buy): "Ödeme onay bekliyor; onaylanınca
      eklenecek." Başarısız ödeme ya da uçak modu: "Mağaza şu an kullanılamıyor. Daha sonra tekrar dene."
- [ ] Paket defteri (karar 35), Play: lisans test hesabıyla "Slow test card, approves after a few minutes"
      ile küçük paket al, "Ödeme onay bekliyor" yazısından sonra uygulamayı tamamen kapat. Onay gelince aç:
      Ana ekranda bir kez "Bekleyen satın alman eklendi." ve hediye kutusu, her güçlendirici +3 bir kez.
      Uygulamayı kapatıp yeniden aç: yazı yok, sayılar değişmez.
- [ ] Aynısı iOS sandbox'ta Ask to Buy ile (aile grubundaki çocuk hesabı alır, ebeveyn onaylar); bir kez de
      onay oyun açıkken gelsin: yazı oyunun üstünde çıkar, sayılar oyunun çubuğunda hemen artar, hediye kutusu
      açılmaz.
- [ ] 1.1'den 1.2'ye güncelleme: 1.1'de paket almış hesapta 1.2'yi üstüne kur ve aç; eski paketler yeniden
      verilmez, yazı çıkmaz. Silip yeniden kurunca da paketler geri gelmez (Premium "Satın almaları geri
      yükle" ile gelir).
- [ ] Satın alma penceresi açıkken uygulamayı kapat (görev değiştiriciden), ödemeyi orada bitirmeden; açınca
      mağaza alımı tamamladıysa paket bir kez gelir ve "Bekleyen satın alman eklendi." denir. İkinci cihazda
      (aynı hesap) ya da geri yüklemeden sonra öbür cihazın paketleri verilmez.
- [ ] RevenueCat panosunda (Customers) test hesabının paket satın almaları her iki mağazada da tüketilebilir
      işlem olarak listelenir; listelenmezse bekleyen ödemenin paketi hiç gelmez.
- [ ] Bir satın alma sürerken o düğmede dönen gösterge, öbür satın al düğmeleri soluk ve basılmaz.
- [ ] "Satın almaları geri yükle" (Mağaza ve Ayarlar): Premium'lu hesapta taçlı "Satın almalar kontrol
      edildi." (hoş geldin hediyesi o an verildiyse onun yerine hediye kutusu ve taçlı hoş geldin yazısı);
      satın alması olmayan hesapta aynı yazı tik ile; çevrimdışıyken "Mağaza şu an kullanılamıyor…".
      Beklerken düğmede küçük bir gösterge.
- [ ] Uygulamayı uçak modunda aç, Mağaza'ya gir: paketlerin ve Premium kartının yerinde tek bir uyarı ve
      "Tekrar dene"; hiç satın al düğmesi yok. Ağı aç, "Tekrar dene" → fiyatlar gelir. Premium sahibi kartını
      yine görür.
- [ ] **Oyun içi güçlendirici sayfası:** klasik oyunda Çekiç bitince çubuktaki rozeti gri 0 yerine "+" olur.
      Oyun ortasında "+"lı Çekiç'e dokun → "Çekiç bitti" sayfası (kendiliğinden hiç açılmaz, sürükleme ya da
      hamle sırasında açılmaz). Sıra: varsa "Günlük hediyen hazır: +1 …" (orada açılır, ikinci teklif yok;
      Premium'da +2), REKLAM rozetli "+1 Çekiç" ve "Bugün 3 hak kaldı", iki paket fiyatlarıyla, lacivert
      Premium satırı (yalnızca Premium'u olmayana), "Kapat". Sayfayı açmak reklam göstermez.
- [ ] Sandbox: oyun ortasında boş Çekiç'e dokun, küçük paketi al → sayfa kapanır, hediye kutusu ve "Paket
      eklendi" yazısı; çubukta hemen 3 Çekiç; bir hamle yap, 3 Çekiç kalır, oyuna devam et.
- [ ] Gerçek reklamla sayfadaki "+1 Çekiç": reklam yalnızca bu dokunuşla açılır, kapanınca sayfa kapanır ve
      Çekiç oyunda hemen 1 olur, sonraki hamlede kalır. Reklam açılamazsa "Şu an hazır değil…" ve sayfa açık
      kalır. Günün 3 hakkı bitince satır görünmez.
- [ ] Sayfadan Premium al → sayfa kapanır, "Premium sende" oyunun üstünde açılır, hoş geldin hediyesi (+5)
      bu oyunun çubuğuna gelir. Premium sahibi "Yer kalmadı" panelinde hakkı varken "+1 Çekiç" (taçlı PREMIUM
      rozetli) satırına dokununca güçlendirici hemen gelir, sayfa açılmaz, reklam yok.
- [ ] Günlük bulmacada güçlendirici yok (çubukta kural yazısı); öğreticide sayfa açılmaz.

## Gizlilik ve inceleme (1.2)
- [ ] Ayarlar → Gizlilik → "Uygunsuz bir reklamı bildir": posta uygulaması `support@owlidea.com` alıcılı, konusu
      dolu bir taslakla açılır ("Reklam bildirimi · Harf Kombo 1.2.0 · iOS"; İngilizcede "Ad report · …",
      Almancada "Werbung melden · …"). Gövde boş, kişisel bilgi yok. Satır "Reklam izin tercihleri"nin altında
      (o satır yalnızca AEA / Birleşik Krallık / İsviçre'de görünür). Web sürümünde bu satır yok.
- [ ] E-posta uygulaması olmayan cihaz (Android'de e-posta uygulamalarını devre dışı bırak; iPhone'da Mail'i
      sil): "Uygunsuz bir reklamı bildir" ya da "Destek ekibine yaz" → "Posta uygulaması açılamadı. Adres
      kopyalandı: support@owlidea.com" yazısı çıkar, adres panoya kopyalanır; hiçbir şey sessizce boşa gitmez.
- [ ] iPhone dili English: temiz kurulumda iOS izin istemi (ATT) İngilizce ("This is only used to make ads more
      relevant to you…"); Deutsch'ta Almanca ("Wird nur genutzt, um dir passendere Werbung zu zeigen…"); Türkçede
      eski Türkçe metin. Ayarlar → Harf Kombo → Dil ile yalnızca uygulamanın dili değiştirilince de istem o dilde.
- [ ] AB'den bir VPN ile, temiz kurulumda, İngilizce / Almanca cihazda Google'ın izin formu o dilde ve iş ortakları
      listesinde Unity Ads ile Meta Audience Network var (AdMob'da diller ve iş ortakları eklendikten sonra; yayın
      listesi A7).
- [ ] Sakin ilk açılış (iOS, AEA'dan VPN, temiz kurulum): logo → dil → öğretici sırasında hiçbir sistem penceresi
      yok. "Hazırsın!" sonrası (ya da "Atla" ile) izin formu, ardından ATT istemi bir kez çıkar; ilk oyun sonunda
      "Devam Et" zaten sunulur. Uygulamayı kapatıp aç: öğretici bitmiş olduğu için izin yine açılışta yenilenir.
- [ ] Premium sahibi (satın al ya da geri yükle, sonra temiz kurulum + geri yükle): izin formu ve ATT istemi hiç
      çıkmaz. Sandbox'ta iade edilince izin bir kez sorulur ve reklamlı teklifler döner; iade oyun sırasında
      gelirse izin formu oyunun üstünde açılmaz, Ana ekrana dönünce çıkar.
- [ ] İzin formu açıkken Premium gelir (ör. bekleyen ödeme o an onaylanır): form kapanınca reklam yüklenmez
      (Xcode/Logcat'te reklam isteği yok).

## Erişilebilirlik
- [ ] VoiceOver / TalkBack: ızgara hücreleri, bloklar, güçlendiriciler, skor okunuyor.
- [ ] VoiceOver / TalkBack, ödüllü düğmeler: ücretsiz oyuncuda "Devam Et, reklam gösterilir. …" ve
      "XP'yi ikiye katla, reklam gösterilir"; Premium'da "Devam Et, Premium ile anında. …". Rozet ayrıca okunmaz.
      Mağaza satırı: "Ücretsiz güçlendirici. +1 Joker · bugün 3 hak kaldı, reklam gösterilir"; haklar bitince
      düğme olarak değil, "Ücretsiz güçlendirici. Bugünlük bitti, yarın yenilenir" diye okunur.
- [ ] VoiceOver / TalkBack, Premium: Ayarlar'daki kilitli Kraliyet kartı "Kraliyet, Kilitli. Premium" diye
      düğme olarak okunur ve Mağaza'yı açar. Sahibin hediye kutusunda "+2 …" ve "Premium: iki kat" okunur, rozet
      ayrıca okunmaz. Mağaza kartı dört ayrıcalığı sırayla okur.
- [ ] VoiceOver / TalkBack, Mağaza paketleri: "Küçük paket, her birinden 3, tanesi ₺2,22", düğme "Küçük paket,
      Satın al, ₺19,99"; büyük pakette etiket de okunur ("…, En avantajlı"). Envanter: "Yenile, 3 adet. Eldeki
      blokları yeni bir elle değiştirir."
- [ ] VoiceOver / TalkBack, oyun içi: boş çubuk yuvası "Çekiç: kalmadı. Daha fazlası için dokun." diye okunur
      ve çift dokunuşla sayfayı açar. Sayfada "+1 Çekiç, reklam gösterilir. Bugün 3 hak kaldı" (Premium'da
      "…, Premium ile anında. …"), başlık "Çekiç bitti" başlık olarak; Premium satırı "Harf Kombo Premium, Satın
      al, ₺…". "Yer kalmadı" panelinde satırlar "Joker, 1 adet. …" ya da "Çekiç: kalmadı. …" ve açıklamayla.
- [ ] VoiceOver / TalkBack, Gizlilik: "Uygunsuz bir reklamı bildir. Ne gördüğünü kısaca yaz, inceleyelim." bağlantı
      düğmesi olarak okunur ve çift dokunuşla posta taslağını açar; "Destek ekibine yaz" ve "Gizlilik politikasının
      tamamı" da çift dokunuşla açılır.
- [ ] Sistem yazı boyutu en büyük: metin taşmıyor (ölçek 1,35'te sınırlanır).
- [ ] Hareketi azalt açık: sarsıntı ve parçacık yok, geçişler solma.
- [ ] Renk körlüğü paleti: vurgu turuncu + çerçeve + alt çizgi (yalnızca renk değil).
- [ ] Kontrast (1.2): açık temalarda (Klasik, Zeytin, Kehribar, Deniz…) ve renk körlüğü paletinde Ana menü ile
      Günlük'teki büyük kartın alt yazısı ("Yeni oyun", "Skor … · kaldığın yerden", "Yaklaşık 3 dakika") tam beyaz
      ve güneşte de okunur; başlıktan küçük ve ince kaldığı için yine ikinci planda. Çekiç rengi açık temada daha
      koyu kehribar: hediye kutusundaki "+1 Çekiç" beyaz zeminde net, Mağaza'nın ücretsiz satırındaki yazılar
      kehribar zemin üstünde rahat okunur.
- [ ] Sol el düzeni: duraklat sola, güçlendiriciler sola.

## Kesintiler
- [ ] Oyun sırasında arama gelmesi / bildirim merkezi / arka plana alma → dönüşte aynı durum.
- [ ] Sürükleme sırasında uygulamayı arka plana al → blok güvenle eline döner.
- [ ] Hamleden hemen sonra uygulamayı öldür → yeniden açınca hamle kayıtlı.
- [ ] Oyun sonu ekranındayken uygulamayı öldür → yeniden açınca sonuç istatistiklere işlenmiş.
- [ ] Günlük bulmacayı yarıda bırak → "Kaldığın yerden devam et".
- [ ] Saat dilimi: cihaz saatini 23:59 → 00:01 (İstanbul) ilerlet → yeni günlük bulmaca, görevler yenilenir.
- [ ] Uçak modu: oyun tamamen çalışır. Ödüllü düğmelerin (Devam Et, 2× XP, "Bir tane daha al", "Seriyi kurtar",
      Mağaza "Al") REKLAM rozetinde simge yerine küçük dönen bir gösterge durur, yazı kalır. Dokununca düğme
      soluklaşır, en çok 4 sn beklenir, sonra "Şu an hazır değil. Birazdan tekrar dene." uyarısı çıkar; ödül
      verilmez, teklif yerinde kalır, oyun oynanmaya devam eder (sessiz başarısızlık yok).
- [ ] Uçak modunu kapat, hiçbir şeye dokunma: en geç ~1 dakikada reklam yüklenir, rozette simge geri gelir
      (test sürümünde Google'ın test birimleri). Sonra dokununca reklam hemen açılır.
- [ ] Dönen göstergeli bir düğmeye dokun ve beklerken çık (Ana menü / Tekrar Oyna / sayfayı kapat / bugünün
      bulmacasını başlat): reklam sonradan başka bir ekranın üstünde **açılmaz**.
- [ ] Reklamı ödülden önce kapat: ödül gelmez, uyarı da çıkmaz; teklif yeniden denenebilir.
- [ ] Gizlilik izni (UMP) reddedilince ödüllü teklifler hiç görünmez; Premium'da görünür ve reklamsız çalışır.
- [ ] Kayıt dosyasını boz (`profile.json`) → uygulama çökmeden sıfırlanır.

## Pil ve kare maliyeti (1.2)
Düşük seviye bir Android telefonda (2–3 GB RAM) `flutter run --profile` ile performans katmanını açın (DevTools ya
da `P`) ya da Geliştirici seçenekleri → "HWUI oluşturma profili" çubuklarını kullanın.
- [ ] Oyun ekranında el yerine oturduktan sonra hiçbir şeye dokunma: yeni kare çizilmez, grafik durur. Duraklat
      sayfası açıkken de, "Yer kalmadı" panelinde ve oyun sonunda (açılış animasyonları bitince) aynı.
- [ ] Bloğu tahtanın üstünde gezdir: önizleme ve "+N" her hücrede akıcı izler, takılma yok; tepsiye bırakınca blok
      yerine süzülür, sonra kareler yine durur.
- [ ] Kelime (hap, "+N", sayan skor), iki ve dört kelimelik kombo (patlama, rakam, sarsıntı), tahtayı boşaltan hamle
      (+100) ve yeni elin gelişi eskisi gibi akıcı; hiçbiri yarıda donmaz ya da son hâlini göstermeden kalmaz.
- [ ] "Yer kalmadı" anı: sallanma ve kararma akıcı; yazı dururken tahta yeni kare çizmez; sonra panel ya da sonuç.
- [ ] Öğretici: her adımda blok gelir, kelime patlar, sonraki adım açılır; adımlar arasında kareler durur.
- [ ] TalkBack / VoiceOver: oyun açılır açılmaz, ilk hamleden önce ızgara hücreleri okunur.
- [ ] 15 dakika çoğu zaman düşünerek oyna: telefon 1.1'deki kadar ısınmaz; Ayarlar → Pil'de uygulamanın payı 1.1'den
      düşük.
