# Kelime listeleri: katmanlar, kurallar, kaynak ve lisans

Türkçe ve İngilizce için ikişer kelime listesi vardır. Dördü de
`dart run tool/dict/build_dict.dart` ile üretilir; kaynak dosyalar
`tool/dict/sources.lock.json` içinde sürüm ve sha256 özetiyle sabitlenmiştir,
yani aynı betik her zaman aynı listeleri verir.

| Liste | Kelime | Gizli | Kaynak | Lisans |
| --- | --- | --- | --- | --- |
| `assets/dict/tr.txt` (oyun) | 31.746 | 73 | Zemberek-NLP sözlüğü ve sıklık listesi | Apache 2.0 |
| `assets/dict/tr.wide.txt` (geniş) | 14.321 | 27 | Zemberek-NLP sözlüğü | Apache 2.0 |
| `assets/dict/en.txt` (oyun) | 24.593 | 86 | ENABLE ∩ SCOWL 2020.12.07 (10, 20, 35) | Kamu malı; SCOWL: izin veren, atıf metni korunur |
| `assets/dict/en.wide.txt` (geniş) | 55.679 | 236 | ENABLE | Kamu malı |

Bir kelime yalnızca bir listede durur: geniş liste, oyun listesinde olmayan
kelimeleri tutar. Oyuncunun kurabildiği kelime sayısı Türkçe'de 46.067,
İngilizce'de 80.272'dir. Önceki sürümde tek liste vardı: Türkçe 7.803,
İngilizce 24.593 kelime.

Kaynakların hiçbiri "aynı lisansla paylaş" şartı taşımaz; hiçbiri ücretli ya
da hesap gerektiren bir servis değildir. Bu sürümde yeni kaynak eklenmedi.
Lisans metinleri `third_party/dict/` altındadır ve uygulamada ana ekrandaki
**Sözlük ve lisanslar** düğmesiyle görünür.

## İki katman

| | Oyun katmanı | Geniş katman |
| --- | --- | --- |
| İçerik | Sık kullanılan, tanıdık kelimeler | Oyun katmanı + sözlükte olup az kullanılanlar |
| Tahtada kendiliğinden patlar (bölümler, sonsuz mod) | Evet | Hayır |
| Harf dağıtımı, ipucu, bölüm kurucu, Mixer, botlar | Bunu kullanır | Kullanmaz |
| Oyuncu kelimeyi kendi seçip gönderir (bonus turu) | Sayılır | Sayılır |

Gerekçe: oyunun kendiliğinden patlattığı ya da önerdiği kelime oyuncunun
tanıdığı bir kelime olmalı; oyuncunun bilerek kurduğu kelime ise sözlükte
varsa reddedilmemeli. Az bilinen bir kelimenin tahtada kendiliğinden patlaması
oyuncuya hata gibi görünür; bu yüzden geniş katman yalnızca oyuncu kelimeyi
kendi seçtiğinde devreye girer.

Kodda: `Dictionary.contains` oyun katmanını, `Dictionary.accepts` iki katmanı
birden sorar. Bölümler ve sonsuz mod yalnızca oyun listesini yükler
(`DictionaryRepository.load`); geniş liste bonus turu açılırken yüklenir
(`loadWide`).

Bonus turunda "tahtada kelime kalmadı" denetimi iki katmana birden bakar
(gizli kelimeler dahil): oyuncunun kurabileceği bir kelime varken tur bitmez
ve karıştırma önerilmez. Oyun bu kelimenin ne olduğunu göstermez. Karışımın
seçtiği düzen ve bonus tahtasının "yeterince kelime var mı" denetimi ise oyun
katmanına göredir.

## Kaba ve sakıncalı kelimeler

Küfür, cinsel içerikli ya da aşağılayıcı kelimeler ile şiddet ve ölümle ilgili
birkaç ağır kelime (ör. tecavüz, intihar) listelerde `!` işaretiyle durur.
Bunlar **gizli** kelimelerdir:

- Oyuncu kurarsa sayılır, patlar ve puan verir (kelime oyunlarındaki olağan
  uygulama; oyuncuya "bu kelime yok" denmez).
- Oyun onları hiçbir yerde göstermez ve önermez: ipucu ve yönlendirme bu
  kelimeleri seçmez, harf dağıtımı oyuncuyu onlara doğru götürmez, patlayınca
  kelime şeridinde yalnızca puan görünür, "en uzun kelime" ve istatistiklerde
  yazılmaz (sayıya eklenir).

Gizli kelimelerin kaynağı:

- `tool/dict/blocklist.tr.txt` ve `blocklist.en.txt`: bu proje için elle
  yazıldı, başka bir listeden kopyalanmadı. Bir satır bir sözlük maddesidir;
  sonu `*` ile biten satır o harflerle başlayan her kelimeyi kapsar.
- Türkçe: Zemberek'in "kaba" diye işaretlediği maddeler (`A:Vulgar`). Gizli
  bir maddenin çekimli biçimleri de gizlidir (ör. o maddenin -U, -A, -LAR
  ekli biçimleri). Bir biçim hem gizli hem temiz bir maddeden geliyorsa gizli
  sayılmaz.
- İngilizce: SCOWL paketindeki `profane.1`, `profane.3`, `offensive.1` ve
  `offensive.2` listeleri (aynı paket, aynı lisans).

Listeye kelime eklemek için ilgili `blocklist` dosyasına satır eklenir ve
listeler yeniden üretilir. Süzgeç bir sözlük listesidir, bağlamı anlamaz:
iki anlamlı kelimelerde (ör. İngilizce'de hem hayvan hem küfür olanlar) kaba
anlam ağır basıyorsa kelime gizlenir.

## Türkçe

- Kaynak: [ahmetaa/zemberek-nlp](https://github.com/ahmetaa/zemberek-nlp),
  `677a06a` sürümü. Telif: 2018 Ahmet A. Akın, Mehmet D. Akın. Apache 2.0.
- Alınanlar: sözlük maddeleri (isim, sıfat, fiil, zarf, sayı, zamir, bağlaç,
  edat, belirteç, soru). Fiiller hem mastar (GELMEK) hem yalın gövde (GEL)
  olarak alınır; yalın gövde emir kipidir ve kendi başına kelimedir.
- Alınmayanlar: özel adlar, kısaltmalar, ünlemler, ikilemeler. Zemberek'in
  TDK dışı ek sözlüğü denendi ve alınmadı (çoğu kısaltma ve yabancı sözcük).
- 3–8 harf; yalnızca oyundaki 29 harf. Şapkalı harfler düzleştirilir (Â→A):
  KÂĞIT, KAĞIT olarak yer alır. Önceki sürümde şapkalı maddeler sıklık
  listesiyle eşleşmediği için oyun listesine girmiyordu (SİLAH, KAĞIT, HİKAYE
  gibi 261 kelime); bu düzeltildi.
- Yapılan değişiklik: süzme, çekimleme, katmanlara ayırma ve büyük harfe
  çevirme.

### Çekimli biçimler: kural

Bir çekimli biçim (EVLER, GELDİ, KİTABI) şu iki koşul birlikte sağlanırsa
geçerlidir:

1. Sözlükteki bir maddeden aşağıdaki eklerle, Türkçe'nin ses kurallarına uyarak
   türetilebiliyor.
2. Zemberek'in en sık 100.000 yazılı biçimi arasında geçiyor.

İki koşul birbirini denetler: ilki sıklık listesindeki yazım hatalarını ve
özel adları eler, ikincisi kurala uyan ama kimsenin kullanmadığı biçimleri
(ör. her ismin her iyelik ve hâl birleşimi) dışarıda bırakır. Kural bir
biçimi yanlış türetirse o biçim eksik kalır; olmayan bir kelime listeye
giremez.

Geçerli sayılan çekimli biçimler (23.682 kelime) oyun katmanındadır: sıklık
listesinde geçen bir biçim tanıdık bir kelimedir ve tahtada oluştuğunda
patlamalıdır. Sıklık listesinde geçmeyen biçimler (ör. KEDİMİZ) hiçbir
katmanda yoktur. `build_dict.dart` içindeki `turkishPlayFormRank` sayısı
düşürülürse yalnızca en sık biçimler oyun katmanında kalır, gerisi geniş
katmana geçer; bunun bölüm zorluğuna etkisi
[bolum-dengesi.md](bolum-dengesi.md) içinde ölçüldü.

Ekler (`tool/dict/turkish_forms.dart`; A = a/e, I = ı/i/u/ü, D = d/t,
C = c/ç, parantez içindeki harf gerektiğinde araya girer):

| Tür | Ekler | Örnek |
| --- | --- | --- |
| İsim, sıfat, sayı, zamir: çoğul | -lAr | EVLER |
| İyelik (tekil ve çoğuldan sonra) | -(I)m, -(I)n, -(s)I, -(I)mIz, -(I)nIz | EVİM, ARABASI |
| Hâl (yalın, çoğul ya da iyelikten sonra) | -(y)I, -(y)A, -DA, -DAn, -(n)In, -(y)lA | EVDEN, KİTABI, EVİNDE |
| Yüklem ekleri | -DIr, -(y)DI (+ kişi), -(y)sA, -(y)mIş, -(y)ken, -(y)Im, -sIn, -(y)Iz, -sInIz | VARDI, YOKSA, İYİYİM |
| -ki | -DAki, -(s)IndAki | EVDEKİ |
| Yapım ekleri (türeyen kelime de çekilir) | -lI, -sIz, -lIk, -CI, -sAl | TUZLU, İŞSİZ, GENÇLİK |
| Fiil: zaman ve kip (+ kişi ekleri) | -DI, -sA, -mIş, geniş zaman (-Ar / -Ir), -(I)yor, -(y)AcAk, -mAlI; bunların -DI, -sA, -DIr ekli biçimleri | GELDİM, GELİR, BEKLİYOR, OLACAK |
| Emir ve istek | -sIn, -sInlAr, -(y)In, -(y)InIz, -(y)A, -(y)AyIm, -(y)AlIm | GELSİN, GİDELİM |
| Olumsuz | -mA ve yukarıdaki zamanlar, -mAz, -mAm, -mAdAn | GELMEDİ, OLMAZ |
| Edilgen, ettirgen, yeterlik | -Il / -In / -n, -DIr / -t, -(y)Abil, -(y)AmA | YAPILDI, YAPTIRDI, OLABİLİR |
| Ulaç | -(y)Ip, -(y)ArAk, -(y)IncA, -ken, -mAdAn, -DIktAn | GELİP, GİDEREK |
| Fiilden isim ve sıfat (isim gibi çekilir) | -(y)An, -(y)Iş, -mA, -(y)IcI, -mAk (+ -tA, -tAn, -lA), -DIk ve -(y)AcAk (+ iyelik) | GELEN, YAZMA, GELDİĞİ |

Uygulanan ses kuralları: ünlü uyumu, ünsüz benzeşmesi (-DA → KİTAPTA),
ünsüz yumuşaması (KİTAP → KİTABI, RENK → RENGİ, GİT → GİDİYOR), ünlü düşmesi
(BURUN → BURNU), ünsüz ikizleşmesi (HAK → HAKKI), kalın ünlüden sonra ince ek
alan alıntı kelimeler (SAAT → SAATLER), -yor önünde daralma (BEKLE →
BEKLİYOR). Hangi kelimenin hangi kurala uyduğu Zemberek sözlüğündeki
işaretlerden okunur.

Düzensizler elle yazıldı: DEMEK ve YEMEK (DEDİ, DİYOR, YİYEN), O / BU / ŞU
(ONU, BUNDA), BANA, SANA, SU ve NE'nin biçimleri (SUYU, NEYİN), soru eki
(MISIN, MİDİR), İDİ / İSE / İKEN ve -Kİ'li birkaç kelime (ÖNCEKİ, BUGÜNKÜ).

Çekimlenmeyenler: harf ve nota adları (çoğu ek ya da hece ile aynı yazılır:
DE, LA, Mİ), belirtisiz tamlamalar (ör. sonu iyelik ekiyle biten bileşik
adlar) ve yalnızca ek olarak yaşayan birkaç yazım (DEN, DAN, NİN, LAN).

Bilinen sınırlar:

- 100.000 biçimlik sıklık listesi yazılı dilden derlenmiştir; konuşma diline
  özgü biçimler (GELİYOM) ve seyrek ama doğru biçimler (KEDİCİK) yoktur.
- 8 harf sınırı uzun çekimleri dışarıda bırakır (GELİYORUM 9 harf).
- Bazı kısa biçimler iki ayrı kelimeden gelebilir ve oyuncuya beklenmedik
  görünebilir (EMRE: emir + -e; ROMA: rom + -a).
- Sıklık süzgecine rağmen az bilinen maddeler var (örnek: ABD, "kul" anlamında
  eski bir sözcük).

## İngilizce

- Kaynak 1: ENABLE (`enable1.txt`), kamu malı.
- Kaynak 2: [SCOWL](http://wordlist.aspell.net/) 2020.12.07, telif 2000–2018
  Kevin Atkinson; kullanım, değiştirme ve dağıtım, telif metni korunarak
  serbest.
- Oyun katmanı: ENABLE içinde olup aynı zamanda SCOWL'ın en yaygın üç
  düzeyinde (10, 20, 35) geçen kelimeler; Amerikan, İngiliz ve Kanada
  yazımları birlikte (COLOR ve COLOUR). Bu liste önceki sürümle aynı
  kelimelerdir; yalnızca 86'sı gizli olarak işaretlendi.
- Geniş katman: ENABLE'ın geri kalanı (AAH, ZAX gibi turnuva kelimeleri
  dahil). İngilizce çekimli biçimler (çoğul, -ED, -ING) iki kaynakta da ayrı
  kelime olarak yer aldığı için ayrıca kural gerekmez.
- 3–8 harf.
- Yapılan değişiklik: kesişim alma, süzme, katmanlara ayırma ve büyük harfe
  çevirme.

## Boyut ve yükleme süresi (9 Aralık 2026)

Dosya boyutları (sıkıştırılmış sütun gzip -9; GitHub Pages metin dosyalarını
sıkıştırarak gönderir):

| Dosya | Önce | Sonra | Sonra, sıkıştırılmış | Ne zaman iner |
| --- | --- | --- | --- | --- |
| `tr.txt` | 58 KB | 273 KB | 81 KB (önce 23 KB) | Türkçe ilk oyunda |
| `tr.wide.txt` | — | 117 KB | 45 KB | İlk Türkçe bonus turunda |
| `en.txt` | 184 KB | 184 KB | 62 KB | İngilizce ilk oyunda |
| `en.wide.txt` | — | 440 KB | 146 KB | İlk İngilizce bonus turunda |
| Toplam | 242 KB | 1.014 KB | 335 KB (önce 85 KB) | |

Web derlemesi (`build/web`, 44,1 MB) dört dosyanın farkı kadar, yani 772 KB
(%1,8) büyür; bir oyuncu yalnızca kendi dilinin dosyalarını indirir.

Listeyi okuyup kullanıma hazırlama süresi (JavaScript'e derlenmiş çekirdek,
masaüstü işlemcide Node ile, 9 ölçümün ortancası; telefonda birkaç kat uzun
sürer, telefonda ölçülmedi):

| | Önce | Sonra |
| --- | --- | --- |
| Türkçe oyun listesini okuma | 2 ms | 12 ms |
| Türkçe, harf dağıtımının dizinleriyle birlikte | 17 ms | 66 ms |
| İngilizce oyun listesini okuma | 6 ms | 6–11 ms |
| İngilizce, dizinlerle birlikte | 40 ms | 47 ms |
| Bonus turu için iki listeyi birlikte okuma | — | Türkçe 18 ms, İngilizce 25 ms |

Dizinler bir oyun açılırken bir kez kurulur. Geniş liste dizin kurmaz, yalnızca
bir kümeye eklenir.

## Harf dağılımı ve puanları

Türkçe ve İngilizce harf sayıları ile harf puanları, o dilin Scrabble
dağılımına dayanır (`packages/wordris_core/lib/src/language.dart`). Bunlar
sayısal değerlerdir; bir kaynak dosyadan kopyalanmış içerik yoktur. Harf
torbası oyun katmanındaki (gizli olmayan) kelimelerin harf sıklığından
türetilir; Türkçe listeye çekimli biçimler girdiği için bu sıklıklar da
değişti.

## Sonraki diller

Diğer beş dil için aynı yapı kullanılır: bir oyun listesi, bir geniş liste,
elle yazılmış bir `blocklist` dosyası. Yeni bir kaynak eklenirse lisansı
burada belgelenir.
