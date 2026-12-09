# İkinci deneme sürümü

> Bu belge ikinci deneme sürümünü anlatır. Üçüncü sürümde hedefsiz "ana mod"
> ve ayrı öğretici yerini haritadaki bölümlere bıraktı; Bonus ve Sonsuz mod
> haritaya bağlandı. Güncel durum: [bolumler.md](bolumler.md). Aşağıdaki
> ortak kurallar, oyun hissi ve harf dağıtımı bölümleri hâlâ geçerlidir.

İlk prototipte üç mekanik eşit seçenekler olarak duruyordu. Kullanıcı üçünü de
telefonda oynadı; bu sürüm o denemenin şikâyetlerine yanıt veriyor ve üç
mekaniğe ayrı roller veriyor. Karar deneme niteliğinde: bu sürüm oynanıp
kesinleştirilecek.

| Giriş | Mekanik | Rolü |
| --- | --- | --- |
| **Oyna** | Sıra tabanlı | Ana mod. İleride harita bölümleri bu mekanikle oynanacak. |
| **Sonsuz mod** | Gerçek zamanlı | Harfler kendiliğinden düşer, hız kademeli artar. |
| **Bonus** | Dokun-seç | Dolu tahtadan kelimeyi oyuncu seçer. |

Bölüm sistemi, harita, Mixer, jokerler ve kayıt bu sürümde yok; sonraki
adımlarda gelecek. Harita gelene kadar Bonus'a ana ekrandan girilir ve Sonsuz
mod baştan açıktır.

## Ortak kurallar

- Tahta 6 sütun × 8 satır. Harfler aşağı düşer, altı boşalan harf iner.
- En az 3 harfli kelimeler geçerli.
- Puan = harf değerlerinin toplamı × uzunluk çarpanı × zincir sırası.
  Uzunluk çarpanı: 3 harf ×1, 4 harf ×1,5, 5 harf ×2, 6 harf ×3, 7 ve üstü ×5.
  Harf değeri taşın sağ alt köşesinde yazar. Ekranda bu puanın 10 katı
  gösterilir.
- Art arda kelime çıkaran hamleler **seri** yapar; bir patlamadan sonra düşen
  harflerin kurduğu yeni kelime **zincir** olur.

## Oyna · ana mod (sıra tabanlı)

Altta üç harflik tepsi durur. Bir harfe dokun, sonra bir sütuna dokun; ya da
harfi sürükleyip sütuna bırak. Sürüklerken harf parmağın üstünde çizilir ve
düşeceği kare işaretlenir. Süre yok. Soldan sağa ya da yukarıdan aşağıya bir
kelime oluşunca kendiliğinden patlar. Tahta tamamen dolunca oyun biter.

İlk açılışta kısa bir öğretici oynanır: iki hamlede bir yatay, bir dikey
kelime kurdurur; yalnızca gösterilen harf ve sütun tepki verir. "Geç" ile
atlanır; ana ekrandaki **Nasıl oynanır?** ile yeniden açılır.

## Sonsuz mod (gerçek zamanlı)

Harf yukarıdan kendiliğinden düşer. Bir sütuna dokununca harf o sütuna düşer.
Parmağı tahtada tutup kaydırmak harfi gezdirir, kaldırmak bırakır; parmağı
tahtanın dışına kaydırıp kaldırmak bırakmaz. Alttaki ◀ ▼ ▶ düğmeleri ve
klavyede ← → ile ↓ ya da boşluk da çalışır. Sıradaki iki harf sağ üstte
görünür. Düşüş 650 ms ile başlar, her 5 kelimede 25 ms hızlanır, 350 ms'nin
altına inmez. Harfin çıktığı orta sütun tepeye kadar dolunca oyun biter.

## Bonus (dokun-seç)

Tahta yarı dolu başlar. Birbirine değen harflere (çapraz dahil) sırayla dokun
ya da parmağını üzerlerinden kaydır; kurduğun kelime **Gönder** düğmesinde
görünür, sözlükte varsa yeşile döner. Gönder kelimeyi patlatır (kaydırarak
seçtiysen parmağı kaldırmak yeter). Hiçbir şey kendiliğinden patlamaz. Her
hamleden sonra tahtanın üstünde bekleyen 4 harf düşer. **Pas** kelime kurmadan
harfleri düşürür. Dolu bir sütuna harf düşerse oyun biter.

## İlk denemedeki şikâyetlere karşılık

| Şikâyet | Bu sürümde |
| --- | --- |
| His eksik | Harf yerleşince, kelime patlayınca, zincirde, seride ve oyun sonunda ses, titreşim, parçacık ve animasyon. Bulunan kelime, okunduğu yön ve puanı tahtanın üstünde belirir. Ses ve titreşim ana ekrandan kapatılır. |
| Kelimenin nasıl sayıldığı belirsiz | Kelime patlamadan önce çerçevelenir, harfleri sırayla yanar. Okuma yönleri ve en kısa kelime uzunluğu oyun ekranında hep yazar; "?" kuralların tamamını açar. İlk açılışta öğretici. |
| Kelime kurmak zor | Harf dağıtımı tahtaya ve eldeki harflere bakar (aşağıda). |
| Fazla yavaş | Sıra tabanlıda bir hamlenin animasyonu yarım saniyenin altında; beklemeler kısaldı. |
| Fazla hızlı | Sonsuz mod daha yavaş hızlanır (5 kelimede bir) ve alt sınırı 350 ms. |
| Kontroller rahatsız | Sayfa kaymaz, yakınlaşmaz; çentik ve alt çubuk boş bırakılır; düğmeler en az 48 pt; sürüklenen harf parmağın altında kalmaz. Küçük iPhone'da (375×553) kareler 44 pt'nin üstünde. |
| Amaç yok | Bu sürümde yalnızca seri ve hız göstergesi var. Asıl karşılığı (bölümler, hedefler, yıldızlar, harita) sonraki adımda. |

## Harf dağıtımı

- Torba, dilin kelime listesindeki harf sıklığından türetilir (5 harfe kadar
  kelimeler). Art arda çok sesli ya da çok sessiz gelmez.
- Eldeki harflerin (tepsi ya da sıradakiler) hepsi sessizse sesli, hepsi
  sesliyse sessiz gelir; eldeki harf tekrar verilmez.
- Eldeki hiçbir harf tahtada kelime tamamlamıyorsa, tamamlayan bir harf gelme
  olasılığı artar; tahta doldukça daha da artar.
- Aksi hâlde torbadan çekilen 4 aday arasından tahtaya en iyi uyan seçilir.

Ölçüm, gerçek kelime listeleri ve otomatik oyuncularla yapılır:

```sh
cd packages/wordris_core
WORDRIS_SIM_GAMES=300 dart test test/dealing_measure_test.dart
```

Dil başına 300 oyun, ilk prototipin dağıtımı → bu sürümün dağıtımı:

| | Türkçe | İngilizce |
| --- | --- | --- |
| Ana mod, puanlı hamle sunulan turların payı | %71 → %83 | %75 → %88 |
| Ana mod, acemi oyuncu: oyun başına kelime | 64,6 → 147,7 | 89,7 → 296,3 |
| Ana mod, acemi oyuncu: tahta dolana kadar hamle | 245 → 498 | 323 → 961 |
| Ana mod, rastgele oyuncu: oyun başına kelime | 10,6 → 10,3 | 12,5 → 14,7 |
| Ana mod, rastgele oyuncu: tahta dolana kadar hamle | 80,6 → 79,6 | 87,0 → 94,3 |
| Sonsuz mod, acemi oyuncu: oyun başına kelime | 25,6 → 29,1 | 32,9 → 44,2 |
| Sonsuz mod, acemi oyuncu: oyun bitene kadar harf | 121 → 132 | 145 → 181 |
| Sonsuz mod, rastgele oyuncu: oyun başına kelime | 5,5 → 5,6 | 6,3 → 7,0 |
| Bonus, tahtada hiç kelime olmayan turlar | 4172'de 2 | 4817'de 7 |

"Acemi oyuncu" her iki turdan birinde en çok 4 harfli bir kelimeyi tamamlayan
hamleyi görür, görmediğinde harfi en alçak üç sütundan birine rastgele bırakır.
"Rastgele oyuncu" hiçbir şeye bakmaz; onun sonuçlarının neredeyse değişmemesi
beklenen bir şey: yeni dağıtım kelimeyi kendiliğinden kurmaz, kuracak hamleyi
daha sık sunar.

## Bağlantıyla doğrudan açma

Adresin sonuna parametre eklenebilir:
`?mod=ana|sonsuz|bonus&dil=tr|en&tohum=123&ogretici=0|1`. `tohum` aynı harf
sırasını yeniden verir; oyun sonu ekranında yazan sayı budur. `ogretici=1`
öğreticiyi yeniden açar, `0` atlar. İlk prototipin `sira`, `gercek`, `dokun`
adları da çalışır.

## Bilinen eksikler

- Yalnızca tarayıcıda çalışır; mağaza uygulaması yok.
- iPhone'da Safari titreşimi desteklemez; orada titreşim yoktur (ana ekranda
  yazar). Sesler dosya değil, tarayıcıda üretilen kısa tonlardır.
- Bölüm, hedef, harita, Mixer, joker ve kayıt yok; puan ve en iyi skor
  saklanmaz. Yalnızca ses, titreşim ve "öğretici görüldü" bilgisi tarayıcıda
  saklanır.
- Türkçe listede çekimli biçimler (EVLER, GELDİ) yok; ayrıntı
  [sozluk.md](sozluk.md).
