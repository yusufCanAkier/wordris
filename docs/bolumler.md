# Bölümler ve harita

Üçüncü deneme sürümü. Oyunun kendisi artık haritadaki bölümlerdir; ikinci
deneme sürümündeki hedefsiz "ana mod" ve ayrı öğretici kalktı (1. bölüm
öğreticidir). O sürümün anlatımı: [prototip.md](prototip.md). Sayıların
ölçümü: [bolum-dengesi.md](bolum-dengesi.md).

## Ana ekran

| Giriş | Ne yapar |
| --- | --- |
| **Kapışma** | Rakipli oyun; ilk ve en büyük düğme. Ayrıntı: [kapisma.md](kapisma.md). |
| **Bölümler · Bölüm N** | Sıradaki bölümü açar. |
| **Harita** | Bölümlerin ve bonusların yolu. |
| **Sonsuz mod** | Bu sürümde kapalı, ana ekranda görünmez ([Sonsuz mod](#sonsuz-mod)). Açık derlemede 10. bölüm bitince açılır; o zamana kadar kilitli görünür. |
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
| Kelime | Şu kadar kelime kur. |
| Puan | Şu kadar puan topla (ekranda kural puanının 10 katı yazar). |
| Uzun kelime | En az 4 (ya da 5) harfli şu kadar kelime kur. Kısa kelimeler de tahtadan kalkar ama hedefe sayılmaz. |
| Engel | Bütün engelleri temizle. |

**Engeller:**

| Engel | Kural |
| --- | --- |
| Taş | Kelimeye girmez. Yanında bir kelime kurulunca kırılır. |
| Buz | Harfi kelimeye sokmaz. Yanında bir kelime kurulunca buz kırılır, harf serbest kalır. |
| Çift buz | Yanında kurulan iki ayrı kelimeyle kırılır. |
| Kilit | Kilitli harf kelimeye girer; içinde olduğu kelime kurulunca kilit de gider. |

**"En az 4 harf" kuralı:** bazı bölümlerde (ilki 38.) 3 harfli kelimeler hiç
sayılmaz. Yıldız şeridinin sonundaki "en az 4 harf" yazısı sarıya döner ve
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

## Karıştır (Mixer)

Tepsinin sağındaki **Karıştır** düğmesi tahtadaki serbest harfleri kendi
aralarında yeniden dağıtır. Yığının şekli aynı kalır; taş, buzlu ve kilitli
kareler yerinden oynamaz; tepsi ve düşmekte olan harf karışmaz.

- **Hamle sayılmaz**, hedefi ilerletmez, yıldızı etkilemez. Karışım kendiliğinden
  kelime patlatmaz: içinde hazır kelime olan düzen seçilmez.
- Aday düzenlerden, eldeki harflerle en çok kelime tamamlanabilen seçilir.
  Hiçbirinde hamle çıkmıyorsa tepsideki en yüksek puanlı harf (sonsuz modda
  sıradaki harf) kelime tamamlayan bir harfle değiştirilir.
- Karıştırmak işe yaramayacaksa hak harcanmaz, reklam da gösterilmez; "Bu
  tahtada karıştırmak işe yaramıyor." bildirimi çıkar.
- **Hak:** deneme başına 1 ücretsiz, sonra ödüllü reklamla Türkçe'de 2,
  İngilizce'de 1 tane daha (İngilizce'de karışım daha çok işe yaradığı için).
  "Baştan başla" hakları yeniler, "Devam et" yenilemez. Sonsuz modda ve bonus
  bölümde sayılar oyun başına aynıdır.

Düğmenin üstünde durumu yazar:

| Görünüm | Anlamı |
| --- | --- |
| Köşede **1** | Ücretsiz hak duruyor. |
| Köşede reklam simgesi | Sıradaki karışım reklam ister ve reklam hazır. |
| **reklam yok** | Reklam hazır değil; dokununca yüklemeyi dener, olmazsa "Reklam yüklenemedi" der. |
| **bugünlük bitti** | Günlük 10 ödüllü reklam sınırı doldu. |
| **hak bitti** | Bu denemedeki bütün haklar kullanıldı, ya da sıradaki reklam ister ve reklamlar henüz açılmadı (5. bölüm bitmeden reklam önerilmez). |
| Soluk | Karıştırılacak bir şey yok (4'ten az serbest harf ya da hepsi aynı harf) ya da bir animasyon sürüyor. |

Reklam yarıda kapatılırsa tahta değişmez ve hak düşmez. Karışımın sonucu
reklamdan önce hesaplanır; reklam bitince aynı sonuç uygulanır. **Reklam henüz
gerçek değil:** "Devam et"teki deneme kartının aynısı çıkar.

**4. bölüm Mixer'i öğretir.** Tepsideki hiçbir harfin kelime tamamlamadığı,
elle çizilmiş bir tahtayla açılır; düğme parlar ve tahta ilk karışıma kadar
harf kabul etmez. Bu ilk karışımın sonucu önceden bellidir ve tepsideki iki
harfe birer kelime bırakır.

## Jokerler

Üç joker var; tepsinin solundaki **Joker** düğmesi üçünü birden açar. Düğmenin
köşesindeki sayı bu oyunda kalan kullanım hakkıdır.

| Joker | Ne yapar | Hamle sayılır mı |
| --- | --- | --- |
| **İpucu** | Kelime kuran bir hamleyi gösterir: tepsideki harf seçilir, sütun ve kurulacak kelime parlar. Önce hedefi ilerleten, sonra en uzun, sonra en çok puan getiren hamle. Bir sonraki hamleye ya da 6 saniyeye kadar durur. | Hayır |
| **Silgi** | Bir sütunun en üstündeki serbest harfi (ya da bekleyen joker harfi) siler; hiçbir harf düşmez, kelime patlamaz, yalnızca yer açılır. Altında harf olan bir harfe, taşa, buzlu ya da kilitli harfe dokunursan silgi harcanmaz. "Vazgeç" ile bırakılır. | Hayır |
| **Joker harf** | Tepsiye dördüncü bir harf olarak gelir (pembe, yıldızlı) ve bıraktığın yerde her harfin yerine geçer. Kendi puanı 0'dır; bir kelimede en çok 2 joker harf olur. Kelime çıkmazsa tahtada bekler. Bırakmadan önce düğmesinden "Geri al" ile geri alınır. | Evet |

Kurallar:

- Bir denemede (ve bir sonsuz oyunda) en çok **2 joker** kullanılır, bunların
  en çok **1**'i joker harf olabilir; "Devam et" bu sayıları sıfırlamaz. Bonus
  turunda joker yoktur.
- Her jokerden en çok **3** tane birikir. Stoğu dolu bir joker kazanılırsa
  yeri olan başka bir jokere çevrilir (önce ipucu, sonra silgi, sonra joker
  harf); hiçbirinde yer yoksa kaybolur ve "stok dolu" bildirimi çıkar.
- İpucu kurulabilecek kelime bulamazsa harcanmaz: "Şu an kurulabilecek kelime
  yok" yazar ve Karıştır düğmesi parlar.
- Joker kullanılan denemede 3 yıldız, seri ve uzun kelime sayaçları
  ilerlemez.

**Kazanma:**

| Kaynak | Ödül |
| --- | --- |
| 8., 14. ve 17. bölümler | Dersin jokerinden 1 tane (bir kez) |
| Bonus kademesi | Bronz: ipucu, gümüş: silgi, altın: joker harf (her bonus bir kez) |
| Jokersiz, ilk kez 3 yıldızla bitirilen her 5. bölüm | İpucu |
| İlk denemede, jokersiz ve "Devam et"siz üst üste bitirilen her 5. bölüm | Silgi |
| En az 5 harfli (joker harfsiz) kelime kurulan her 3. deneme ya da sonsuz oyun | Joker harf |
| Günlük hediye (oyun açılınca) | 1., 3., 5. gün ipucu; 2., 4., 6. gün silgi; 7. gün joker harf ve ipucu. Bir gün atlanırsa baştan başlar. |
| Ödüllü reklam | Stoğu biten jokerden 1 tane. Günde en çok 3 joker, joker harf günde 1. 5. bölüm bitmeden önerilmez. |

Reklamlı joker, stoğu biten jokerin kendi düğmesinde ("reklamla") ve haritada
bölüm kartındaki joker rafında önerilir. **Reklam henüz gerçek değil:** aynı
deneme kartı çıkar; yarıda kapatılırsa joker verilmez.

**Dersler.** 8. bölüm üçüncü hamlede ipucunu, 14. bölüm ilk hamlede silgiyi,
17. bölüm ilk hamlede joker harfi öğretir. Bölüm jokeri hediye eder, Joker
düğmesi ve ilgili joker parlar; joker kullanılana kadar tahta harf kabul
etmez. 17. bölümde yan yana duran iki harfin yanına joker harfi bırakmak adım
adım gösterilir. Her ders bir kez oynanır.

## Harita

Aşağıdan yukarı kıvrılan bir yol. Bitmiş bölümlerin altında yıldızları,
sıradaki bölümde "Oyna", kilitli bölümlerde kilit görünür; zor ve boss
bölümleri renkle ve adla ayrılır. Sağ üstte toplam yıldız yazar; başlığın
altında joker stoğu ve üç sayaç durur ("3 yıldız 3/5 · Seri 2/5 · Uzun kelime
1/3"). Bir bölüme dokununca hedefi, engelleri, yıldız eşikleri ve joker rafı
bir kartta çıkar; bitmiş bölüm yeniden oynanabilir. Bir bölüm, önceki bitince açılır; yıldız sayısı kilit
açmaz.

İlk 60 bölüm elle ayarlandı; 61–300 şablonlardan üretilip botla doğrulandı.
300'den sonra 201–300 arası yeni harflerle yinelenir, yani harita bitmez.

## Bonus bölümler

Her 5 bölümde bir (5., 10., 15. …) haritada bir hediye durağı açılır.
İsteğe bağlıdır ve bir kez oynanır. Tahta tamamen doludur; birbirine değen
harfleri (çapraz dahil) seçip **Gönder** ile patlatırsın. Yeni harf gelmez,
süre yok. Kurulacak kelime kalmayınca ya da **Bitir** deyince biter. Kelime
kalmadığında, Karıştır hakkı duruyorsa bölüm bitmeden önce **Karıştır ve
sürdür** önerilir (ücretsiz hak varsa ücretsiz, yoksa reklamla); istemezsen
"Bonusu bitir" dersin. Bonusta karışım, kurulabilecek kelimesi en çok olan
düzeni seçer. Toplanan
puana göre bronz, gümüş ya da altın kademe kazanılır; kademe bir joker
kazandırır (bronz: ipucu, gümüş: silgi, altın: joker harf). Kademe eşikleri
Türkçe'de 650 / 1150 / 1900, İngilizce'de 600 / 1100 / 1800 puandır (ekranda
görünen puan). Bonus tahtasında kaybetmek olmadığı için kırmızı "tehlike"
çerçevesi çıkmaz.

## Sonsuz mod

**Bu sürümde kapalıdır.** Mağazaya giden derlemede ve web adresinde sonsuz
mod yoktur: ana ekranda girişi, 10. bölümün kartında "Sonsuz mod açıldı"
satırı, istatistik ekranında sonsuz mod kayıtları görünmez; `mod=sonsuz`
bağlantısı ana ekranda kalır. Kod, testleri ve oyuncunun kaydı durur (10.
bölümü bitiren oyuncu için mod yine açılmış sayılır), yani sonraki bir
güncellemede geri gelebilir. Anahtar `lib/app/features.dart` içindeki
`Features.endless`'tir; `--dart-define=WORDRIS_ENDLESS=true` ile yapılan
derlemede mod aşağıda anlatıldığı gibi çalışır:

```sh
flutter run -d chrome --dart-define=WORDRIS_ENDLESS=true
```

10. bölüm bitince açılır; ilk girişte üç adımlı kısa bir gösterim oynar. Harf
kendiliğinden düşer, sütununu sen seçersin. Her 5 kelimede kademe artar:
düşüş 650 ms'den 25'er ms hızlanır (alt sınır 350 ms), kelime puanı kademe
başına %10 artar (en çok 2 kat), harf yardımı azalır. **Yığın tepeye iki
satır kala düşüş %25 yavaşlar.** Harfin çıktığı sütun tepeye kadar dolunca
oyun biter; oyun başına bir kez "Devam et" önerilir. Karıştır düğmesi alttaki
düğmelerin sağındadır: basınca düşen harf yerinde bekler (reklam sürerken de),
karışımdan 1 saniye sonra oyun sürer. Yanındaki **Joker** düğmesi alttaki
düğmelerin yerine üç jokeri getirir; açıkken düşen harf bekler. Burada ipucu
düşen harfin kelime kurduğu sütunu parlatır ve düşüşü 2 saniye durdurur;
joker harf düşen harfi joker harfe çevirir; silgi seçilecek harfe dokunulana
kadar düşüşü bekletir.

## Bağlantıyla doğrudan açma

Kayıt henüz olmadığı için ileri bir bölümü denemenin yolu da budur. Adresin
sonuna eklenir:

| Parametre | Anlamı |
| --- | --- |
| `dil=tr` / `dil=en` | Kelime dili. |
| `arayuz=en` / `arayuz=tr` | Arayüz dili: ekranlardaki yazılar. Verilmezse telefonun ya da tarayıcının dili belirler (Türkçe ise Türkçe, başka her dilde İngilizce). Kelime dilinden ayrıdır; oyuncu kelime dilini hiç seçmediyse kelimeler de arayüz diliyle başlar. Kayda geçmez; bağlantıda durdukça geçerlidir. |
| `bolum=38` | O bölümü açar (öncekiler açılmış sayılır). |
| `mod=harita` | Haritayı açar. |
| `ilerleme=23` | İlk 23 bölümü örnek yıldızlarla bitmiş sayar. |
| `mod=bonus&bonus=2` | 2. bonus bölümü açar. |
| `mod=sonsuz` | Yalnızca sonsuz modun açık olduğu derlemede: sonsuz modu açar (kilitliyken de); `tohum=123` aynı harf sırasını verir. Bu sürümde ana ekranda kalır. |
| `mod=ana` | Sıradaki bölümü açar. |
| `mod=kapisma` | Kapışma'nın rakipler ekranını açar; `rakip=3` o rakiple, `rakip=iki` iki kişilik oyunu hemen başlatır ([kapisma.md](kapisma.md)). |
| `reklam=yok` | Deneme reklamı "yüklenemedi" durumuna düşer; Karıştır düğmesi "reklam yok" görünür. |
| `gecis=dene` | İki oyun arasına giren reklamın yerine deneme kartı gösterir; kural uygulamadakiyle aynıdır (5. bölümden ve açılıştan 4 dakika sonra, en az 90 saniye arayla). `gecis=hemen` beklemeleri kaldırır; `ilerleme=12` ile birlikte kullanılır. |
| `joker=2` | Her jokerden o kadar (0–3) ile başlar. |

Bağlantının açtığı ya da doldurduğu şey de kayda geçer: `ilerleme=23` ile
açılan bölümler sonraki ziyarette de açık kalır. Baştan başlamak için ana
ekrandaki **İlerlemeyi sıfırla**.

Örnek: `https://lettiko.diagrun.com/?mod=harita&ilerleme=23`,
`https://lettiko.diagrun.com/?bolum=60&dil=en`,
`https://lettiko.diagrun.com/?arayuz=en` (İngilizce arayüz).

Bir telefonda ana ekrana eklenmiş (kısayol) oyunda adres çubuğu yoktur;
İngilizce arayüzü orada denemek için telefonun dilini değiştirmek gerekir.

## Bu sürümde olmayanlar

- **Süren deneme kaydedilmez.** İlerleme, yıldızlar, rekorlar ve jokerler
  cihazda saklanır ([kayit-ve-olcum.md](kayit-ve-olcum.md)); ama sayfa bir
  bölümün ortasında yenilenirse o deneme biter.
- **Gerçek reklam yok.** "Devam et", reklamlı Karıştır ve reklamlı joker bir
  deneme kartı gösterir.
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
