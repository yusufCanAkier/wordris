# wordris

"wordris" kod adlı mobil kelime oyununun deposu: yukarıdan gelen harfleri
yerleştir, kelime kur, kelimeler patlasın. Şu an **prototip** aşamasında.

## Oyna

Adres: <https://yusufcanakier.github.io/wordris/> (telefon tarayıcısında açılır)

`main` dalına birleşen her değişiklik bu adrese kendiliğinden yayınlanır.
Bunun için depo ayarlarında GitHub Pages bir kez açılmalıdır:

1. GitHub'da depo sayfası → **Settings** → **Pages**.
2. **Source** altında **GitHub Actions** seç.

Pages, bir değişiklik birleştikten sonra açıldıysa yayını elle başlat:
**Actions** → **CI** → **Run workflow**.

## Prototipte ne var

Aynı tahta, aynı sözlük ve aynı puanlama ile üç farklı çekirdek mekanik.
Amaç üçünü de oynayıp birini seçmek. Ayrıntı: [docs/prototip.md](docs/prototip.md).

| | Mekanik | Kısaca |
| --- | --- | --- |
| A | Sıra Tabanlı | Tepsiden harf seç, sütuna bırak. Süre yok. |
| B | Gerçek Zamanlı | Harf kendiliğinden düşer; sütununu sen seçersin. |
| C | Dokun-Seç | Komşu harfleri seçerek kelimeyi sen kurarsın. |

Kelime dili ana ekrandan seçilir: Türkçe ya da İngilizce. Kelime listelerinin
kaynağı ve lisansı: [docs/sozluk.md](docs/sozluk.md).

## Geliştirme

Çalışma kuralları ve komutlar: [AGENTS.md](AGENTS.md).
