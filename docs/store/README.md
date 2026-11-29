# Harf Kombo 1.1 — mağaza paketi (Türkçe, İngilizce, Almanca)

Tarih: 29 Kasım 2026 · Dal: `cok-dilli-1.1` · Karar 33

## Hazır olanlar

| Ne | Nerede | Not |
|---|---|---|
| Mağaza metinleri, 20 App Store dili | `docs/store/listing.json` (`python3 tool/store/translations.py` üretir ve Apple sınırlarını denetler) | Her açıklama "kelime dilleri: Türkçe, İngilizce, Almanca" der |
| Ham ekran görüntüleri, dil başına 7 kare | `docs/magaza-ham/{tr,en,de}/iphone-6.9/` **1320 × 2868** · `iphone-6.3/` 1206 × 2622 · `play-telefon/` 1242 × 2208 | `STORE_SHOTS=1 flutter test test_screens --plain-name "store shots"` |
| Ham App Preview videosu, dil başına | `docs/magaza-video/{tr,en,de}/app_preview_<dil>.mp4` — **886 × 1920, 30 fps, 27 sn**, H.264 + sessiz stereo AAC | `PREVIEW_VIDEO=1 flutter test test_screens --plain-name "preview video"` |
| Uygulama simgesi | Var (`assets/branding/app_icon_ios_1024.png`) | Yeni simge gerekmez |

Ekran görüntüsü ve video dili hangi mağaza diline: **tr → tr**, **de-DE → de**, öteki 18 dil → **en**
(oyun o dillerde İngilizce açılır).

Ham kareleri yapay zekâya **yeniden çizdirmeyin**: yalnızca arka plan + başlık üretip ham kareyi üstüne
olduğu gibi koyun (Apple ve Google ekranın uygulamayı doğru göstermesini ister). Ortak tasarım
`docs/magaza_ekran_goruntuleri.md` ile aynı: koyu deniz yeşili degrade `#0E6F6B → #0A4F4C`, dağınık
fildişi `#FCF8EE` harf karoları, Nunito ExtraBold başlık.

## Sizden istenenler

1. **Mağaza kartları:** 3 dil × 7 kare = 21 görsel, **1320 × 2868** PNG/JPG (saydamlık yok). 6,3″ (1206 × 2622)
   ve Play (1242 × 2208) sürümlerini ben küçültüp kırparım; isterseniz onları da ayrı üretin.
   Başlıklar aşağıdaki tabloda.
2. **Ürün sayfası başlık görseli:** 3840 × 1646, dil başına 1 (tr, en, de).
3. **Arama sonucu görseli:** 3840 × 2560, dil başına 1 (tr, en, de).
4. **Video (isteğe bağlı kurgu):** ham videolar kullanılabilir durumda. İsterseniz başa/sona başlık
   kartı ve müzik ekleyin. Müzik sizin ya da lisanslı olmalı; üçüncü taraf sesi koymuyoruz.
   Apple: 15–30 sn, 886 × 1920, 30 fps.
5. **Almanca kelime listesini anadili konuşan birine gözden geçirtin (önerilir):**
   `tool/dict/de/out/blocked.txt` (çıkarılanlar) ve `tool/dict/de/out/common.txt` (oyunun ele dağıttığı
   kelimeler). Uygunsuz kelime görülürse `tool/dict/de/blocklist_de.txt`'ye eklenir.
6. **Yayın öncesi zorunlu:** `sozluk/de_common.txt` GitHub Pages'te
   `https://owlidea.github.io/harftas/sozluk/de_common.txt` adresinde yayında olmalı (CC BY-SA 4.0 şartı).
   Dal `main`'e birleşince Pages yayımlar; adresi birlikte kontrol ederiz.

Teslim klasörleri (aynı sıra numarasıyla):
`docs/magaza-son/{tr,en,de}/iphone-6.9/1.png … 7.png`, `docs/magaza-son/{tr,en,de}/header-3840x1646.png`,
`docs/magaza-son/{tr,en,de}/search-3840x2560.png`.

## Kart başlıkları

| # | Ham kare | TR başlık / alt yazı | EN headline / subline | DE Überschrift / Unterzeile |
|---|---|---|---|---|
| 1 | `2_oyun.png` | Blokları diz, kelimeyi patlat / Soldan sağa ya da yukarıdan aşağıya | Place blocks, pop words / Read left to right or top to bottom | Blöcke setzen, Wörter knacken / Von links nach rechts oder von oben nach unten |
| 2 | `3_kombo.png` | Tek hamlede iki kelime: kombo! / Seri yap, çarpanı büyüt | Two words at once: combo! / Chain words, grow your multiplier | Zwei Wörter auf einmal: Kombo! / Wörter in Folge, Multiplikator steigt |
| 3 | `4_gunluk_bulmaca.png` | Her gün yeni bir bulmaca / Herkes aynı bloklarla oynar | A new puzzle every day / Everyone plays the same blocks | Jeden Tag ein neues Rätsel / Alle spielen dieselben Blöcke |
| 4 | `5_gorevler.png` | Görevler, seviyeler, ödüller / Her gün yeni hedefler | Missions, levels, rewards / New goals every day | Missionen, Level, Belohnungen / Jeden Tag neue Ziele |
| 5 | `6_kelime_defteri.png` | Kurduğun her kelime defterinde / — | Every word in your Word Book / — | Jedes Wort in deiner Wortsammlung / — |
| 6 | `7_temalar.png` | Sana uyan tema, rahat oyun / Renk körlüğü ve sol el desteği | Your theme, your way / Colour-blind and left-handed modes | Dein Design, dein Spiel / Farbenblind- und Linkshänder-Modus |
| 7 | `1_ana_ekran.png` | 3 dilde oyna / Türkçe, İngilizce, Almanca · internetsiz | Play in 3 languages / English, German, Turkish · offline | In 3 Sprachen spielen / Deutsch, Englisch, Türkisch · offline |

## Görsel üretim istemleri (İngilizce, yapıştırmaya hazır)

### A. Mağaza kartı (21 adet; her biri için `[HEADLINE]`, `[SUBLINE]` ve ham kareyi değiştirin)

```
Design a vertical mobile app store screenshot card, exactly 1320 x 2868 pixels, no transparency.
Background: smooth top-to-bottom gradient from deep teal #0E6F6B to #0A4F4C. Scattered across the
background: a few softly blurred 3D letter tiles in ivory #FCF8EE with a tiny score number in the
bottom-right corner of each tile, 12-15% opacity, randomly rotated, never behind the headline.
Top 17% of the canvas: centered headline "[HEADLINE]" in a rounded geometric sans-serif like Nunito
ExtraBold, ivory #FCF8EE, about 96 px, at most two lines. Under it, smaller subline "[SUBLINE]" in
Nunito SemiBold, light mint #D5ECEA, about 44 px (omit if empty).
Lower part: a phone screen area 82% of the canvas width, corners rounded ~6%, thin navy #17213A
frame 12 px, soft drop shadow; it may run off the bottom edge but the game board must stay fully
visible. Place the attached screenshot inside that screen area EXACTLY AS IT IS: do not redraw,
crop, recolour, retouch or change any text or letter in it.
Clean, premium, warm, uncluttered. No other text, no logos, no prices, no emoji, no device brand
marks, no claims like "best" or "#1".
```

### B. Ürün sayfası başlık görseli, 3840 × 1646 (dil başına: `[HEADLINE]`)

```
Design a wide promotional header image, exactly 3840 x 1646 pixels, for a word puzzle game called
"Harf Kombo". Background: deep teal gradient #0E6F6B to #0A4F4C with soft light from the upper left.
Left half: the game title spelled with glossy 3D square letter tiles — "HARF" on ivory #FCF8EE tiles
with dark navy #17213A letters and "KOMBO" on teal #128C86 tiles with ivory letters, each tile with
a small score number in its bottom-right corner; under it the headline "[HEADLINE]" in Nunito
ExtraBold, ivory #FCF8EE. Right half: a cluster of ivory letter tiles on an 8x8 board just bursting
into soft sparkles, as if a word was completed, with a small "x2" combo badge. Keep all text and
important shapes inside the central 3000 x 1300 area (edges may be cropped on some devices).
Premium, cheerful, clean. No other words, no prices, no device frames, no people.
```
Headline: TR `Blokları diz, kelimeyi patlat` · EN `Place blocks, pop words` · DE `Blöcke setzen, Wörter knacken`

### C. Arama sonucu görseli, 3840 × 2560 (dil başına: `[HEADLINE]`, `[SUBLINE]`)

```
Design a promotional image, exactly 3840 x 2560 pixels, for the word puzzle game "Harf Kombo".
Background: deep teal gradient #0E6F6B to #0A4F4C, a few blurred ivory letter tiles at 12% opacity.
Top center: headline "[HEADLINE]" in Nunito ExtraBold, ivory #FCF8EE, and below it "[SUBLINE]" in
Nunito SemiBold, mint #D5ECEA. Center/bottom: a large 8x8 puzzle board in warm beige with glossy
ivory 3D letter tiles (dark navy letters, tiny score numbers in the corner); one horizontal and one
vertical word share a letter and glow softly as they pop, with gentle sparkles and an "x2" badge.
Keep all text inside the central 3200 x 2200 area. Clean, premium, warm. No other text, no prices,
no device frames, no people. Letters on the tiles must be: [WORD_ACROSS] across and [WORD_DOWN] down.
```
TR: `[HEADLINE]` Kelime kur, patlat, kombo yap · `[SUBLINE]` Her gün yeni bir bulmaca · `KAR` yatay, `KALEM` dikey
EN: `[HEADLINE]` Build words, pop them, chain combos · `[SUBLINE]` A new puzzle every day · `SUN` across, `SNOW` down
DE: `[HEADLINE]` Wörter bauen, platzen lassen, Kombos landen · `[SUBLINE]` Jeden Tag ein neues Rätsel · `EIS` waagerecht, `ERBSE` senkrecht

(Yapay zekâ harfleri bozabilir; karolardaki kelimenin doğru yazıldığını kontrol edin. Bozuksa bu
alanı boş bırakıp kelimeyi ben ham oyun görüntüsünden ekleyebilirim.)
