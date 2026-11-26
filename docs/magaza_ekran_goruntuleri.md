# Mağaza ekran görüntüleri — yönerge ve hazır istemler (1.0, Türkçe)

Ham kareler uygulamanın kendi koduyla, mağaza ölçülerinde çizildi (Nunito yazı tipi, açık tema,
gerçek oyun durumları). Sizin işiniz yalnızca **çerçeve + başlık + arka plan** eklemek.

> **Önemli:** Apple ve Google ekran görüntülerinin uygulamayı doğru göstermesini ister. Ham kareyi
> yapay zekâya **yeniden çizdirmeyin**; yalnızca arka planı ve başlığı ürettirip ham kareyi üstüne
> olduğu gibi (kırpmadan, değiştirmeden) yerleştirin.

## Ham kareler

`docs/magaza-ham/` (git'e girmez; yeniden üretmek için `STORE_SHOTS=1 flutter test test_screens`):

| Klasör | Ölçü | Nerede kullanılır |
|---|---|---|
| `iphone-6.3/` | **1206 × 2622** | App Store, "iPhone with Dynamic Island (medium display)" — **zorunlu** (App Store Connect, Kasım 2026) |
| `iphone-6.9/` | 1320 × 2868 | App Store, büyük ekran — isteğe bağlı |
| `play-telefon/` | **1242 × 2208** | Google Play, telefon (2–8 adet; **mutlaka 9:16**, kenarlar 320–3840 px, en çok 8 MB). Tanıtım için en az 4 kare |
| `ipad-13/` | 2064 × 2752 | Gerekmez: 1.0 yalnız iPhone (karar 31); iPad desteği gelirse kullanılır |

## Kareler ve başlıklar (önerilen sıra)

| Sıra | Ham kare | Başlık | Küçük alt yazı (isteğe bağlı) |
|---|---|---|---|
| 1 | `2_oyun.png` | Blokları diz, kelimeyi patlat | Soldan sağa ya da yukarıdan aşağıya |
| 2 | `3_kombo.png` | Tek hamlede iki kelime: kombo! | Seri yap, çarpanı büyüt |
| 3 | `4_gunluk_bulmaca.png` | Her gün yeni bir bulmaca | Herkes aynı bloklarla oynar |
| 4 | `5_gorevler.png` | Görevler, seviyeler, ödüller | Her gün yeni hedefler |
| 5 | `6_kelime_defteri.png` | Kurduğun her kelime defterinde | |
| 6 (isteğe bağlı) | `7_temalar.png` | Sana uyan tema, rahat oyun | Renk körlüğü ve sol el desteği |
| 7 (isteğe bağlı) | `1_ana_ekran.png` | İnternetsiz, hesapsız, hemen oyna | |

App Store en az 1, en çok 10; Play en az 2, en çok 8 kare ister. İlk 3 kare en çok görülenlerdir.

## Ortak tasarım (her karede aynı)

- **Tuval:** ham karenin ölçüsü (App Store 1206 × 2622, Play 1242 × 2208). 1320 × 2868 ile hazırlandıysa 1206 × 2622'ye küçültülebilir (oranlar neredeyse aynı).
- **Arka plan:** koyu deniz yeşili `#0E6F6B` → `#0A4F4C` yukarıdan aşağıya hafif degrade. Arka planda
  dağınık, hafif bulanık, %12–15 opak 3B harf karoları (fildişi `#FCF8EE`, sağ alt köşede küçük puan
  rakamı) — uygulama simgesi ve öne çıkan görseldeki karolarla aynı tarz.
- **Başlık:** üstteki ~%17'lik alanda, ortalı, en çok 2 satır; Nunito ExtraBold, fildişi `#FCF8EE`
  (~96 px). Alt yazı varsa Nunito SemiBold, `#D5ECEA`, başlığın ~%45'i.
- **Ekran:** ham kare, tuval genişliğinin ~%82'si, köşeleri ~%6 yuvarlatılmış; ince koyu çerçeve
  (`#17213A`, 10–14 px) ya da gerçek bir iPhone çerçevesi; altında yumuşak gölge. Kare tuvalin
  altına taşabilir (kırpılmış telefon görünümü), ama oyun tahtası tam görünmeli.
- **Kaçının:** "1 numara", "en iyi" gibi kanıtlanamaz iddialar, fiyat, başka oyunların adı, emoji,
  ham karenin üstüne yazı.

## Hazır istemler (tasarım ya da yapay zekâ aracına yapıştırın)

Genel istem — her kare için `[BAŞLIK]`, `[ALT YAZI]`, `[TUVAL]` ve ham kareyi değiştirin:

```
[TUVAL] piksel dikey bir mobil oyun mağaza görseli tasarla. Arka plan: #0E6F6B'den #0A4F4C'ye
yukarıdan aşağıya yumuşak degrade; arka planda rastgele dağılmış, hafif bulanık, %12-15 opak,
fildişi (#FCF8EE) renkli, köşesinde küçük puan rakamı olan 3B harf karoları. Üstte ortalı, iki
satırı geçmeyen başlık: "[BAŞLIK]" — Nunito ExtraBold, fildişi #FCF8EE, büyük ve okunaklı. Başlığın
altında daha küçük alt yazı: "[ALT YAZI]" — Nunito SemiBold, açık yeşil #D5ECEA. Alt kısımda,
genişliğin %82'si kadar, köşeleri yuvarlatılmış, ince lacivert (#17213A) çerçeveli bir telefon
ekranı alanı ve altında yumuşak gölge bırak. Bu ekran alanına ekteki ekran görüntüsünü OLDUĞU GİBİ
yerleştir: yeniden çizme, kırpma, renklerini ya da yazılarını değiştirme. Sade, premium, sıcak.
```

Kare kare:

1. `[BAŞLIK]` Blokları diz, kelimeyi patlat — `[ALT YAZI]` Soldan sağa ya da yukarıdan aşağıya — ham: `2_oyun.png`
2. `[BAŞLIK]` Tek hamlede iki kelime: kombo! — `[ALT YAZI]` Seri yap, çarpanı büyüt — ham: `3_kombo.png`
3. `[BAŞLIK]` Her gün yeni bir bulmaca — `[ALT YAZI]` Herkes aynı bloklarla oynar — ham: `4_gunluk_bulmaca.png`
4. `[BAŞLIK]` Görevler, seviyeler, ödüller — `[ALT YAZI]` Her gün yeni hedefler — ham: `5_gorevler.png`
5. `[BAŞLIK]` Kurduğun her kelime defterinde — alt yazı yok — ham: `6_kelime_defteri.png`
6. `[BAŞLIK]` Sana uyan tema, rahat oyun — `[ALT YAZI]` Renk körlüğü ve sol el desteği — ham: `7_temalar.png`
7. `[BAŞLIK]` İnternetsiz, hesapsız, hemen oyna — alt yazı yok — ham: `1_ana_ekran.png`

## Teslim

Bitenleri şu klasörlere aynı sıra numarasıyla koyun; Claude in Chrome ile ben yüklerim:

- `docs/magaza-son/iphone-6.3/1.png … 5.png` (1206 × 2622, PNG ya da JPG, saydamlık yok)
- `docs/magaza-son/play-telefon/1.png … 5.png` (1242 × 2208, 9:16)

Ölçü birebir tutmalı; App Store farklı ölçüyü reddeder.
