# Prototip: üç mekanik

Bu prototip tek bir soruya yanıt arıyor: oyunun çekirdeği hangisi olmalı?
Üç aday aynı uygulamada, aynı koşullarda oynanabiliyor. Görsel cila, ses,
titreşim, reklam ve seviye sistemi bilerek yok.

## Ortak kurallar

- Tahta 6 sütun × 8 satır. Harfler aşağı düşer, altı boşalan harf iner.
- En az 3 harfli kelimeler geçerli.
- Puan = harf değerlerinin toplamı × uzunluk çarpanı × zincir sırası.
  Uzunluk çarpanı: 3 harf ×1, 4 harf ×1,5, 5 harf ×2, 6 harf ×3, 7 ve üstü ×5.
  Harf değeri taşın sağ alt köşesinde yazar.
- Harf dağıtımı dile göre ayarlı; art arda çok sesli ya da çok sessiz gelmez.
  A ve B'de zaman zaman tahtada bir kelimeyi tamamlayan harf gelir.

## A · Sıra Tabanlı

Altta üç harflik tepsi durur. Bir harfe dokun, sonra bir sütuna dokun; ya da
harfi sürükleyip sütuna bırak. Süre yok. Soldan sağa ya da yukarıdan aşağıya
bir kelime oluşunca kendiliğinden patlar; üstündekiler düşer ve yeni kelime
oluşursa zincir sayılır. Tahta tamamen dolunca oyun biter.

## B · Gerçek Zamanlı

Harf yukarıdan kendiliğinden düşer. Bir sütuna dokunmak harfi o sütuna
kaydırır; harfin kendi sütununa dokunmak, aşağı kaydırmak ya da ortadaki düğme
harfi hemen bırakır. Sıradaki iki harf sağ üstte görünür. Kelimeler A'daki
gibi kendiliğinden patlar. Her 3 kelimede düşüş hızlanır. Harfin çıktığı orta
sütun tepeye kadar dolunca oyun biter. Klavyede: ← → ve ↓ ya da boşluk.

## C · Dokun-Seç

Tahta yarı dolu başlar. Birbirine değen harflere (çapraz dahil) sırayla dokun
ya da parmağını üzerlerinden kaydır; kurduğun kelime altta görünür, sözlükte
varsa yeşile döner. **Gönder** kelimeyi patlatır (kaydırarak seçtiysen parmağı
kaldırmak yeter). Hiçbir şey kendiliğinden patlamaz. Her hamleden sonra,
tahtanın üstünde bekleyen 4 harf düşer. **Pas** kelime kurmadan harfleri
düşürür. Dolu bir sütuna harf düşerse oyun biter.

## Karşılaştırırken bakılacaklar

- Hangisinde "bir el daha" demek istedin?
- Kelimeyi sen mi kurdun, yoksa kendiliğinden mi oluştu? (A ve B'de
  istemeden patlayan kelime çok mu?)
- Tek elle, başparmakla rahat oynanıyor mu?
- Bir oyun ne kadar sürdü; bittiğinde haksızlık gibi mi geldi?

## Bağlantıyla doğrudan açma

Adresin sonuna parametre eklenebilir:
`?mod=sira|gercek|dokun&dil=tr|en&tohum=123`. `tohum` aynı harf sırasını
yeniden verir; oyun sonu ekranında yazan sayı budur.

## Bilinen eksikler

- Yalnızca tarayıcıda çalışır; mağaza uygulaması yok.
- Ses ve titreşim yok.
- Türkçe listede çekimli biçimler (EVLER, GELDİ) yok; ayrıntı
  [sozluk.md](sozluk.md).
- Puan ve en iyi skor saklanmaz.
