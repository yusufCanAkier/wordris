# Bölüm dengesi: ölçümler

Bölümlerin sayıları (harf yardımı, hedef büyüklüğü, yıldız eşikleri) elle
tahmin edilmez; gerçek oyun kurallarını oynayan bir botla ölçülür. Bu belge
ölçümün nasıl yapıldığını ve son sonuçları tutar. Bölümlerin nasıl oynandığı:
[bolumler.md](bolumler.md).

## Yöntem

- Bot, `wordris_core` içindeki gerçek oyunu oynar (`packages/wordris_core/lib/sim.dart`);
  ayrı bir kural kopyası yoktur. Harf dağıtımı, engeller, hedefler ve kayıp
  kuralı oyundakiyle aynıdır.
- **Gündelik bot** puan getiren hamlelerin %40'ını görür ve gördüklerinden
  bölümün hedefine en çok yarayanı oynar; hiçbirini görmediğinde bir kelimeye
  zemin hazırlayan bir hamle yapar. **Dikkatli bot** %80'ini görür. Joker,
  Mixer ve "Devam et" kullanmaz: ölçülen şey ilk denemede geçme oranıdır.
- Her bölüm, her dilde 200 kez oynatılır.
- Yıldız eşikleri gündelik botun kazandığı oyunlardaki hamle sayısından gelir:
  3 yıldız %35'lik dilim, 2 yıldız %75'lik dilim.
- Bir bölümün sayıları iki dilde ortaktır. Diller arasındaki fark üç yerden
  kapatılır: İngilizce'de harf yardımı 0,10 düşük ve puan hedefi 0,93 katıdır
  (`GameConfig.assistDelta`, `scoreGoalFactor`); başlangıç tahtası her dil
  için ayrı seçilir (bölüm dosyasındaki `layout`).

Komutlar:

```sh
dart run tool/sim/sim.dart --levels 1-60            # geçme oranı ve hamle dağılımı
dart run tool/sim/sim.dart --levels 1-60 --write    # yıldız eşiklerini dosyalara yaz
dart run tool/sim/sim.dart --notice 0.8             # dikkatli bot
dart run tool/sim/sim.dart --bonus                  # bonus kademe eşikleri
dart run tool/sim/tune.dart                         # ilk 60 bölümü tasarımdaki orana getir
dart run tool/sim/try.dart 55 assist=0,0.1 goal=14,18   # tek bölümde "ya şöyle olsaydı"
dart run tool/levels/generate.dart                  # 61-300 arası bölümleri üret
dart run tool/sim/mixer_stats.dart                  # Mixer'in etkisi (zor ve boss bölümler)
```

## Kural: kelime listesi her değiştiğinde bölümler yeniden ayarlanır

Bir bölümün zorluğu sayılarından çok başlangıç tahtasından gelir, tahta da
kelime listesinden türetilir. Aynı sayılarla yalnızca tahtası farklı olan bir
zor bölüm %38 ile %97 arasında her oranı verebiliyor (25. bölüm, Türkçe, 24
tahta). Bu yüzden bir dilin oyun listesine (`assets/dict/<dil>.txt`) dokunan
her değişiklik (yeni kaynak, yeni süzgeç, tek bir kelime bile) o dildeki
bölümlerin geçme oranlarını oynatır; ölçülmeden yayına çıkmaz. Aynı kural harf
dağıtımı, puanlama ya da bir oyun kuralı değiştiğinde de geçerlidir. Yeni bir
dil eklenince de aynı adımlar o dil için uygulanır.

Yalnızca geniş liste (`<dil>.wide.txt`) ya da gizli kelime işaretleri
değişiyorsa bölümler etkilenmez: bölümlerde yalnızca oyun katmanı patlar.
Gizli bir kelime oyun katmanına girer ya da çıkarsa harf dağıtımı değişir ve
kural geçerlidir.

Sıra (depo kökünden; toplam süre dört çekirdekte yaklaşık 50 dakika):

```sh
# 1. Listeleri üret, ders senaryolarını yeni listeyle yeniden çiz.
dart run tool/dict/build_dict.dart
dart run tool/levels/mixer_script.dart       # 4. bölüm
dart run tool/levels/wild_script.dart        # 17. bölüm
flutter test test/levels_test.dart           # 1, 2, 6, 17. bölümlerin yönlendirmeli hamleleri

# 2. Önce ölç: kayma var mı?
dart run tool/sim/sim.dart --levels 1-60

# 3. İlk 60 bölümü tasarımdaki oranlara getir. Önce sayıları belirleyen dil
#    (Türkçe), sonra her bir diğer dil için yalnızca tahta seçimi.
dart run tool/sim/tune.dart --write
dart run tool/sim/tune.dart --lang en --write

# 4. 61-300 arası bölümleri yeniden üret (yaklaşık 30 dakika).
dart run tool/levels/generate.dart

# 5. Yıldız eşiklerini yaz, bonus eşiklerini ölç.
dart run tool/sim/sim.dart --write --report build/denge.md
dart run tool/sim/sim.dart --bonus

# 6. Denetle.
flutter test
(cd packages/wordris_core && dart test)
```

Adımların açıklaması:

- **1.** `test/levels_test.dart` ders senaryolarını denetler: yönlendirilen
  hamle yalnızca söylenen kelimeyi patlatmalı. Yeni listede aynı hamle ikinci
  bir kelime de yapıyorsa (Türkçe'de `KU.AT` üzerine Ş, KUŞA'yı da yapıyordu)
  `assets/levels/scripts.<dil>.json` içindeki tahta elle değiştirilir.
- **3.** `tune.dart` her bölüm için "HEDEF DIŞI" (`OFF TARGET`) yazdıysa o
  bölüm elle ele alınır: `dart run tool/sim/try.dart <bölüm> assist=… goal=…`
  ile sayılar, bölüm dosyasındaki `layout` ile başka bir tahta denenir. Ders
  bölümlerinin (senaryolu olanların) tahtası değiştirilmez.
- **5.** Bonus eşikleri kuralına göre `GameConfig.bonusThresholds` içine elle
  yazılır (bronz = rastgele seçen botun medyanının 0,65 katı, gümüş = 1,2 katı,
  altın = en uzunu seçen botun medyanının 0,8 katı; ücretsiz karışımlı satır).
- **Sonra** bu belge (özet, bölüm tablosu, 61–300 özeti), `docs/bolumler.md`
  içindeki bonus eşikleri ve tasarım belgesindeki 60 bölüm tablosu güncellenir.
  Mixer ve joker ölçümleri (`tool/sim/mixer_stats.dart`) zor ve boss
  bölümlerine bağlıdır; onlar da yeniden koşulmalıdır.

Bölüm sayıları iki dilde ortaktır ve Türkçe'ye göre belirlenir; diğer diller
yalnızca kendi tahtasını seçer. Bu yüzden Türkçe listedeki bir değişiklik
bütün dilleri, başka bir dildeki değişiklik yalnızca o dili etkiler (o dil
için 3. adımın ikinci satırı, 4 ve 5. adımlar).

## Özet (8 Aralık 2026)

> Bu özet ve aşağıdaki bölüm tabloları 8 Aralık'taki kelime listeleriyle
> ölçüldü. Listeler 9 Aralık'ta değişti; güncel ölçüm "Kelime listeleri
> değiştikten sonra" başlığındadır.

İlk 60 bölüm, gündelik bot:

| | Türkçe | İngilizce |
| --- | --- | --- |
| Ortalama geçme oranı | %90,4 | %91,9 |
| Kelime başına puan (ham) | 7,06 | 6,54 |
| Kelime başına hamle | 3,02 | 2,98 |
| Öğretici bölümler (14) | %100 | %99,9 |
| Normal bölümler (35) | %94,7 (en düşük %75) | %95,2 (en düşük %78) |
| Zor bölümler (6) | %70,8 | %79,0 |
| Boss bölümleri (5) | %59,0 | %64,4 |

Dikkatli botta ortalama Türkçe %95,3, İngilizce %95,9; boss bölümleri
Türkçe %80,2, İngilizce %81,8. Yani zorluk dikkati ödüllendiriyor.

Ayardan önce, tasarımdaki sayılarla ilk ölçüm Türkçe %92,5, İngilizce %97,9
idi: yeni harf dağıtımı tasarımın varsaydığından kolay çıktı, en çok da zor ve
boss bölümlerinde. Aşağıdaki değişiklikler bunu tasarımın amaçladığı oranlara
geri getirdi.

## Kelime listeleri değiştikten sonra (9 Aralık 2026)

Kelime listeleri katmanlara ayrıldı, Türkçe'ye çekimli biçimler eklendi ve
kaba kelimeler harf dağıtımından çıkarıldı ([sozluk.md](sozluk.md)). **Bölüm
sayıları değiştirilmeden** önce yapılan ölçüm aşağıdadır; yeniden ayarın
sonucu bu başlığın sonundadır. Bu belgedeki diğer tablolar eski listelerle
yapılan ölçümdür. Ölçüm aynı bölüm dosyalarının yeni listelerle sonucudur (gündelik bot, 200 oyun, `sim.dart --levels 1-60`).
1, 4 ve 17. bölümlerin senaryo tahtaları yeni listeye göre yeniden çizildi;
1. bölümün Türkçe tahtası `KU.AT` yerine `KU.EL` oldu (Ş artık KUŞA'yı da
tamamlıyordu).

| | Türkçe: önce → sonra | İngilizce: önce → sonra |
| --- | --- | --- |
| Ortalama geçme oranı | %90,4 → %95,4 | %91,9 → %94,4 |
| Kelime başına puan (ham) | 7,06 → 7,34 | 6,55 → 6,66 |
| Kelime başına hamle | 3,02 → 2,88 | 2,98 → 2,94 |
| Öğretici bölümler (14) | %100 → %99,8 | %99,9 → %99,9 |
| Normal bölümler (35) | %94,7 → %97,4 | %95,2 → %97,6 |
| Zor bölümler (6) | %70,8 → %91,3 | %79,0 → %83,2 |
| Boss bölümleri (5) | %59,0 → %75,8 | %64,4 → %72,4 |

Oyun kolaylaştı; zor ve boss bölümleri tasarımdaki oranların üstünde. 10
puandan fazla kayan bölümler (geçme oranı, önce → sonra):

| Bölüm | Tür | Türkçe | İngilizce |
| --- | --- | --- | --- |
| 15 | zor | %76 → %99 | %82 → %93 |
| 20 | boss | %68 → %80 | %76 → %83 |
| 25 | zor | %71 → %92 | %77 → %91 |
| 30 | boss | %66 → %94 | %68 → %89 |
| 35 | zor | %73 → %89 | %74 → %59 |
| 39 | normal | %84 → %78 | %89 → %100 |
| 40 | boss | %58 → %73 | %60 → %62 |
| 45 | zor | %60 → %81 | %70 → %66 |
| 47 | normal | %75 → %95 | %84 → %99 |
| 49 | normal | %79 → %100 | %79 → %89 |
| 50 | boss | %53 → %72 | %61 → %63 |
| 52 | normal | %83 → %98 | %78 → %100 |
| 54 | normal | %81 → %91 | %82 → %93 |
| 55 | zor | %49 → %90 | %73 → %93 |
| 58 | normal | %83 → %97 | %90 → %98 |
| 60 | boss | %50 → %60 | %57 → %65 |

Kaymanın iki nedeni var:

- **Tahta yeniden çekiliyor.** Her bölüm tek bir başlangıç tahtasıyla ölçülür
  ve o tahta kelime listesine bağlıdır. Listedeki küçük bir değişiklik bile
  tahtaları değiştirir; zor ve boss bölümlerinin sayıları ise eski tahtalara
  göre ayarlanmıştı. İngilizce oyun listesindeki kelimeler aynı kaldığı hâlde
  (yalnızca 86 kaba kelime harf dağıtımından çıktı) İngilizce'nin de kayması
  bundandır. Türkçe'de yalnızca şapkalı 261 madde eklendiğinde bile (çekimli
  biçim yokken) ortalama %92,9, zor %82,2, boss %76,6 oldu.
- **Türkçe'de daha çok kelime patlıyor.** Çekimli biçimler oyun katmanına
  girdikçe geçme oranı düzenli olarak artıyor:

| Oyun katmanına giren çekimli biçimler | Türkçe oyun listesi | Ortalama | Zor | Boss |
| --- | --- | --- | --- | --- |
| Eski liste | 7.803 | %90,4 | %70,8 | %59,0 |
| Hiçbiri (yalnızca maddeler) | 8.064 | %92,9 | %82,2 | %76,6 |
| En sık 5.000 biçim arasındakiler | 9.713 | %93,0 | %84,5 | %70,4 |
| En sık 10.000 | 11.302 | %94,0 | %85,2 | %72,2 |
| En sık 20.000 | 14.272 | %94,8 | %86,5 | %72,6 |
| En sık 40.000 | 19.471 | %95,3 | %86,0 | %76,8 |
| Hepsi (seçilen) | 31.746 | %95,4 | %91,3 | %75,8 |

Eşik `tool/dict/build_dict.dart` içindeki `turkishPlayFormRank` sayısıdır.
Hangi eşik seçilirse seçilsin bölümlerin yeniden ayarlanması gerekiyor; bu
yüzden eşik zorluğa göre değil, oyuncunun kurduğu yaygın bir kelimenin
patlaması ölçütüne göre seçildi.

Bonus turu, aynı botlarla ve ücretsiz karışımla (botlar yalnızca oyun
katmanındaki kelimeleri bulur):

| | Rastgele seçen, medyan | En uzunu seçen, medyan | Kurala göre eşikler | Koddaki eşikler |
| --- | --- | --- | --- | --- |
| Türkçe | 98 → 97 | 200 → 236 | 65 / 115 / 190 | 65 / 120 / 160 |
| İngilizce | 88 → 93 | 220 → 224 | 60 / 110 / 180 | 55 / 105 / 175 |

### Yeniden ayar (9 Aralık 2026)

Yukarıdaki kayma aynı gün giderildi: `tune.dart --write` (Türkçe, sonra
`--lang en`), `generate.dart`, `sim.dart --write` ve bonus eşikleri. 25.
bölümün iki dilde, 55. bölümün İngilizce tahtası elle seçildi (`try.dart`
ile 24–40 tahta denenerek). İlk 60 bölüm, gündelik bot:

| | Hedef (tasarım) | Türkçe | İngilizce |
| --- | --- | --- | --- |
| Ortalama | — | %90,9 | %90,8 |
| Zor bölümler (6) | %71,7 | %71,8 | %74,7 |
| Boss bölümleri (5) | %58,4 | %60,2 | %57,8 |
| Normal bölümler (35) | — | %95,0 | %94,6 |

Hedefin 4 puandan fazla dışında kalan zor ve boss bölümleri: İngilizce 20
(%68, hedef %72), 55 (%60, hedef %52). Normal bölümlerin bazıları hedefin
üstünde (16, 24, 34: %100); normal bölümlerde tasarımın alt sınırı aşılmadıkça
ayar yapılmaz. 49. bölümde ayar aracının önerdiği dördüncü buz tahtaya
sığmadığı için sayı 3'te bırakıldı, harf yardımı 0,20 → 0,10 (Türkçe %76,
İngilizce %92; hedef %78).

61–300: 240 bölümün 16'sı en az bir dilde türünün aralığı dışında
(65, 82, 83, 90, 105, 150, 200, 210, 220, 250, 255, 263, 275, 278, 295, 300).
En büyük sapma 300. bölüm İngilizce (%17; Türkçe %48); 200 ve 295 İngilizce
(%44, %47) fazla zor.

Bonus eşikleri (ücretsiz karışımla, kurala göre): Türkçe 65 / 120 / 160 →
65 / 115 / 190, İngilizce 55 / 105 / 175 → 60 / 110 / 180.

## İlk 60 bölüm

"Hedef" sütunu tasarımın o bölüm için istediği Türkçe geçme oranıdır.
"Gündelik" ve "Dikkatli" ölçülen oranlardır.

| No | Tür | Yardım | Hedef | TR gündelik | TR dikkatli | TR 3★ / 2★ | TR medyan hamle | EN gündelik | EN dikkatli | EN 3★ / 2★ | EN medyan hamle |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Öğretici | 1,00 | %100 | %100 | %100 | 2 / 4 | 2 | %100 | %100 | 2 / 4 | 2 |
| 2 | Öğretici | 0,80 | %100 | %100 | %100 | 6 / 9 | 6 | %100 | %100 | 6 / 9 | 6 |
| 3 | Öğretici | 0,60 | %100 | %100 | %100 | 6 / 10 | 8 | %100 | %100 | 5 / 8 | 6 |
| 4 | Öğretici | 0,60 | %100 | %100 | %100 | 7 / 9 | 7 | %100 | %100 | 5 / 8 | 6 |
| 5 | Normal | 0,50 | %100 | %100 | %100 | 9 / 13 | 11 | %100 | %100 | 13 / 16 | 14 |
| 6 | Öğretici | 0,60 | %100 | %100 | %100 | 5 / 7 | 5 | %100 | %100 | 7 / 10 | 7 |
| 7 | Öğretici | 0,50 | %100 | %100 | %100 | 13 / 27 | 16 | %99 | %100 | 12 / 29 | 17 |
| 8 | Öğretici | 0,45 | %100 | %100 | %100 | 12 / 16 | 13 | %100 | %100 | 14 / 18 | 15 |
| 9 | Normal | 0,40 | %100 | %100 | %100 | 13 / 18 | 14 | %100 | %100 | 18 / 24 | 20 |
| 10 | Zor | 0,35 | %94 | %96 | %100 | 27 / 49 | 34 | %98 | %100 | 16 / 28 | 20 |
| 11 | Normal | 0,40 | %100 | %100 | %100 | 19 / 24 | 21 | %100 | %100 | 18 / 21 | 19 |
| 12 | Öğretici | 0,40 | %100 | %100 | %100 | 3 / 8 | 5 | %100 | %100 | 3 / 6 | 4 |
| 13 | Öğretici | 0,40 | %99 | %100 | %100 | 8 / 14 | 10 | %100 | %100 | 5 / 9 | 6 |
| 14 | Öğretici | 0,35 | %100 | %100 | %100 | 15 / 21 | 17 | %100 | %100 | 10 / 14 | 11 |
| 15 | Zor | 0,25 | %80 | %76 | %80 | 30 / 45 | 36 | %82 | %83 | 32 / 47 | 37 |
| 16 | Normal | 0,35 | %92 | %98 | %100 | 33 / 59 | 40 | %100 | %100 | 18 / 42 | 24 |
| 17 | Öğretici | 0,35 | %100 | %100 | %100 | 18 / 23 | 20 | %100 | %100 | 15 / 19 | 16 |
| 18 | Normal | 0,30 | %98 | %99 | %100 | 28 / 36 | 31 | %100 | %100 | 22 / 32 | 26 |
| 19 | Normal | 0,35 | %97 | %100 | %100 | 13 / 23 | 16 | %100 | %100 | 7 / 26 | 14 |
| 20 | Boss | 0,10 | %72 | %68 | %88 | 49 / 102 | 65 | %76 | %98 | 40 / 96 | 50 |
| 21 | Normal | 0,35 | %100 | %100 | %100 | 15 / 19 | 16 | %100 | %100 | 16 / 20 | 17 |
| 22 | Öğretici | 0,40 | %100 | %100 | %100 | 2 / 5 | 3 | %99 | %100 | 6 / 14 | 8 |
| 23 | Normal | 0,30 | %93 | %100 | %99 | 10 / 21 | 14 | %96 | %98 | 18 / 30 | 22 |
| 24 | Normal | 0,30 | %93 | %90 | %99 | 30 / 77 | 45 | %100 | %100 | 21 / 39 | 27 |
| 25 | Zor | 0,10 | %72 | %71 | %89 | 43 / 52 | 46 | %77 | %91 | 45 / 57 | 48 |
| 26 | Normal | 0,30 | %100 | %100 | %100 | 21 / 27 | 23 | %100 | %100 | 24 / 29 | 26 |
| 27 | Normal | 0,30 | %94 | %100 | %100 | 24 / 40 | 30 | %100 | %100 | 12 / 39 | 19 |
| 28 | Normal | 0,30 | %96 | %100 | %99 | 20 / 32 | 24 | %98 | %97 | 25 / 36 | 29 |
| 29 | Normal | 0,25 | %99 | %100 | %100 | 51 / 58 | 53 | %100 | %100 | 44 / 52 | 47 |
| 30 | Boss | 0,25 | %65 | %66 | %92 | 60 / 108 | 78 | %68 | %89 | 53 / 101 | 65 |
| 31 | Normal | 0,30 | %100 | %100 | %100 | 25 / 30 | 27 | %100 | %100 | 16 / 21 | 18 |
| 32 | Normal | 0,30 | %94 | %95 | %100 | 35 / 43 | 38 | %98 | %100 | 32 / 41 | 35 |
| 33 | Öğretici | 0,35 | %100 | %100 | %100 | 15 / 29 | 19 | %100 | %100 | 23 / 40 | 28 |
| 34 | Normal | 0,30 | %92 | %98 | %97 | 31 / 45 | 37 | %99 | %99 | 27 / 40 | 32 |
| 35 | Zor | 0,20 | %70 | %73 | %96 | 36 / 98 | 49 | %74 | %96 | 54 / 95 | 63 |
| 36 | Normal | 0,30 | %100 | %100 | %100 | 23 / 26 | 24 | %100 | %100 | 23 / 29 | 25 |
| 37 | Normal | 0,25 | %92 | %100 | %100 | 17 / 41 | 20 | %95 | %94 | 45 / 82 | 57 |
| 38 | Öğretici | 0,45 | %97 | %100 | %100 | 30 / 38 | 33 | %100 | %100 | 31 / 37 | 33 |
| 39 | Normal | 0,10 | %85 | %84 | %99 | 41 / 53 | 46 | %89 | %97 | 44 / 52 | 47 |
| 40 | Boss | 0,15 | %56 | %58 | %76 | 62 / 106 | 77 | %60 | %73 | 58 / 101 | 66 |
| 41 | Normal | 0,30 | %100 | %100 | %100 | 26 / 30 | 27 | %100 | %100 | 24 / 28 | 26 |
| 42 | Normal | 0,35 | %92 | %98 | %99 | 31 / 70 | 41 | %97 | %99 | 30 / 67 | 43 |
| 43 | Normal | 0,30 | %82 | %87 | %91 | 36 / 50 | 41 | %85 | %89 | 34 / 48 | 39 |
| 44 | Normal | 0,20 | %94 | %97 | %100 | 51 / 62 | 54 | %99 | %100 | 42 / 54 | 47 |
| 45 | Zor | 0,20 | %62 | %60 | %73 | 43 / 49 | 45 | %70 | %81 | 41 / 50 | 45 |
| 46 | Normal | 0,30 | %100 | %100 | %100 | 23 / 28 | 25 | %100 | %100 | 23 / 28 | 25 |
| 47 | Normal | 0,25 | %78 | %75 | %89 | 55 / 116 | 70 | %84 | %90 | 24 / 60 | 35 |
| 48 | Normal | 0,40 | %94 | %94 | %92 | 35 / 65 | 44 | %96 | %96 | 32 / 54 | 38 |
| 49 | Normal | 0,20 | %78 | %79 | %89 | 31 / 88 | 46 | %79 | %91 | 42 / 102 | 60 |
| 50 | Boss | 0,05 | %51 | %53 | %81 | 72 / 109 | 86 | %61 | %79 | 62 / 124 | 81 |
| 51 | Normal | 0,30 | %100 | %100 | %100 | 22 / 28 | 24 | %100 | %100 | 19 / 23 | 21 |
| 52 | Normal | 0,25 | %80 | %83 | %95 | 59 / 71 | 63 | %78 | %94 | 50 / 62 | 54 |
| 53 | Normal | 0,25 | %94 | %100 | %99 | 22 / 52 | 29 | %100 | %100 | 10 / 25 | 15 |
| 54 | Normal | 0,25 | %78 | %81 | %90 | 34 / 44 | 37 | %82 | %86 | 33 / 47 | 39 |
| 55 | Zor | 0,00 | %52 | %49 | %70 | 37 / 41 | 39 | %73 | %89 | 40 / 46 | 42 |
| 56 | Normal | 0,35 | %90 | %93 | %97 | 39 / 47 | 42 | %94 | %97 | 36 / 44 | 38 |
| 57 | Normal | 0,20 | %87 | %90 | %99 | 39 / 84 | 52 | %85 | %96 | 45 / 111 | 62 |
| 58 | Normal | 0,15 | %86 | %83 | %98 | 64 / 75 | 69 | %90 | %98 | 70 / 82 | 74 |
| 59 | Normal | 0,20 | %88 | %89 | %89 | 45 / 62 | 51 | %89 | %87 | 45 / 61 | 51 |
| 60 | Boss | 0,25 | %48 | %50 | %64 | 58 / 108 | 73 | %57 | %70 | 57 / 86 | 65 |

Hedeften 5 puandan çok sapanlar:

- **Türkçe:** zor ve boss bölümlerinin hepsi hedefin ±4 puan içinde. Yedi
  normal bölüm hedeften 6–8 puan kolay: 16 (%98), 23 (%100), 27 (%100),
  34 (%98), 37 (%100), 42 (%98), 53 (%100). Bunlar zaten %92–94 hedefli kolay
  bölümlerdi; zorlaştırmak için ayar yapılmadı.
- **İngilizce:** aynı normal bölümlerin yanında (16, 24, 27, 34, 53: 6–8 puan
  kolay) zor ve boss bölümlerinin bir kısmı hedeften kolay kaldı: 55. bölüm
  21, 50. bölüm 10, 60. bölüm 9, 45. bölüm 8, 47. bölüm 6 puan. Bölüm sayıları
  iki dilde ortak olduğu için fark yalnızca tahta seçimiyle kapatılabildiği
  kadar kapatıldı.

## Tasarıma göre değişen sayılar

Tasarım belgesindeki 60 bölüm tablosuna göre (eski → yeni). Hedef ve yardım
ayarla değişti; yıldız eşikleri ve bot oranı yeniden ölçüldü. Yalnızca en az
bir sayısı değişen bölümler yazılıdır.

| No | Hedef | Yardım | TR 3★ / 2★ | TR gündelik bot |
| --- | --- | --- | --- | --- |
| 1 | — | — | 6 / 8 → 2 / 4 | — |
| 2 | — | — | 9 / 11 → 6 / 9 | — |
| 3 | — | — | 8 / 12 → 6 / 10 | — |
| 4 | — | — | 6 / 10 → 7 / 9 | — |
| 5 | — | — | 11 / 15 → 9 / 13 | — |
| 6 | — | — | 6 / 10 → 5 / 7 | — |
| 7 | — | — | 13 / 25 → 13 / 27 | — |
| 8 | — | — | 11 / 15 → 12 / 16 | — |
| 9 | — | — | 17 / 24 → 13 / 18 | — |
| 10 | — | — | 21 / 39 → 27 / 49 | %94 → %96 |
| 11 | — | — | 17 / 21 → 19 / 24 | — |
| 12 | — | — | 6 / 15 → 3 / 8 | — |
| 13 | — | — | 10 / 21 → 8 / 14 | %99 → %100 |
| 14 | — | — | 13 / 20 → 15 / 21 | — |
| 15 | — | — | 26 / 43 → 30 / 45 | %80 → %76 |
| 16 | — | — | 23 / 67 → 33 / 59 | %92 → %98 |
| 17 | — | — | 16 / 22 → 18 / 23 | — |
| 18 | — | — | 29 / 37 → 28 / 36 | %98 → %99 |
| 19 | — | — | 18 / 53 → 13 / 23 | %97 → %100 |
| 20 | — | 0,25 → 0,10 | 31 / 82 → 49 / 102 | %72 → %68 |
| 21 | — | — | 18 / 24 → 15 / 19 | — |
| 22 | — | — | 5 / 20 → 2 / 5 | — |
| 23 | — | — | 17 / 27 → 10 / 21 | %93 → %100 |
| 24 | — | — | 29 / 59 → 30 / 77 | %93 → %90 |
| 25 | — | 0,15 → 0,10 | 43 / 54 → 43 / 52 | %72 → %71 |
| 26 | — | — | 23 / 30 → 21 / 27 | — |
| 27 | — | — | 26 / 61 → 24 / 40 | %94 → %100 |
| 28 | — | — | 27 / 44 → 20 / 32 | %96 → %100 |
| 29 | — | — | 46 / 57 → 51 / 58 | %99 → %100 |
| 30 | tüm engeller + 60 puan → tüm engeller + 50 puan | 0,20 → 0,25 | 47 / 91 → 60 / 108 | %65 → %66 |
| 31 | — | — | 20 / 26 → 25 / 30 | — |
| 32 | — | — | 35 / 47 → 35 / 43 | %94 → %95 |
| 33 | — | — | 18 / 33 → 15 / 29 | — |
| 34 | — | — | 35 / 51 → 31 / 45 | %92 → %98 |
| 35 | — | — | 30 / 83 → 36 / 98 | %70 → %73 |
| 36 | — | — | 24 / 32 → 23 / 26 | — |
| 37 | — | — | 35 / 86 → 17 / 41 | %92 → %100 |
| 38 | — | — | 32 / 40 → 30 / 38 | %97 → %100 |
| 39 | — | 0,25 → 0,10 | 45 / 57 → 41 / 53 | %85 → %84 |
| 40 | — | 0,20 → 0,15 | 43 / 86 → 62 / 106 | %56 → %58 |
| 41 | — | — | 22 / 28 → 26 / 30 | — |
| 42 | — | — | 25 / 72 → 31 / 70 | %92 → %98 |
| 43 | — | — | 34 / 48 → 36 / 50 | %82 → %87 |
| 44 | — | — | 53 / 65 → 51 / 62 | %94 → %97 |
| 45 | — | 0,25 → 0,20 | 41 / 50 → 43 / 49 | %62 → %60 |
| 46 | — | — | 28 / 35 → 23 / 28 | — |
| 47 | — | — | 35 / 90 → 55 / 116 | %78 → %75 |
| 48 | — | — | 36 / 68 → 35 / 65 | — |
| 49 | — | 0,25 → 0,20 | 40 / 93 → 31 / 88 | %78 → %79 |
| 50 | — | 0,15 → 0,05 | 49 / 94 → 72 / 109 | %51 → %53 |
| 52 | — | 0,20 → 0,25 | 57 / 68 → 59 / 71 | %80 → %83 |
| 53 | — | — | 21 / 52 → 22 / 52 | %94 → %100 |
| 54 | — | — | 33 / 50 → 34 / 44 | %78 → %81 |
| 55 | — | — | 36 / 43 → 37 / 41 | %52 → %49 |
| 56 | — | — | 39 / 48 → 39 / 47 | %90 → %93 |
| 57 | — | 0,30 → 0,20 | 32 / 82 → 39 / 84 | %87 → %90 |
| 58 | — | — | 66 / 78 → 64 / 75 | %86 → %83 |
| 59 | — | 0,30 → 0,20 | 45 / 64 → 45 / 62 | %88 → %89 |
| 60 | — | — | 62 / 114 → 58 / 108 | %48 → %50 |

Bonus kademe eşikleri (ham puan; bronz / gümüş / altın):

| | Eski | Yeni | Ölçüm |
| --- | --- | --- | --- |
| Türkçe | 50 / 90 / 140 | 55 / 100 / 155 | rastgele seçen oyuncu medyan 84, hep en uzunu seçen medyan 191 |
| İngilizce | 50 / 95 / 150 | 55 / 100 / 170 | rastgele 83, en uzun 212 |

Kural tasarımdaki gibi: bronz = rastgele oyuncunun medyanının 0,65 katı,
gümüş = 1,2 katı, altın = en uzunu seçenin medyanının 0,8 katı.

**Ücretsiz Mixer ile yeniden ölçüm (8 Aralık 2026).** Bonus turunda kelime
kalmadığında ücretsiz karışım önerilir ve tur sürer; eşikler bunu hesaba
katacak şekilde yeniden ölçüldü (iki bot da kelime bitince ücretsiz karışımı
alır; reklamlı karışımlar sayılmaz):

| | Mixer'sız (eski) | Ücretsiz Mixer ile (yeni) | Ölçüm |
| --- | --- | --- | --- |
| Türkçe | 55 / 100 / 155 | 65 / 120 / 160 | rastgele 84 → 98, en uzun 191 → 200 |
| İngilizce | 55 / 100 / 170 | 55 / 105 / 175 | rastgele 83 → 88, en uzun 212 → 220 |

Bonus tahtasında kaybetmek olmadığı için kırmızı "tehlike" çerçevesi de
kaldırıldı.

## 61–300: üretilen bölümler

Her bölüm bir şablondan gelir, zorluk basamağına göre ölçeklenir, sonra iki
dilde botla oynatılıp türünün aralığına girene kadar ayarlanır (harf yardımı,
başlangıç tahtası, gerekirse hedef büyüklüğü, engel sayısı ve ön dolgu).

| Tür | Aralık | Türkçe | İngilizce |
| --- | --- | --- | --- |
| Normal (192 bölüm; nefes bölümleri %95 ve üstü) | %78–95 | ort. %90,9 (en düşük %78) | ort. %92,5 (en düşük %79) |
| Zor (24) | %55–72 | ort. %65,3 (%55–72) | ort. %66,6 (%48–82) |
| Boss (24) | %45–60 | ort. %52,1 (%45–60) | ort. %55,6 (%45–67) |

Türkçe'de 240 bölümün hepsi aralığında. İngilizce'de 13 bölüm aralığın
dışında kaldı: 75 (%53) ve 265 (%48) zor bölümleri fazla zor; 95, 115, 165,
275 zor bölümleri (%76–82) ve 90, 100, 190, 210, 270 boss bölümleri (%62–67)
fazla kolay; 93 ve 113 normal bölümleri (%97–98) fazla kolay. Hepsinde Türkçe
aralıkta olduğu için ortak sayılar daha fazla oynatılmadı.

## Mixer'in etkisi (8 Aralık 2026)

Yukarıdaki bütün oranlar Mixer'sız ölçülmüştür; yıldız eşikleri de öyle. Tek
ayrıcalık 4. bölümdür: oyuncu orada önce karıştırmak zorunda olduğu için bot da
önce karıştırır (eşikler bu yüzden değişti: Türkçe 7 / 9, İngilizce 5 / 8).

Mixer'in ne kadar kolaylaştırdığı ayrıca ölçüldü (`tool/sim/mixer_stats.dart`):
30 zor ve 29 boss bölümü, her biri her dilde 200 oyun, gündelik bot. Bot,
puan getiren bir hamle görmediğinde ve tahtada iki satır ya da daha az yer
kaldığında karıştırır.

| | Türkçe | İngilizce |
| --- | --- | --- |
| Mixer'sız geçme oranı | %59,7 | %62,9 |
| En çok 1 Mixer (ücretsiz hak) | %65,2 (+5,5 puan) | %73,1 (+10,2 puan) |
| Bütün haklar (Türkçe 1 + 2 reklamlı, İngilizce 1 + 1 reklamlı) | %73,8 (+14,1 puan) | %77,2 (+14,3 puan) |
| Denenen karışım (3 Mixer koşulunda) | 23.819 | 22.882 |
| "İşe yaramaz" çıkan | %0,5 | %3,4 |
| 200 denemede kelimesiz düzen bulunamayıp onarılan | %0,0 | %0,0 |
| Hamle çıkmadığı için tepsi harfi değişen | %7,4 | %23,4 |
| Karışım başına ortalama açıklık | 1,98 | 1,35 |

Bot karışımı en iyi anda (hamle göremediğinde) kullandığı için bu sayılar üst
sınıra yakındır.

### Mixer'in gücü: `GameConfig.mixCandidates`

Karışım, kabul edilebilir düzenlerden birkaç adayı karşılaştırır ve en çok
açıklık bırakanı seçer; aday sayısı azaldıkça Mixer zayıflar. İlk sürümde aday
sayısı her dilde 30'du ve etki tasarımın hedefinin (zor ve boss bölümlerde 1
Mixer +6 ila +8 puan, 3 Mixer +12 ila +14 puan) üstündeydi. Yardımların oyunu
fazla kolaylaştırmaması için aday sayısı dile göre düşürüldü: **Türkçe 8,
İngilizce 2**.

Aday sayısına göre kazanç (Mixer'sıza göre puan; 30 ve seçilen değerler 200
oyunla, diğerleri 100 oyunla ölçüldü):

| Aday | Türkçe 1 Mixer | Türkçe 3 Mixer | İngilizce 1 Mixer | İngilizce 3 Mixer | "İşe yaramaz" (tr / en) |
| --- | --- | --- | --- | --- | --- |
| 30 (eski) | +7,3 | +16,9 | +14,1 | +22,7 | %0,3 / %0,3 |
| 15 | +6,9 | +15,4 | +13,4 | +21,9 | %0,2 / %0,2 |
| 8 (**Türkçe**) | +5,5 | +14,1 | +12,1 | +20,5 | %0,5 / %0,2 |
| 4 | +3,5 | +12,2 | +11,3 | +18,3 | %1,3 / %0,7 |
| 2 (**İngilizce**) | +2,6 | +11,0 | +10,2 | +17,6 | %5,9 / %3,4 |
| 1 | +3,0 | +10,9 | +8,4 | +16,3 | %17,8 / %13,1 |

- Türkçe'de tek bir değer iki hedefi birden tutmuyor: 8 adayda üç Mixer
  hedefin üst kenarında (+14,1), tek Mixer hedefin yarım puan altında (+5,5).
  15 adayda tek Mixer hedefte, üç Mixer hedefin üstünde kalıyor.
- İngilizce'de aday sayısı tek başına hedefe indirmiyor. Tek adayda bile
  (ilk kabul edilen düzen) kazanç +8,4 / +16,3: karışım en az bir hamle
  bırakmayı garanti ettiği için bunun altına inilemiyor, üstelik her sekiz
  karışımdan biri "işe yaramaz" çıkıyor. 2 aday bu yüzden seçildi: reddedilen
  karışım %3'te kalıyor. İngilizce'yi hedefe indirmek için kalan ayarlar
  reklamlı hak sayısı (`adMixes`) ya da İngilizce bölümlerin kendisidir.

**İngilizce'de reklamlı hak 1'e indi (9 Aralık 2026).** Aday sayısı İngilizce'yi
hedefe indirmediği için reklamlı karışım hakkı İngilizce'de 2'den 1'e düşürüldü
(`GameConfig.adMixes`; Türkçe'de 2 kaldı). 200 oyunla: en çok 2 Mixer (ücretsiz +
1 reklamlı) %77,2, yani **+14,3 puan** (önce 3 Mixer ile +17,6). Tek Mixer +10,2
olarak kaldı; o hedefin hâlâ üstünde.
- Aday sayısı düştükçe karışımdan sonra hamle çıkmayıp tepsi harfinin
  değiştiği durum artar (Türkçe %1 → %7, İngilizce %0,5 → %23): oyuncu yine
  bir hamleyle kalır, ama tepsiden bir harf değişmiş olur.

## Jokerlerin etkisi (9 Aralık 2026)

Aynı 59 zor ve boss bölüm, her dilde 100 oyun, gündelik bot
(`tool/sim/mixer_stats.dart --jokers`). Bot yardımı yalnızca puan getiren bir
hamle görmediğinde ve tahtada iki satır ya da daha az yer kaldığında
kullanır: önce ücretsiz karışım, sonra ipucu, joker harf, silgi, en son
reklamlı karışım. Joker harfi ve silgiyi en iyi yere koyduğu için sayılar üst
sınıra yakındır. Kazanç yardımsız geçme oranına göre puandır.

| Yardım | Türkçe | İngilizce | Tasarımın hedefi |
| --- | --- | --- | --- |
| Yardımsız | %59,6 | %62,8 | %63 |
| 2 ipucu | +6,4 | +7,9 | — |
| 2 silgi | +25,1 | +27,0 | +2 |
| 2 joker harf | +12,4 | +14,7 | +4 |
| Ücretsiz Mixer + 2 ipucu | +10,6 | +14,9 | +9 |
| Ücretsiz Mixer + 2 silgi | +23,9 | +26,9 | +9 |
| Ücretsiz Mixer + 2 joker harf | +13,6 | +17,6 | +9 |
| 3 Mixer + 2 silgi | +26,9 | +28,9 | +15 |
| 3 Mixer + 2 joker harf | +21,4 | +23,7 | +15 |

Silgi ve joker harf hedefin çok üstündeydi. Silgi en güçlüsüydü: harf
silinince üstündekiler düşüyor ve yeni kelimeler zincirlenebiliyordu.

**Ayar (9 Aralık 2026).** Silgi artık yalnızca bir sütunun en üstteki harfini
siler (hiçbir harf düşmez, kelime patlamaz, yalnızca yer açılır) ve bir oyunda
en çok 1 joker harf kullanılır (`GameConfig.wildsPerGame`). İngilizce'de
reklamlı Mixer hakkı 1'e indi. Aynı ölçüm, yeniden (önceki sayı → yeni sayı):

| Yardım | Türkçe | İngilizce | Tasarımın hedefi |
| --- | --- | --- | --- |
| 2 ipucu | +6,4 → +6,4 | +7,9 → +7,9 | — |
| 2 silgi | +25,1 → +12,2 | +27,0 → +14,9 | +2 |
| Joker harf (artık en çok 1) | +12,4 → +9,1 | +14,7 → +10,0 | +4 (2 joker harf) |
| Ücretsiz Mixer + 2 ipucu | +10,6 → +10,6 | +14,9 → +14,9 | +9 |
| Ücretsiz Mixer + 2 silgi | +23,9 → +14,0 | +26,9 → +18,1 | +9 |
| Ücretsiz Mixer + joker harf | +13,6 → +10,2 | +17,6 → +14,6 | +9 |
| Bütün Mixer hakları + 2 silgi | +26,9 → +20,1 | +28,9 → +21,7 | +15 |
| Bütün Mixer hakları + joker harf | +21,4 → +18,5 | +23,7 → +18,9 | +15 |

Etki yarı yarıya düştü ama hâlâ hedefin üstünde, en çok silgide. Bot silgiyi
tahta neredeyse dolduğunda yer açmak için kullanıyor; hedefe inmek için kalan
ayarlar: silginin yalnızca bir kez kullanılabilmesi ya da oyun başına toplam
joker sınırının 2'den 1'e inmesi. Bot yardımı en iyi anda kullandığı için
sayılar üst sınıra yakındır; gerçek oyuncu verisiyle yeniden bakılmalı.

## Bilinen sınırlar

- Bot bir insan değil: ileriye dönük plan yapmaz, engel bölümlerinde gezinir.
  Engel bölümlerinde hamle sayısının yayılımı bu yüzden geniştir ve 2 yıldız
  eşikleri yüksektir (örnek: 24. bölüm 30 / 77). Gerçek oyuncu verisi gelince
  (Adım 5) eşikler ona göre düzeltilmeli.
- Geçme oranları ve yıldız eşikleri jokersiz ve Mixer'sız ölçülür (Mixer'in
  etkisi yukarıda ayrıca ölçüldü). Jokerler geldiğinde bölümler kolaylaşır;
  ölçüm yeniden yapılmalı.
- Bonus kademe eşikleri ücretsiz karışımla ölçüldü; reklamlı karışımlar bir
  turu daha da uzatır ve eşiklerde hesaba katılmamıştır.
- Harf yardımı ayarı 0,05'lik adımlarla yapıldı.
