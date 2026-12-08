# Bölümler ve harita

Üçüncü deneme sürümü. Oyunun kendisi artık haritadaki bölümlerdir; ikinci
deneme sürümündeki hedefsiz "ana mod" ve ayrı öğretici kalktı (1. bölüm
öğreticidir). O sürümün anlatımı: [prototip.md](prototip.md). Sayıların
ölçümü: [bolum-dengesi.md](bolum-dengesi.md).

## Ana ekran

| Giriş | Ne yapar |
| --- | --- |
| **Oyna · Bölüm N** | Sıradaki bölümü açar. |
| **Harita** | Bölümlerin ve bonusların yolu. |
| **Sonsuz mod** | 10. bölüm bitince açılır; o zamana kadar kilitli görünür. |
| **Nasıl oynanır?** | 1. bölümü yeniden açar. |

Kelime dili, ses ve titreşim de buradan seçilir. İlerleme iki dilde ortaktır;
yıldız eşikleri oynanan dile göredir.

## Bir bölüm

Sıra tabanlı oynanır: alttaki üç harften birini seç, bir sütuna bırak. Süre
yok. Ekranın üstünde bölüm numarası, hamle sayısı ve puan; altında hedef
şeridi ve yıldız şeridi durur ("3 yıldız için 5 hamle kaldı").

**Hedefler** (boss bölümlerinde ikisi birlikte):

| Hedef | Anlamı |
| --- | --- |
| Kelime | Şu kadar kelime patlat. |
| Puan | Şu kadar puan topla (ekranda kural puanının 10 katı yazar). |
| Uzun kelime | En az 4 (ya da 5) harfli şu kadar kelime patlat. Kısa kelimeler de patlar ama sayılmaz. |
| Engel | Bütün engelleri temizle. |

**Engeller:**

| Engel | Kural |
| --- | --- |
| Taş | Kelimeye girmez. Yanındaki bir harf patlayınca kırılır. |
| Buz | Harfi kelimeye sokmaz. Yanında bir kelime patlayınca buz kırılır, harf serbest kalır. |
| Çift buz | İki ayrı patlamada kırılır. |
| Kilit | Kilitli harf kelimeye girer; içinde olduğu kelime patlayınca kilit de gider. |

**"En az 4 harf" kuralı:** bazı bölümlerde (ilki 38.) 3 harfli kelimeler hiç
patlamaz. Yıldız şeridinin sonundaki "en az 4 harf" yazısı sarıya döner ve
bölüm başında bir kart bunu söyler.

**Yıldızlar:** hamle sayısına göre 1–3 yıldız. Eşikler her bölüm ve dil için
bot ölçümünden gelir (kazanılan oyunların hamle sayısında %35 ve %75'lik
dilimler).

**Bölüm türleri:** öğretici (yeni bir şeyi ilk kez gösterir), normal, zor
(10. ve 15. bölüm, sonra 25, 35, 45 …) ve boss (20, 30, 40 …; iki hedefli).
Zor ve boss bölümlerinden sonra çoğunlukla kolay bir "nefes" bölümü gelir.

**Yol gösterme:** 1. ve 2. bölümde ve 6. bölümün ilk kelimesinde hamle adım
adım gösterilir; yalnızca gösterilen harf ve sütun tepki verir. Erken
bölümlerde oyuncu bir süre hamle yapmazsa kelime kuran bir hamle işaretlenir.
Yeni bir engel ya da kural gelen bölüm bir kartla başlar.

**Kaybetme:** hedef tamamlanmadan tahta dolunca. İlk 3 bölüm kaybedilmez (dolan
tahtanın üst satırı silinir). Kayıp kartında iki seçenek var:

- **Devam et:** her sütunun tepesinden 2 harf silinir, tepsi kelime kuran
  harflerle yeniden dağıtılır. Deneme başına bir kez; devam edilen bölümden en
  çok 2 yıldız alınır. İlk devam ücretsizdir; sonrakiler ödüllü reklam ister
  ve 5. bölüm bitmeden önerilmez. **Reklam henüz gerçek değil:** yerinde
  "Reklam (deneme)" yazan bir kart durur.
- **Baştan başla:** aynı tahta, yeni bir harf sırasıyla. Aynı bölümde art arda
  kaybedildikçe harf yardımı biraz artar.

## Harita

Aşağıdan yukarı kıvrılan bir yol. Bitmiş bölümlerin altında yıldızları,
sıradaki bölümde "Oyna", kilitli bölümlerde kilit görünür; zor ve boss
bölümleri renkle ve adla ayrılır. Sağ üstte toplam yıldız yazar. Bir bölüme
dokununca hedefi, engelleri ve yıldız eşikleri bir kartta çıkar; bitmiş bölüm
yeniden oynanabilir. Bir bölüm, önceki bitince açılır; yıldız sayısı kilit
açmaz.

İlk 60 bölüm elle ayarlandı; 61–300 şablonlardan üretilip botla doğrulandı.
300'den sonra 201–300 arası yeni harflerle yinelenir, yani harita bitmez.

## Bonus bölümler

Her 5 bölümde bir (5., 10., 15. …) haritada bir hediye durağı açılır.
İsteğe bağlıdır ve bir kez oynanır. Tahta tamamen doludur; birbirine değen
harfleri (çapraz dahil) seçip **Gönder** ile patlatırsın. Yeni harf gelmez,
süre yok. Kurulacak kelime kalmayınca ya da **Bitir** deyince biter. Toplanan
puana göre bronz, gümüş ya da altın kademe kazanılır; bu sürüm yalnızca
kademeyi kaydeder (ödül olan jokerler sonraki adımda).

## Sonsuz mod

10. bölüm bitince açılır; ilk girişte üç adımlı kısa bir gösterim oynar. Harf
kendiliğinden düşer, sütununu sen seçersin. Her 5 kelimede kademe artar:
düşüş 650 ms'den 25'er ms hızlanır (alt sınır 350 ms), kelime puanı kademe
başına %10 artar (en çok 2 kat), harf yardımı azalır. **Yığın tepeye iki
satır kala düşüş %25 yavaşlar.** Harfin çıktığı sütun tepeye kadar dolunca
oyun biter; oyun başına bir kez "Devam et" önerilir.

## Bağlantıyla doğrudan açma

Kayıt henüz olmadığı için ileri bir bölümü denemenin yolu da budur. Adresin
sonuna eklenir:

| Parametre | Anlamı |
| --- | --- |
| `dil=tr` / `dil=en` | Kelime dili. |
| `bolum=38` | O bölümü açar (öncekiler açılmış sayılır). |
| `mod=harita` | Haritayı açar. |
| `ilerleme=23` | İlk 23 bölümü örnek yıldızlarla bitmiş sayar. |
| `mod=bonus&bonus=2` | 2. bonus bölümü açar. |
| `mod=sonsuz` | Sonsuz modu açar (kilitliyken de); `tohum=123` aynı harf sırasını verir. |
| `mod=ana` | Sıradaki bölümü açar. |
| `reklam=yok` | Deneme reklamı "yüklenemedi" durumuna düşer. |

Örnek: `…/wordris/?mod=harita&ilerleme=23`, `…/wordris/?bolum=60&dil=en`.

## Bu sürümde olmayanlar

- **Kayıt yok.** İlerleme, yıldızlar ve rekor sayfa yenilenince sıfırlanır
  (Adım 5).
- **Mixer ve jokerler yok** (Adım 3 ve 4). 4., 8., 14. ve 17. bölümlerin
  öğreteceği Mixer, ipucu, silgi ve joker harf dersleri bu yüzden gösterilmez;
  o bölümler sıradan bölüm olarak oynanır. Bonus kademesinin ödülü verilmez.
- **Gerçek reklam yok.** "Devam et" bir deneme kartı gösterir.
- Yalnızca tarayıcıda çalışır; mağaza uygulaması yok.

## Açık konular

- **Sonsuz modun kontrolü.** Tasarımın sonsuz mod ayarlarından üçü bilerek
  eklenmedi: yeni harf düşmeye başlamadan önceki çıkış beklemesi (250 ms),
  basılı tutarak hızlı indirme (düşüş süresi ÷ 6) ve yerleşme payı (harf yere
  değdikten sonra 200 ms içinde sütun değiştirebilme). Basılı tutma şu an
  "parmağı kaydırarak sütun seç" hareketidir ve hızlı indirmeyle çakışır.
  Kullanıcıya tek dokunuşla düşmenin ani olup olmadığı soruldu; yanıt gelince
  bu üç ayar hareket çakışmasıyla birlikte ayrı küçük bir değişiklik olarak
  ele alınacak.
