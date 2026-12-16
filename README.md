# Lettiko

Lettiko adlı mobil kelime oyununun deposu (kod adı "wordris"): harfleri
tahtaya yerleştir, kelime kur; **Kapışma** modunda aynı tahtada bir rakibe
karşı oyna. Şu an **deneme sürümü** aşamasında.

## Oyna

Adres: <https://yusufcanakier.github.io/wordris/> (telefon tarayıcısında açılır)

`main` dalına birleşen her değişiklik bu adrese kendiliğinden yayınlanır.
Bunun için depo ayarlarında GitHub Pages bir kez açılmalıdır:

1. GitHub'da depo sayfası → **Settings** → **Pages**.
2. **Source** altında **GitHub Actions** seç.

Pages, bir değişiklik birleştikten sonra açıldıysa yayını elle başlat:
**Actions** → **CI** → **Run workflow**.

## Bu sürümde ne var

Kapışma (rakipli oyun), bölümler ve harita. Ayrıntı:
[docs/kapisma.md](docs/kapisma.md), [docs/bolumler.md](docs/bolumler.md).

| Giriş | Mekanik | Kısaca |
| --- | --- | --- |
| **Kapışma** | Sıra tabanlı, iki taraflı | Ana ekranın ilk düğmesi. İki taraf aynı tahtada, aynı üç harfle sırayla oynar; kelimeyi tamamlayan harfi bırakan puanı alır. Beş bilgisayar rakibi sırayla açılır; iki kişi aynı telefonda da oynayabilir. |
| **Bölümler** / **Harita** | Sıra tabanlı | Hedefli bölümler: kelime, puan, uzun kelime ya da engel temizleme. Hamle sayısına göre 1–3 yıldız. İlk 60 bölüm elle ayarlı, sonrası üretilmiş. 1. bölüm öğreticidir. |
| **Bonus** | Dokun-seç | Her 5 bölümde bir haritada açılır. Dolu tahtadan komşu harfleri seçerek kelimeyi sen kurarsın. |
| **Sonsuz mod** | Gerçek zamanlı | **Bu sürümde kapalı** (`Features.endless`; kodu duruyor, sonraki bir güncellemede dönebilir). Açık derlemede 10. bölüm bitince açılır; harf kendiliğinden gelir, hız kademeli artar. |

Üç modda da **Karıştır** düğmesi var: tahtadaki harfleri yeniden dağıtır,
hamle sayılmaz; deneme başına bir kez ücretsiz, sonrası (şimdilik deneme
kartı olan) ödüllü reklamla. 4. bölüm bunu öğretir.

Bölümlerde (ve açık olduğu derlemede sonsuz modda) üç **joker** var: ipucu, silgi ve joker harf. Bir
oyunda en çok 2 joker kullanılır; jokerler bölümlerden, bonuslardan, günlük
hediyeden ve stoğu bitince ödüllü reklamdan kazanılır. 8., 14. ve 17.
bölümler birer jokeri öğretir.

İlerleme, yıldızlar, rekorlar, jokerler ve istatistikler cihazda (tarayıcıda)
saklanır; ana ekrandan **İstatistikler** açılır, **İlerlemeyi sıfırla** baştan
başlatır. İleri bir bölümü denemek için adresin sonuna parametre eklenir,
örneğin
`?mod=harita&ilerleme=23`, `?bolum=38`, `?bolum=20&joker=2` ya da
`?mod=kapisma&rakip=3`
([tam liste](docs/bolumler.md#bağlantıyla-doğrudan-açma)).

Kelime dili, ses ve titreşim ana ekrandan seçilir.

| Belge | İçerik |
| --- | --- |
| [docs/kapisma.md](docs/kapisma.md) | Kapışma: kurallar, rakipler, rakip merdiveninin ölçümü, bağlantılar. |
| [docs/bolumler.md](docs/bolumler.md) | Bölümler, hedefler, engeller, harita, bonus, sonsuz mod, bağlantılar. |
| [docs/bolum-dengesi.md](docs/bolum-dengesi.md) | Bölüm sayılarının botla ölçümü. |
| [docs/kayit-ve-olcum.md](docs/kayit-ve-olcum.md) | Cihazdaki kayıt, istatistikler, ölçüm olayları. |
| [docs/ios.md](docs/ios.md) | iOS uygulaması: kimlik, derleme, TestFlight. |
| [docs/prototip.md](docs/prototip.md) | İkinci deneme sürümü: oyun hissi ve harf dağıtımı. |
| [docs/sozluk.md](docs/sozluk.md) | Kelime listeleri: oyun ve geniş katman, Türkçe çekim kuralı, kaba söz süzgeci, kaynak ve lisans. |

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
