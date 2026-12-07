# wordris — ajan çalışma kuralları

"wordris" kod adlı mobil oyun: harfli Tetris + kelime tamamlama. Mağaza adı ayrı
belirlenecek; kodda ve dosya adlarında `wordris` kullanılır.

Kodun tamamını ajanlar yazar. Kullanıcı kod yazmaz; oynar ve yön verir. Bu
yüzden her değişiklik, kullanıcının telefondan açıp deneyebileceği bir sonuçla
bitmelidir.

## Dil

- Kullanıcıya görünen her şey Türkçe: uygulama metinleri, `README.md`, `docs/`,
  PR başlığı ve açıklaması, CI adım adları.
- Kod, kod içi yorumlar, test adları ve commit mesajları İngilizce.
- Türkçe harfleri ASCII'ye çevirme (`İ`, `I`, `Ş`, `Ğ`, `Ü`, `Ö`, `Ç`).
  Büyük/küçük harf dönüşümünde `toUpperCase()` kullanma; `Language.normalize`
  kullan (i→İ, ı→I doğru çevrilmeli).

## Yapı

| Yol | İçerik |
| --- | --- |
| `packages/wordris_core/` | Oyun kuralları. Saf Dart; Flutter ya da Flame içe aktarılmaz. |
| `lib/app/game/` | Flame ile çizim ve animasyon; kuralların ekrandaki görüntüsü. |
| `lib/app/screens/` | Flutter ekranları: mekanik seçimi, oyun ekranı. |
| `assets/dict/` | Üretilmiş kelime listeleri. Elle düzenlenmez. |
| `tool/dict/` | Kelime listelerini üreten betik ve sabitlenmiş kaynaklar. |
| `docs/` | Türkçe dokümanlar. |

Kurallar:

- Bir oyun kuralı (tahta, yerçekimi, kelime bulma, zincir, puan, harf dağıtımı,
  oyun sonu) yalnızca `wordris_core` içinde durur ve orada test edilir. Çizim
  katmanı kural içermez; çekirdeğin döndürdüğü olayları (`GameEvent`) oynatır.
- Çekirdek belirlenimci kalmalı: rastgelelik yalnızca `SeededRng` üzerinden,
  aynı tohum aynı oyunu verir. Tarayıcıda (JavaScript) da aynı sonucu vermeli;
  32 biti aşan tam sayı işlemi yazma.
- Dokunma girdisi `GameScreen` içindeki `Listener` ile oyuna iletilir
  (`pointerDown/Move/Up`). Flame'in jest sınıfları kullanılmıyor.
- Şimdilik yalnızca web platformu var. iOS ve Android klasörleri, mağaza adı
  ve paket kimliği belli olunca eklenecek; önce ekleme.

## Komutlar

Flutter sürümü `.flutter-version` dosyasındadır; CI aynı dosyayı okur.

```sh
flutter pub get
(cd packages/wordris_core && dart pub get)

dart format lib test tool packages
flutter analyze
(cd packages/wordris_core && dart analyze --fatal-infos)

(cd packages/wordris_core && dart test)            # kurallar
(cd packages/wordris_core && dart test -p chrome)  # kurallar, tarayıcıda
flutter test                                       # ekranlar ve kelime listeleri

flutter run -d chrome                              # elle denemek için
flutter build web --release --no-web-resources-cdn --base-href /wordris/
```

Bir değişikliği bitmiş saymadan önce: biçim, analiz ve iki test takımı temiz
olmalı; ekranı etkileyen değişiklikte web derlemesi tarayıcıda telefon
boyutunda açılıp denenmeli.

## Bu sürümde dikkat edilecekler

- Material bileşenleri `package:material_ui/material_ui.dart` içinden gelir
  (`package:flutter/material.dart` değil).
- `GameWidget` her zaman `autofocus: false` ile kurulur; yoksa klavye
  tuşlarını yutar.
- Flame bileşenleri `notify()` ile ekranı yeniler. Yerleşim sırasında doğrudan
  `setState` ya da `ValueNotifier` tetiklenmez.

## Kelime listeleri

`assets/dict/*.txt` dosyaları `dart run tool/dict/build_dict.dart` ile üretilir
ve depoya işlenir. Kaynak, sürüm ya da süzgeç değişirse betiği ve
`tool/dict/sources.lock.json` dosyasını değiştir, listeleri yeniden üret,
`docs/sozluk.md` dosyasını güncelle. Yeni bir kaynak eklemeden önce lisansını
doğrula; atıf ya da "aynı lisansla paylaş" şartı olan kaynak kullanıcı onayı
olmadan eklenmez. Lisans metinleri `third_party/` altında durur ve uygulamanın
lisans ekranına `lib/main.dart` içinden eklenir.

## Depo ve yayın

- `main` dalına doğrudan gönderme; dal aç, PR aç, CI yeşil olsun.
- `main`'e birleşen her değişiklik CI tarafından GitHub Pages'e yayınlanır
  (`.github/workflows/ci.yml`). Kullanıcı oyunu bu adresten oynar.
- Gizli anahtarlar depoya ya da sohbete yazılmaz; CI gizli değişkenlerine
  konur.
