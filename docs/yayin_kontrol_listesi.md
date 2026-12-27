# Yayın yapılacaklar listesi

Son güncelleme: 27 Aralık 2026 (1.2.0+5)

**Otomatik kontrol:** `dart tool/release_check.dart` (kod kontrolleriyle birlikte: `--tests`).
Hiçbir şey derlemez, yalnızca okur; `✗` = yayın engeli, `!` = öneri. Aşağıda **[oto]** işaretli
maddeleri bu script doğrular; **[elle]** olanlar panelde/cihazda kontrol edilir.

Kim: **Sen** = senin hesabın, şifren, kararın ya da dosyan · **Claude** = kodda/panelde ben
yaparım · **Birlikte** = sen hesabı açarsın, ben doldururum.

---

> **Ad değişikliği (21 Kasım 2026):** Harftaş → **Harf Kombo**. Uygulama, platform adları ve web sayfaları güncellendi; GitHub Pages'teki gizlilik ve destek sayfaları yeni adı gösteriyor (25 Kasım 2026'da kontrol edildi). ✓ Mağaza adı iki mağazada da **"Harf Kombo: Kelime Bulmaca"** (25 Kasım 2026; Play'de taslak, görseller yüklenince tam kaydolur).
>
> **Sizden beklenenler (25 Kasım 2026):** A4 anahtar şifresi · Xcode → Settings → Accounts'a Apple ID (C3) · App Review iletişim bilgisi (C7) · ekran görüntüleri (D2, yönergesi `docs/magaza_ekran_goruntuleri.md`) · Chrome'da Claude uzantısının bağlanması (yüklemeleri Claude yapacak).

## A. Şimdi — birbirini beklemeyen yayın engelleri

| # | İş | Kim | Kontrol |
|---|---|---|---|
| A1 | ✓ **Web sayfaları** GitHub Pages'te (16 Kasım 2026): `https://owlidea.github.io/harftas/gizlilik.html` ve `destek.html` (depo `Owlidea/harftas`; `web/` değişince oradaki dosyalar da güncellenmeli). Kendi alan adı istenirse sonra taşınır | Claude ✓ | [oto] |
| A2 | ✓ **Destek e-postası** `support@owlidea.com` (Slingshire ile aynı; sayfalar, `config/prod.json`, `AppInfo`) | Claude ✓ | [oto] |
| A3 | ✓ **Veri sorumlusu**: "Owlidea Bilişim Teknolojileri Ltd. Şti." (Slingshire gibi adres yok; KVKK için açık adres eklemek istersen ver, eklerim) | Claude ✓ | [oto] |
| A4 | ✓ **Android yükleme anahtarı** (25 Kasım 2026): `~/harftas-upload-keystore.jks` (CN=Owlidea, Ankara, TR; 2054'e kadar) + `android/key.properties` (git dışında, izin 600). **.jks dosyasını ve şifreyi parola yöneticisinde sakla** | Sen ✓ | [oto] |
| A5 | ✓ **Android sürüm derlemesi** (25 Kasım 2026): `flutter build appbundle --release --obfuscate --split-debug-info` temiz geçti (Flutter 3.50.1, NDK 28.2), 73,6 MB AAB. "failed to strip debug symbols" hatası çıkmadı; paketteki `libapp.so`'da hata ayıklama bölümü ve okunur sınıf adı yok (derlemedeki "unobfuscated DWARF" uyarısı ara dosyaya ait). **İmzalı paket hazır (26 Kasım 2026):** `build/app/outputs/bundle/release/app-release.aab` (73,8 MB, yükleme anahtarıyla imzalı, `jarsigner` doğruladı). Play'e yükleme elle: Chrome uzantısı en çok 10 MB yükleyebiliyor | Claude ✓ | [elle] |
| A6 | ✓ **AdMob** (25 Kasım 2026): Android + iOS uygulamaları ve 2 ödüllü birim (her platformda bir); kimlikler `config/prod.json` ve `ios/Runner/Info.plist`'te. `app-ads.txt` yayında (`owlidea.github.io/app-ads.txt`). 1.2'de geçiş birimleri koddan kaldırıldı (karar 34). **Kalan:** iki geçiş birimini AdMob'da arşivle, Unity Ads ve Meta Audience Network aracılık gruplarından çıkar, o yerleşimleri kapat | Claude ✓ / Sen arşivle | [oto] |
| A7 | ✓ **AdMob gizlilik mesajları** yayınlandı: GDPR ("Harf Kombo GDPR", Türkçe, "İzin verme" düğmeli) + IDFA açıklaması ("Harf Kombo IDFA", Türkçe). ABD eyalet mesajı isteğe bağlı, eklenmedi. **1.2'de kalan (AdMob → Gizlilik ve mesajlar), 1.2 yayından önce (engel):** iki mesaja İngilizce (varsayılan dil olarak) ve Almanca ekle; "Harf Kombo GDPR"ın reklam iş ortaklarına Unity Ads ve Meta Audience Network'ü ekle (ikisi de aracılıkta; listede olmayan iş ortağı AEA'da izinle reklam veremez); sonra iki mesajı yeniden yayınla. Uygulama tarafı hazır: iOS izin isteminin (ATT) metni üç dilde (Türkçe `ios/Runner/Info.plist`, İngilizce ve Almanca `ios/Runner/{en,de}.lproj/InfoPlist.strings`, Xcode projesine yerelleştirilmiş kaynak olarak ekli) ve Ayarlar → Gizlilik'te "Uygunsuz bir reklamı bildir" satırı (Apple 2.5.18; destek adresine konusu dolu bir e-posta açar) | Claude ✓ / Sen (1.2 dilleri ve iş ortakları) | [elle] |
| A8 | ✓ **Yazı tipi** Nunito (OFL 1.1), 5 ağırlık; Türkçe karakterler tam, rakamlar eşit genişlikte | Claude ✓ | [oto] |
| A9 | ✓ **Logo**: oyunun 3B karolarından çiziliyor (ana ekran); mağaza için `docs/magaza-gorselleri-v6/logo.png`. SVG isteğe bağlı | Claude ✓ | [oto] |
| A10 | ✓ **Seri rozetleri** Blender'da üretildi: `assets/images/badges/streak_{7,30,100}.png` | Claude ✓ | [oto] |
| A11 | ✓ **Sesler**: 19 efekt + 41 sn müzik döngüsü koddan sentezlendi (`tool/sfx/`), sık sesler 4 varyasyonlu, seri sesi pentatonik yükselir, büyük anlarda müzik kısılır. Telefonda dinleyip onayla | Claude ✓ / Sen dinle | [oto] |
| A12 | Uygulama simgesi ve açılış görseli Blender'dan üretildi (24 Kasım 2026, `tool/blender/render_brand.py`): **onayın gerekiyor** | Sen | [elle] |
| A13 | ✓ **iOS için Xcode** kurulu (Xcode 27.1, 25 Kasım 2026); simülatör derlemesi çalışıyor | Sen ✓ | [elle] |
| A15 | **1.2: Aracılık ağlarında içerik filtreleri (4+, yayından önce)**: uygulama `maxAdContentRating: G` ile istekte bulunur, ama aracılıkla gelen Unity Ads ve Meta Audience Network reklamları kendi panellerindeki ayarlara da bağlı. Unity Ads (Monetization → oyun → Ad content / içerik filtreleri): yaş derecelendirmesini "herkes / 4+" düzeyine uygun seç, yetişkin, kumar, alkol ve flört kategorilerini engelle. Meta Audience Network (Monetization Manager → Brand safety / block lists): hassas kategorileri (kumar, alkol, flört, yetişkin) engelle. İkisinde de iki platformun yerleşimlerini kontrol et | Sen | [elle] |
| A14 | ✓ **`config/prod.json`** oluşturuldu (25 Kasım 2026; git'e girmez, izin 600): AdMob kimlikleri, RevenueCat anahtarları (`appl_…`, `goog_…`), paylaşım/gizlilik adresleri, destek e-postası. Dosyayı parola yöneticisine de yedekle | Claude ✓ | [oto] |

## B. İlk Android sürümünden sonra (A4 + A5 gerekli)

| # | İş | Kim | Kontrol |
|---|---|---|---|
| B1 | ✓ AAB **Dahili test** kanalında yayında (26 Kasım 2026; 1.0.0, test grubu "Ekip") | Birlikte ✓ | [elle] |
| B2 | ✓ Play **tek seferlik ürünler** etkin (26 Kasım 2026), satın alma seçeneği `buy` (eski sürümlerle uyumlu), iOS ile aynı fiyat: `remove_ads` "Reklamsız Oyun" (1.2'de **"Harf Kombo Premium"**, B6) $3,99 / ₺49,99 · `powerups_small` "Küçük güçlendirici paketi" $1,99 / ₺19,99 · `powerups_large` "Büyük güçlendirici paketi" $3,99 / ₺49,99 (baz ABD, Türkiye elle sabit; 174 ülke) | Claude ✓ | [elle] |
| B3 | ✓ RevenueCat → Harftaş (Play Store): hizmet hesabı **Valid credentials**; üç Play ürünü **Published** (`remove_ads` Non-consumable → `premium`, paketler Consumable), `default` teklifinde her paket iOS + Play ürününe bağlı. Google gerçek zamanlı geliştirici bildirimleri bağlı (30 Kasım 2026): Pub/Sub konusu `Play-Store-Notifications`, Play'de "tüm tek seferlik ürünler" açık, test bildirimi RevenueCat'e ulaştı | Claude ✓ | [elle] |
| B4 | Play **lisans testi** hesabıyla satın alma + geri yükleme denemesi | Birlikte | [elle] |
| B5 | ✓ **Play üretim incelemesine gönderildi** (26 Kasım 2026): sürüm 1 (1.0.0) tam kullanıma sunma, sürüm notları tr-TR + en-US, 177 ülke + "dünyanın geri kalanı", mağaza girişleri ve uygulama içeriği beyanları (14 değişiklik). **Yönetilen yayınlama kapalı:** onaylanınca kendiliğinden yayına girer. Varsayılan ayarla "Google Play Games on PC" form faktörü de açık | Claude ✓ | [elle] |
| B6 | **1.2: Premium ürün bilgisi (Play)**: `remove_ads` adı "Reklamsız Oyun" → **"Harf Kombo Premium"**, tr/en/de açıklama: "Reklamsız; tüm bonuslar anında, günlük hediye iki kat, günlük 3 ücretsiz güçlendirici reklamsız ve anında, Kraliyet teması ve hoş geldin hediyesi. Tek seferlik." · "No ads; every bonus instantly, a doubled daily gift, your 3 daily free power-ups with no ad, the Royal theme and a welcome gift. One-time purchase." · "Keine Werbung; jeder Bonus sofort, doppeltes Tagesgeschenk, deine 3 Gratis-Power-ups am Tag ohne Werbung, das Royal-Design und ein Willkommensgeschenk. Einmaliger Kauf." (Günde 3 ücretsiz güçlendirici herkese açık; Premium yalnız reklamı kaldırır.) Fiyat aynı kalır. 1.2 sürümüyle birlikte kaydedilir: uygulama içi metin ile ürün bilgisi aynı anda değişir | Sen | [elle] |
| B8 | **1.2: Play iade testi**: lisans test hesabıyla Premium al, Play Console → Siparişler'den iade et ve hakkı kaldır; uygulamada (açılışta ya da Satın almaları geri yükle ile) Premium ve Kraliyet teması kalkar, görünüm Klasik'e döner, REKLAM rozetleri geri gelir; verilmiş güçlendiriciler kalır. İade oyun sırasında gelirse izin formu oyunun üstünde açılmaz, Ana ekrana dönünce çıkar | Sen | [elle] |
| B7 | **1.2: Play mağaza metni ve sürüm notu**: tr-TR, en-US ve de-DE tam açıklamasını `docs/store/listing.json`'daki `tr`, `en-US` ve `de-DE` açıklamasıyla değiştir ("Zorunlu reklam yok", kapanış paragrafı "Reklam asla kendiliğinden açılmaz…", ürün adı Harf Kombo Premium); sürüm notu aynı dosyadaki `whatsNew`. 1.2 AAB'siyle aynı gönderimde | Sen | [elle] |

## C. iOS (A13 gerekli)

| # | İş | Kim | Kontrol |
|---|---|---|---|
| C1 | ✓ App Store Connect kaydı **"Harf Kombo: Kelime Bulmaca"** (25 Kasım 2026'da yeniden adlandırıldı; Apple ID 6835361847, ekip 7ULGPGPVQ3, bundle `com.owlidea.harftas`), kategori Oyunlar › Kelime + Bulmaca, yaş derecelendirmesi **4+** (yeni sorular da yanıtlandı: konum paylaşımı yok, flört yok; "Çocuklar için" seçilmedi) | Claude ✓ | [elle] |
| C2 | ✓ Uygulama içi ürünler: `harftas.remove_ads` ₺49,99/$3,99 (1.2'de **"Harf Kombo Premium"**, C10) · `harftas.powerups_small` ₺19,99/$1,99 · `harftas.powerups_large` ₺49,99/$3,99 (baz ABD, Türkiye sabit) (Türkçe ad, tüm ülkeler; RevenueCat'e bağlandı, RevenueCat'te In-App Purchase anahtarı geçerli). **Kalan:** üç ürüne de inceleme ekran görüntüsü yüklenmesi — hazır: `docs/magaza-gorselleri-v6/iap-inceleme-ios.png` (1320×2868, simülatörden; üç ürün aynı ekranda) — ve ilk derleme gelince sürüme eklenmeleri | Claude ✓ / Birlikte | [elle] |
| C3 | ✓ **App Store Connect'e yüklendi** (26 Kasım 2026): 1.0.0 (1) ve dil beyanı düzeltilmiş **1.0.0 (2)** (karar 32), yalnız iPhone, gerçek AdMob/RevenueCat kimlikleri; `tool/release.sh ios` + `tool/release.sh ios-upload` (Xcode hesabıyla otomatik imza). GoogleMobileAds/UMP için dSYM uyarısı zararsız. TestFlight dahili grup "Ekip" kurulu. **Kalan:** **Sandbox** hesabıyla satın alma + geri yükleme | Claude | [elle] |
| C4 | ✓ App Store **App Privacy** yayınlandı (8 veri türü, gizlilik URL'si GitHub Pages) | Claude ✓ | [elle] |
| C5 | ✓ App Store: alt başlık, açıklama (25 Kasım 2026'da haftalık hedef/başarım/zemin satırıyla güncellendi), tanıtım metni, anahtar kelimeler (rakip adı "kelimelik" çıkarıldı → "kelimeoyunu"), destek ve pazarlama URL'si, telif, sürüm 1.0.0, İçerik Hakları (üçüncü taraf içerik var, haklar mevcut: Zemberek Apache 2.0) | Claude ✓ | [elle] |
| C6 | ✓ Fiyat **Ücretsiz**; erişim **174 ülke** — Çin anakarası hariç (orada Güvenlik Değerlendirmesi + AIGC beyanı isteniyor). Ücretli Uygulamalar ve Ücretsiz Uygulamalar sözleşmeleri, banka hesabı, vergi formları ve AB DSA tacir kaydı **Active** (25 Kasım 2026) | Claude ✓ | [elle] |
| C7 | App Review bilgileri: "Oturum açma gerekli" kaldırıldı, İngilizce inceleme notu yazıldı (satın almalar, reklam kuralları, UMP → ATT sırası; 1.2'de ikisi öğreticiden sonra), yayın **elle** (onaydan sonra "Release This Version" ile), inceleme iletişim kişisi girildi (Kaan Güçlü). **1.2:** inceleme notunu aşağıdaki "C7 · 1.2 App Review notu" ile değiştir (geçiş reklamı yok; ödüllü reklam yalnızca dokununca, Ad rozetli; Premium'da anında; reklam bildirme satırı) | Claude ✓ / Sen (1.2 notu) | [elle] |
| C8 | ✓ **App Store incelemesine gönderildi** (26 Kasım 2026, 23:34): sürüm 1.0.0 (2) + üç uygulama içi satın alma tek gönderimde → **Waiting for Review** (Apple: en çok 48 saat, sonuç e-postayla gelir). Onaylanınca App Store Connect → sürüm sayfası → **Release This Version** ile elle yayınlanır | Claude ✓ / Sen (yayınla) | [elle] |
| C9 | ✓ **1.1.0 (3) App Store incelemesine gönderildi** (29 Kasım 2026): kelime dilleri Türkçe + İngilizce + Almanca (karar 33); 20 dilde metin ve sürüm notu, dil başına 7 ekran görüntüsü (6,3″), önizleme videosu, ürün sayfası başlığı ve arama sonucu görseli (`docs/magaza-son/`, `docs/store/`). Yayın **elle**: onaydan sonra Release This Version. Play tarafı henüz güncellenmedi | Claude ✓ / Sen (yayınla) | [elle] |
| C10 | **1.2: Premium ürün bilgisi (App Store)**: `harftas.remove_ads` görünen adı **"Harf Kombo Premium"**, en ve de yerelleştirmeleri eklenir. App Store Connect ürün açıklamasına en çok 45 karakter izin verir, B6'daki uzun metin sığmaz; kısa öneri: "Reklamsız ödüller, ×2 hediye, Kraliyet teması" · "No ads, every bonus instantly, Royal theme" · "Ohne Werbung, Boni sofort, Royal-Design". Yeni inceleme ekran görüntüsü: Mağaza'daki dört ayrıcalıklı Premium kartı (`docs/magaza-gorselleri-v6/iap-inceleme-ios.png` hâlâ 1.1'in eski Mağaza ekranını gösteriyor). Ürün bilgisi 1.2 sürümüyle aynı gönderimde incelemeye gider; App Review notuna Premium ayrıcalıkları eklenir (ödüller reklamsız ve anında, günlük hediye iki kat, Kraliyet teması, bir kerelik hoş geldin hediyesi; iade edilince tema ve reklamsızlık kalkar). Fiyat aynı kalır | Sen | [elle] |
| C12 | **1.2: Sandbox iade testi (iOS)**: sandbox hesabıyla Premium al, Xcode StoreKit iade testi ya da sandbox hesabının "Refund" isteğiyle iade et; RevenueCat `premium` hakkını etkin değil bildirince Premium ve Kraliyet teması kalkar, görünüm Klasik'e döner; verilmiş güçlendiriciler kalır; izin formu ve ATT oyunun üstünde değil, Ana ekranda bir kez çıkar | Sen | [elle] |
| C11 | **1.2: App Store metinleri**: 20 dilde açıklama ve "What's New" `docs/store/listing.json`'dan (`python3 tool/store/translations.py` üretir ve Apple sınırlarını denetler). Açıklama yalnızca yeni sürümle değişebildiği için 1.2 gönderiminde girilir. tr, en ve de dışındaki 17 dilin yeni reklam cümlesi ve sürüm notu anadili konuşan birine okutulur (hiçbir dilde "izle / watch / video" fiili yok) | Sen | [elle] |
| C13 | ✓ **1.2.0 (5) App Store incelemesine gönderildi** (27 Aralık 2026), Harf Kombo Premium ürün bilgisiyle aynı gönderimde; yayın **onaydan sonra otomatik**. 50 dilde metin, dil başına 7 ekran görüntüsü (iPhone çerçeveli, 6,9″) ve bir önizleme videosu (34 dilde kendi dilinde, diğerleri İngilizce; `docs/magaza-video-premium/`) | Claude ✓ | [elle] |

### C7 · 1.2 App Review notu (İngilizce, App Store Connect → App Review Information → Notes)

```
Harf Kombo 1.2 – notes for review

No sign-in is needed and the game works offline.

ADS. There are no interstitial, banner, app-open or native ads. The app shows only rewarded ads
(Google AdMob, mediated with Unity Ads and Meta Audience Network), and an ad starts only after the
player taps an optional bonus. Every such button names its reward and carries a small red play
badge (a white triangle in a red disc); VoiceOver reads "shows an ad". No ad opens on its own,
on a timer, or during a drag or a move. Rewarded bonuses: Continue and 2x XP on the game-over
screen (each once per game), a second daily gift (once a day), streak repair (at most once a week),
and +1 free power-up (3 a day in total) from the Shop or from the power-up sheet that opens when the
player taps a power-up that has run out. Closing an ad early gives no reward. Ads are requested
with the maximum ad content rating G. An inappropriate ad can be reported in Settings > Privacy >
"Report an inappropriate ad" (opens an email to support@owlidea.com). Nothing is asked at first
launch: Google's consent form (EEA, UK and Switzerland) and then the App Tracking Transparency
prompt appear once the short tutorial is finished or skipped (to see them, finish or skip the
tutorial on a fresh install). Harf Kombo Premium owners are never shown either prompt, and no ad
SDK starts for them; after a refund they are asked once the home screen is back in front, never over
a game. When consent does not allow ads, the rewarded offers are hidden.

IN-APP PURCHASES. Harf Kombo Premium (harftas.remove_ads, non-consumable, formerly "Reklamsız Oyun"):
no ads at all, every bonus above is granted instantly with the same limits (so the 3 free power-ups
a day that every player gets come with no ad), a doubled daily gift, the exclusive Royal theme and a
one-time welcome gift of 5 of each power-up. A refund removes Premium and the Royal theme.
Power-up packs: harftas.powerups_small (3 of each) and harftas.powerups_large (10 of each),
consumables. "Restore purchases" is in the Shop and in Settings.
```

## D. Mağaza kayıtları (paralel yürür)

| # | İş | Kim | Kontrol |
|---|---|---|---|
| D1 | ✓ Mağaza metinleri girildi: App Store (kayıtlı) ve Play varsayılan mağaza girişi (yeni ad ve güncel açıklamayla 25 Kasım 2026; **taslak** — Play, simge + öne çıkan görsel + ekran görüntüleri yüklenmeden tam kaydetmiyor; Play kontrol panelinde yalnızca bu madde eksik, içerik beyanları 11/11). Play mağaza ayarları: kategori Kelime, e-posta `support@owlidea.com`, web `owlidea.github.io/harftas/destek.html` | Claude ✓ | [elle] |
| D2 | ✓ **Ekran görüntüleri yüklendi** (26 Kasım 2026; çerçeveli "premium" setler, yapay zekâyla üretilmedi — Play beyanı "Öğeleri etiketleme"): App Store Türkçe 10 + İngilizce (ABD) 10 (İngiltere sayfası ABD setini kullanır), Play Türkçe 8 + İngilizce (ABD) 8, hepsi 01→08 sırasında. Kaynak dosyalar git dışında: `docs/magaza-premium-iphone/{tr,en}/{app-store,google-play}/`. Play simgesi `play-simge-512.png`, öne çıkan görsel `one-cikan-gorsel.png` (`docs/magaza-gorselleri-v6/`). Ham kareler (çerçevesiz) `docs/magaza-ham/`, istemler `docs/magaza_ekran_goruntuleri.md`. iPad gerekmez: 1.0 yalnız iPhone (karar 31) | Sen ✓ / Claude ✓ | [elle] |
| D3 | ✓ Play **Veri güvenliği** kaydedildi (16 Kasım 2026; önceki sürüm yalnızca taslaktı): 6 veri türünün kullanım soruları dolduruldu, veri silme bağlantısı `gizlilik.html#veri-silme`. Apple App Privacy yayınlandı | Claude ✓ | [elle] |
| D4 | ✓ Play beyanları tamam: içerik derecelendirmesi (IARC: PEGI 3, ESRB Herkes, IARC 3+; iletişim `support@owlidea.com`), **hedef kitle yalnızca 18+** (13–17 seçilince Google bazı ülkelerde Aile politikasını uyguluyor; uygulamada yaş kontrolü ve çocuklara uygun reklam ayarı olmadığı için), satıcı (tacir) durumu onaylandı | Claude ✓ | [elle] |
| D5 | **Zemberek** sözlük lisansının (Apache 2.0) hukukçuya teyidi; engel listesinin gözden geçirilmesi (`tool/dict/blocklist_tr.txt`) | Sen | [elle] |
| D6 | ✓ **İngilizce mağaza sayfaları** (26 Kasım 2026, karar 32): App Store English (U.S.) + English (U.K.) — ad "Harf Kombo: Turkish Word Game", alt başlık "Place blocks, pop words", tanıtım metni, açıklama (oyunun Türkçe olduğunu açıkça söyler), anahtar kelimeler, destek/pazarlama/gizlilik URL'leri; Play en-US çevirisi (aynı başlık, kısa ve tam açıklama). Varsayılan/birincil dil Türkçe kaldı. Play üretim kanalında **tüm ülkeler/bölgeler hedeflendi** (iOS: 174 ülke, C6). İsteğe bağlı: App Store English (Australia/Canada) | Claude ✓ | [elle] |
| D7 | ✓ **1.2 mağaza görselleri, 87 Play dili** (27 Aralık 2026): her dilde metin, 7 çerçevesiz ekran görüntüsü ve öne çıkan görsel (`docs/magaza-premium/`, git dışında; `test_screens/store_premium_test.dart` üretir). Yapay zekâ beyanı "Öğeleri etiketleme"; 93 değişiklik Google incelemesine gönderildi. Play video yüklemeyi kabul etmez, YouTube bağlantısı ister | Claude ✓ | [elle] |

## E. Son kontrol

| # | İş | Kim | Kontrol |
|---|---|---|---|
| E1 | `dart tool/release_check.dart --tests` → **0 engel** | Claude | [oto] |
| E2 | Gerçek cihazda elle test listesi (`docs/elle_test_listesi.md`) iki platformda | Sen | [elle] |
| E3 | Gerçek cihazda performans (60 FPS) ve soğuk açılış (< 2 sn) | Birlikte | [elle] |

## F. Önerilen (yayını engellemez)

| # | İş | Kim |
|---|---|---|
| F3 | Çökme raporlama (Crashlytics/Sentry): şu an çökmeler yalnızca konsola yazılıyor | Karar Sen, kurulum Claude |
| F4 | 26 arayüz ikonu SVG (şu an kodla çizilen yer tutucu) ve müzik | Sen |
| F5 | RevenueCat → Google developer notifications ("Connect to Google") | Claude |

---

## Tamamlananlar

- [x] Kod: `flutter analyze` temiz, 158 birim testi ve ekran testleri geçiyor (25 Kasım 2026)
- [x] Mobil oyun düzeni, ekran yeniden tasarımları, uygulama içi bildirim/onay panelleri
- [x] Gizlilik metinleri (uygulama içi + `web/gizlilik.html`) AdMob ve RevenueCat'i doğru anlatıyor
- [x] RevenueCat: Harftaş projesi, iOS/Android uygulamaları, 6 ürün, `premium` yetkisi, `default` teklifi, SDK anahtarları `config/prod.json`'da (`docs/revenuecat.md`)
- [x] Play Console: Harftaş uygulaması (`com.owlidea.harftas`, Türkçe, Oyun, Ücretsiz)
- [x] Play servis hesabı RevenueCat'e bağlandı (hesap düzeyi izinler; anahtar kuralı geri açıldı)
- [x] Sürüm: `pubspec.yaml` 1.2.0+5 = `AppInfo.version` (25 Aralık 2026; 1.0.0+1 ile başladı)
- [x] `SKAdNetworkItems`: Google'ın güncel 50 kimliği (`ios/Runner/Info.plist`, kaynak: AdMob 3p-skadnetworks, 30 Ocak 2026)
- [x] `ios/Runner/PrivacyInfo.xcprivacy` eklendi ve Xcode projesine kaydedildi (Xcode olmadığı için derlemeyle doğrulanmadı — ilk iOS arşivinde Privacy Report'a bak)
- [x] Mağaza belgesi güncellendi: açıklamadaki "kişisel veri yok" kaldırıldı, derecelendirme (4+/PEGI 3) ile hedef kitle (13+) ayrıştırıldı, RevenueCat beyanları ve form yanıtları eklendi

## Durum — 26 Kasım 2026

- ✓ Play mağaza kaydı: simge (512) ve öne çıkan görsel yüklendi, taslak kaydedildi (Claude in Chrome).
- ✓ Play lisans testi: "Ekip" listesi (bbayram81@gmail.com, mobile@owlidea.com, kguclu1054@gmail.com) zaten seçili.
- ✓ Play dahili test kullanıcıları: "Ekip" listesi seçildi. **Kalan:** imzalı AAB'yi Dahili test → Yeni sürüm'e yüklemek
  (73,8 MB; Chrome uzantısı en çok 10 MB yükleyebildiği için elle), ardından Play ürünleri ve RevenueCat "Check again".
- ✓ App Store: üç satın alma ürününe inceleme görüntüsü ve İngilizce inceleme notu eklendi (ilk ürünler uygulamayla
  birlikte gönderilir; "Add for Review" son gönderimde).
- ✓ TestFlight: 1.0.0 (1) işlendi; dahili grup "Ekip" (otomatik dağıtım açık), test kullanıcısı mobile@owlidea.com davet edildi.
- ✓ App Store 1.0.0 sürümüne derleme 1 bağlandı.
- **Kalan (sahip):** App Review iletişim bilgisi, ekran görüntüleri (`docs/magaza_ekran_goruntuleri.md`), telefonda test.
- **Son adım:** iki mağazada incelemeye gönderme — yalnızca sahibin açık onayıyla.
