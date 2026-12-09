# wordris

"wordris" kod adlı mobil kelime oyununun deposu: yukarıdan gelen harfleri
yerleştir, kelime kur, kelimeler patlasın. Şu an **deneme sürümü** aşamasında.

## Oyna

Adres: <https://yusufcanakier.github.io/wordris/> (telefon tarayıcısında açılır)

`main` dalına birleşen her değişiklik bu adrese kendiliğinden yayınlanır.
Bunun için depo ayarlarında GitHub Pages bir kez açılmalıdır:

1. GitHub'da depo sayfası → **Settings** → **Pages**.
2. **Source** altında **GitHub Actions** seç.

Pages, bir değişiklik birleştikten sonra açıldıysa yayını elle başlat:
**Actions** → **CI** → **Run workflow**.

## Bu sürümde ne var

İkinci deneme sürümü. Ayrıntı: [docs/prototip.md](docs/prototip.md).

| Giriş | Mekanik | Kısaca |
| --- | --- | --- |
| **Oyna** | Sıra tabanlı (ana mod) | Tepsiden harf seç, sütuna bırak. Süre yok. İlk açılışta kısa öğretici. |
| **Sonsuz mod** | Gerçek zamanlı | Harf kendiliğinden düşer; sütununu sen seçersin. Hız kademeli artar. |
| **Bonus** | Dokun-seç | Komşu harfleri seçerek kelimeyi sen kurarsın. |

Kelime dili, ses ve titreşim ana ekrandan seçilir. Kelime listelerinin kaynağı
ve lisansı: [docs/sozluk.md](docs/sozluk.md).

## PR'lar kendiliğinden birleşir

`cursor/` ile başlayan bir daldan `main`'e açılan PR, CI'ı yeşil olunca
kendiliğinden birleştirilir ve oyun adresi güncellenir
(`.github/workflows/auto-merge.yml`). Çatallardan (fork) gelen PR'lar
birleştirilmez.

Durdurmak için üç yol var:

- **Tek bir PR için:** PR'ı taslak (draft) yap ya da PR'a `no-automerge`
  etiketi ekle.
- **Tamamen:** `.github/workflows/auto-merge.yml` dosyasını sil.

`.github/workflows/` altını değiştiren PR'lar kendiliğinden birleşmez; onları
elle birleştir.

## Geliştirme

Çalışma kuralları ve komutlar: [AGENTS.md](AGENTS.md).
