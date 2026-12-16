# Kapışma

Lettiko'nun imza modu: iki taraf **aynı tahtada, aynı harflerle** sırayla
oynar. Bilgisayara karşı ya da iki kişi aynı telefonda oynanır. Ana ekranın
ilk ve en büyük düğmesidir. Kod adı `duel`.

## Kurallar

- Tahta (6×8) ve alttaki üç harflik tepsi iki tarafın ortağıdır. Oyun, kelime
  içermeyen bir satır harfle açılır.
- Sırası gelen tepsiden bir harf seçer ve bir sütuna bırakır. Tepsiye yeni
  harf gelir; öbür iki harf yerinde kalır, yani **bırakmadığın harfi rakibin
  alabilir**.
- Kelimeler soldan sağa ya da yukarıdan aşağıya okunur; en az 3 harfli bir
  kelime oluşunca sayılır ve tahtadan kalkar.
- **Puanı, kelimeyi tamamlayan harfi bırakan alır.** O hamlenin başlattığı
  zincirin puanı da onundur. Puanlama bölümlerdekiyle aynıdır (ekranda kural
  puanının 10 katı yazar).
- Her tarafın 14 hamlesi vardır. Hamleler bitince puanı yüksek olan kazanır;
  eşitlik beraberliktir. Tahta tamamen dolarsa oyun o anda biter ve yine puana
  bakılır.
- Joker ve Karıştır yoktur.

Oyunun düğümü: iki harfi yan yana getiren bir hamle, üçüncü harfi tepside ya
da yolda olan rakibe kelime hazırlar. İyi oyun yalnızca kelime kurmak değil,
rakibe hazır kelime bırakmamaktır.

## Ekranlar

| Ekran | Ne var |
| --- | --- |
| Ana ekran | **Kapışma** en üstte ve en büyük düğme; altında **Bölümler**. İlk galibiyetten sonra düğmede sıradaki rakibin adı yazar. |
| Rakipler | Beş rakip, açılma sırasıyla. Açık olanı yenmek sıradakini açar; yenilen rakiple yeniden oynanabilir. Altta **İki kişi, aynı telefonda**. |
| Oyun | Üstte iki tarafın puanı ve kalan hamlesi; sırası gelenin kutusu kendi rengiyle çerçevelenir. Altında tur ve sıra yazısı. İlk girişte üç adımlık tanıtım kartı. |
| Sonuç kartı | Kazanan, iki puan, kurulan kelime sayısı, en uzun kelime, en iyi zincir. Galibiyette **Sıradaki rakip**, her durumda **Rövanş** / **Tekrar oyna** ve **Rakipler**. |

Bilgisayara karşı oyuncu Mavi'dir ("Sen"), rakip Turuncu. İki kişilik oyunda
taraflar "Mavi" ve "Turuncu" diye anılır. İlk oyunu Mavi başlatır; rövanşta
başlayan taraf değişir.

Rakip hamlesini kendiliğinden yapar: kısa bir süre bekler, harfini seçer,
düşeceği yeri gösterir ve bırakır (`GameConfig.duelRivalThinkSeconds`,
`duelRivalHoldSeconds`). Rakip oynarken ve bir hamle ekranda sürerken tahta
dokunuşa yanıt vermez; böylece puanın kime gittiği karışmaz.

Kaba ya da sakıncalı (gizli) kelimeler burada da geçerlidir ve puan verir ama
sonuç kartında yazılmaz; rakip böyle bir kelimeyi bilerek kurmaz.

## Rakipler

Rakibin iki özelliği vardır (`RivalSkill`):

- **Görme** (`notice`): kelime kuran bir hamleyi fark etme olasılığı.
- **Önünü kesme** (`care`): hamlesinin rakibe ne bıraktığını hesaba katma
  olasılığı (tepside kalan harflerin ve gelebilecek harflerin kuracağı
  kelime).

Rakip her hamlede bütün harfleri bütün sütunlarda dener; fark ettiği
kelimelerden en çok puan getireni oynar. Kuracak kelimesi yoksa dikkatsizken
kelimeye doğru harf dizer, dikkatliyken harfini rakibin en az işine
yarayacağı yere koyar. Aynı tohum aynı oyunu verir.

| # | Ad | Görme | Önünü kesme |
| --- | --- | --- | --- |
| 1 | Defne | 0,30 | 0 |
| 2 | Kerem | 0,45 | 0,15 |
| 3 | Elif | 0,60 | 0,30 |
| 4 | Baran | 0,75 | 0,50 |
| 5 | Nermin Hoca | 0,90 | 0,75 |

Sayılar `GameConfig.duelRivals` içindedir; adlar ve tanıtım cümleleri
`lib/app/screens/duel_screen.dart` içindeki `duelRivals` listesinde.

## Ölçüm

Rakip merdiveni iki "oyuncu yerine geçen" botla ölçülür: **gelişigüzel**
(görme 0,5; önünü kesme 0,1) ve **dikkatli** (görme 0,8; önünü kesme 0,6).
Oyuncu ilk taraftır ve oyunu başlatır. Eşleşme başına 300 oyun; yüzdeler
oyuncunun kazanma / berabere / kaybetme payıdır.

```sh
dart run tool/sim/duel_stats.dart --games 300          # iki dil
dart run tool/sim/duel_stats.dart --lang tr --games 300
```

**Türkçe**

| Rakip | Gelişigüzel oyuncu | Dikkatli oyuncu | Oyun başına kelime |
| --- | --- | --- | --- |
| 1 Defne | %78 / %0 / %22 | %97 / %0 / %3 | 9,0 |
| 2 Kerem | %54 / %2 / %44 | %92 / %1 / %7 | 9,1 |
| 3 Elif | %30 / %2 / %68 | %84 / %2 / %15 | 9,0 |
| 4 Baran | %11 / %1 / %88 | %58 / %4 / %38 | 9,1 |
| 5 Nermin Hoca | %4 / %0 / %96 | %31 / %3 / %66 | 8,9 |

**İngilizce**

| Rakip | Gelişigüzel oyuncu | Dikkatli oyuncu | Oyun başına kelime |
| --- | --- | --- | --- |
| 1 Defne | %80 / %2 / %18 | %99 / %0 / %0 | 9,0 |
| 2 Kerem | %55 / %1 / %44 | %92 / %1 / %7 | 9,2 |
| 3 Elif | %32 / %1 / %67 | %80 / %1 / %19 | 9,1 |
| 4 Baran | %11 / %2 / %87 | %57 / %4 / %39 | 9,2 |
| 5 Nermin Hoca | %2 / %0 / %97 | %29 / %3 / %68 | 9,1 |

"Oyun başına kelime" gelişigüzel oyuncunun oyunlarındandır; dikkatli iki
taraf karşılaşınca 6–7'ye iner, çünkü iki taraf da kelime bırakmaz.

İlk hamleyi yapmanın üstünlüğü ölçülemeyecek kadar küçüktür: eşit iki
oyuncuda başlayan taraf Türkçe'de %49–53, İngilizce'de %48 kazanır. Bu
ölçümdeki oyunların hiçbirinde tahta dolmadı.

Okuma: ilk rakibi herkes yener, son rakibi dikkatli oynayan da üç oyunda bir
yener. Bunlar bot ölçümüdür; gerçek oyuncuyla denenince merdiven yeniden
ayarlanabilir. Kelime listesi, harf dağıtımı ya da bir oyun kuralı değişince
ölçüm yeniden çalıştırılır ve bu tablo güncellenir.

Ayar sayıları (`GameConfig`): `duelTurnsPerSide` 14, `duelStartRows` 1,
`duelAssist` 0,5 (tepside kelime tamamlayan harf yokken böyle bir harfin
gelme olasılığı), `duelRivals`.

## Kayıt ve ölçüm olayları

Kayıtta `progress.duel` altında durur: açık en yüksek rakip (`openRival`),
rakip başına galibiyet / yenilgi / beraberlik (`rivals`) ve iki kişilik oyun
sayısı (`shared`). Eski kayıtlarda alan yoktur; ilk rakip açık okunur.

- Bilgisayara karşı biten oyunda yalnızca oyuncunun kendi kelimeleri ve
  zinciri istatistiklere yazılır; gün "oynandı" sayılır.
- İki kişilik oyunda kelimeler kimsenin rekoruna yazılmaz; gün yine sayılır.
- Yarıda bırakılan oyun hiçbir yere yazılmaz (yalnızca `duel_quit` olayı).
- Sonuç kartından çıkan her düğme `AppServices.betweenGames` çağırır;
  bilgisayara kaybedilen oyundan sonra çağrılmaz.

Olaylar (`mode`: `duel`): `duel_start`, `duel_end`, `duel_quit`; alanları
[kayit-ve-olcum.md](kayit-ve-olcum.md) içindeki tablodadır.

## Bağlantıyla açma

| Adres | Ne açar |
| --- | --- |
| `?mod=kapisma` | Rakipler ekranı |
| `?mod=kapisma&rakip=3` | 3. rakiple oyun (önceki rakipler de açılır) |
| `?mod=kapisma&rakip=iki` | İki kişilik oyun |
| `&tohum=42` | Harf sırasını sabitler |

## Kod

| Yol | İçerik |
| --- | --- |
| `packages/wordris_core/lib/src/modes/duel_game.dart` | `DuelGame` (`TurnBasedGame` üzerine): sıra, taraf başına puan, hamle, kelime; `duelOpening` açılış satırı. |
| `packages/wordris_core/lib/src/duel_rival.dart` | `DuelRival`, `RivalSkill`: bilgisayarın hamle seçimi. |
| `packages/wordris_core/lib/src/sim/duel_sim.dart`, `tool/sim/duel_stats.dart` | Rakip merdiveninin ölçümü. |
| `packages/wordris_core/lib/src/progress.dart` | `DuelRecord`, `recordDuel`, `openRival`. |
| `lib/app/game/duel_view.dart` | `DuelView` (`TurnBasedView` üzerine): rakibin sırası, taraf başına görünen puan. |
| `lib/app/screens/duel_screen.dart` | Rakipler ekranı, oyun ekranı, sonuç kartı. |
