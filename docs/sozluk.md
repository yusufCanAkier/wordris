# Kelime listeleri: kaynak ve lisans

Prototip iki küçük kelime listesiyle gelir. İkisi de
`dart run tool/dict/build_dict.dart` ile üretilir; kaynak dosyalar
`tool/dict/sources.lock.json` içinde sürüm ve sha256 özetiyle sabitlenmiştir,
yani aynı betik her zaman aynı listeyi verir.

| Liste | Kelime | Kaynak | Lisans |
| --- | --- | --- | --- |
| `assets/dict/tr.txt` | 7.803 | Zemberek-NLP sözlüğü ve sıklık listesi | Apache 2.0 |
| `assets/dict/en.txt` | 24.593 | ENABLE ∩ SCOWL 2020.12.07 (10, 20, 35) | Kamu malı; SCOWL: izin veren, atıf metni korunur |

Hiçbiri "aynı lisansla paylaş" şartı taşımaz. Lisans metinleri
`third_party/dict/` altındadır ve uygulamada ana ekrandaki **Sözlük ve
lisanslar** düğmesiyle görünür.

## Türkçe

- Kaynak: [ahmetaa/zemberek-nlp](https://github.com/ahmetaa/zemberek-nlp),
  `677a06a` sürümü. Telif: 2018 Ahmet A. Akın, Mehmet D. Akın. Apache 2.0.
- Alınanlar: sözlük maddeleri (isim, sıfat, fiil, zarf, sayı, zamir, bağlaç,
  edat, belirteç, soru). Fiiller hem mastar (GELMEK) hem yalın gövde (GEL)
  olarak alınır.
- Alınmayanlar: özel adlar, kısaltmalar, ünlemler, ikilemeler.
- Süzgeç: yalnızca Zemberek'in en sık 100.000 yazılı biçimi arasında geçenler;
  3–8 harf; yalnızca oyundaki 29 harf. Şapkalı harfler düzleştirilir (Â→A).
- Yapılan değişiklik: süzme ve büyük harfe çevirme.

Bilinen sınırlar:

- Çekimli biçimler yok (EVLER, GELDİ, KİTABI). Hangilerinin sayılacağı ayrı
  bir tasarım kararı.
- Yalın fiil gövdeleri (GEL, YAZ, KOŞ) geçerli sayılıyor; bu da aynı kararın
  parçası.
- Sıklık süzgecine rağmen az bilinen maddeler var (örnek: ABD, "kul" anlamında
  eski bir sözcük).
- Kaba söz süzgeci yok.

## İngilizce

- Kaynak 1: ENABLE (`enable1.txt`), kamu malı.
- Kaynak 2: [SCOWL](http://wordlist.aspell.net/) 2020.12.07, telif 2000–2018
  Kevin Atkinson; kullanım, değiştirme ve dağıtım, telif metni korunarak
  serbest.
- Liste: ENABLE içinde olup aynı zamanda SCOWL'ın en yaygın üç düzeyinde
  (10, 20, 35) geçen kelimeler; Amerikan, İngiliz ve Kanada yazımları
  birlikte (COLOR ve COLOUR). 3–8 harf.
- Yapılan değişiklik: kesişim alma, süzme ve büyük harfe çevirme.

## Harf dağılımı ve puanları

Türkçe ve İngilizce harf sayıları ile harf puanları, o dilin Scrabble
dağılımına dayanır (`packages/wordris_core/lib/src/language.dart`). Bunlar
sayısal değerlerdir; bir kaynak dosyadan kopyalanmış içerik yoktur.

## Sürüm öncesi

Bu listeler prototip içindir. Mağaza sürümünde kelime sayısı, çekimli biçimler
ve kaba söz süzgeci yeniden ele alınmalı; yeni bir kaynak eklenirse lisansı
burada belgelenmeli.
