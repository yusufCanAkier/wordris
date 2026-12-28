# wordris — ajan çalışma kuralları

"wordris" kod adlı mobil oyun: harfli Tetris + kelime tamamlama. Mağaza adı
**Lettiko**: oyuncunun gördüğü her yerde bu ad yazar (`lib/app/app_name.dart`,
`ios/AppIdentity.xcconfig`, `web/`). Kodda, dosya adlarında, depo adında ve
bundle kimliğinde `wordris` kod adı kalır; bunları yeniden adlandırma.

Kodun tamamını ajanlar yazar. Kullanıcı kod yazmaz; oynar ve yön verir. Bu
yüzden her değişiklik, kullanıcının telefondan açıp deneyebileceği bir sonuçla
bitmelidir.

## Dil

- Kullanıcının okuduğu her şey Türkçe: `README.md`, `docs/`, PR başlığı ve
  açıklaması, CI adım adları.
- Oyunun arayüzü iki dillidir: telefonun (ya da tarayıcının) dili Türkçe ise
  Türkçe, başka her dilde İngilizce açılır (`UiLanguage.forLocale`). Oyuncunun
  okuduğu her metin `lib/app/l10n/` içindeki tablodadır (`Texts`;
  `texts_tr.dart` ve `texts_en.dart`) ve ekranlar onu `texts.…` ile okur.
  Ekranlara, servislere ya da Flame koduna doğrudan metin yazma: yeni metin
  tabloya eklenir ve **iki dilde birden** yazılır (biri eksikse derleme
  durur). Sonsuz modun metinleri `endless_texts.dart` içindedir.
  `test/ui_language_test.dart` tabloları, `test/app_test.dart` iki dilde
  ekranların sığmasını denetler.
- Arayüz dili kelime dilinden ayrıdır: kelime dilini oyuncu ana ekrandan
  seçer (`Language`, `dil=` bağlantısı). Oyuncu hiç seçmediyse kelime dili
  arayüz diliyle başlar. Arayüz dilini bağlantı da belirleyebilir
  (`arayuz=en` / `arayuz=tr`); uygulamada ayrı bir arayüz dili ayarı yoktur.
- Testler Türkçe'ye sabitlenmiştir (`test/flutter_test_config.dart`); İngilizce
  ekranı deneyen test bunu kendisi değiştirir (`_speak`).
- İngilizce adlar: Kapışma "Face-Off", Karıştır "Shuffle", Bölüm "Level",
  jokerler "Hint / Eraser / Wild letter". Aynı şeye iki ayrı ad verme.
- Kod, kod içi yorumlar, test adları ve commit mesajları İngilizce.
- Türkçe harfleri ASCII'ye çevirme (`İ`, `I`, `Ş`, `Ğ`, `Ü`, `Ö`, `Ç`).
  Büyük/küçük harf dönüşümünde `toUpperCase()` kullanma; `Language.normalize`
  kullan (i→İ, ı→I doğru çevrilmeli).

## Yapı

| Yol | İçerik |
| --- | --- |
| `packages/wordris_core/` | Oyun kuralları. Saf Dart; Flutter ya da Flame içe aktarılmaz. |
| `lib/app/game/` | Flame ile çizim ve animasyon; kuralların ekrandaki görüntüsü. |
| `lib/app/kit/` | Oyunun kendi arayüz parçaları: düğmeler, kartlar, alt sayfa, bildirim ve çizilmiş işaretler (`Glyph`). |
| `lib/app/screens/` | Flutter ekranları: ana ekran, Kapışma (rakipler ve oyun), harita, bölüm, bonus, sonsuz mod. Ortak parçalar `play_widgets.dart` içinde. |
| `lib/app/services/` | Ekranların paylaştığı servisler (`AppServices`): bölüm verisi, ilerleme, reklam, ölçüm. |
| `lib/app/l10n/` | Oyuncunun okuduğu bütün metinler, Türkçe ve İngilizce (`Texts`, `texts`); hangi dilin kullanılacağı (`UiLanguage`). |
| `lib/app/feedback/` | Ses, titreşim ve küçük ayarlar; her biri bir arayüzün arkasında. |
| `lib/app/platform/` | Tarayıcıya özgü parçalar (güvenli alan). |
| `ios/` | iOS uygulamasının Xcode projesi. Kimlik `ios/AppIdentity.xcconfig` içinde. |
| `codemagic.yaml` | iOS derlemesi ve TestFlight'a yükleme (Codemagic). |
| `assets/dict/` | Üretilmiş kelime listeleri. Elle düzenlenmez. |
| `assets/levels/` | Bölüm verisi: `001.json` … `300.json`, `index.json`, `scripts.<dil>.json`. |
| `tool/dict/` | Kelime listelerini üreten betik ve sabitlenmiş kaynaklar. |
| `tool/icons/` | Uygulama simgesini, açılış görselini ve web simgelerini çizen betik (`python3 tool/icons/make_icons.py`; Python 3 ve Pillow). İşaret iki puldur (lacivert ve mercan), harf içermez; renkleri `lib/app/theme.dart` ile aynı kalır. Bu görseller elle düzenlenmez. |
| `tool/sim/` | Bölümleri botla oynatan ölçüm ve ayar araçları; `mixer_stats.dart` Mixer'i, `duel_stats.dart` Kapışma'nın rakip merdivenini ölçer. |
| `tool/levels/` | 61–300 arası bölümleri üreten araç; bölüm dosyalarını okuyup yazan kod; 4. bölümün Mixer senaryosunu çizen `mixer_script.dart` ve 17. bölümün joker harf senaryosunu çizen `wild_script.dart`. |
| `web/privacy/`, `web/support/` | Gizlilik politikası ve destek sayfaları (Türkçe; `en/` altında İngilizce). Web derlemesiyle birlikte yayınlanır; App Store kaydı ve reklam onay mesajı bu adresleri gösterir. Ortak biçim `web/pages.css`. |
| `web/app-ads.txt` | Google'ın reklam hesabını doğruladığı tek satır (AdMob yayıncı kimliği). Sitenin kökünde kalmalı; reklam birimi kimliği yazılmaz. Ayrıntı: `docs/ios.md`, "app-ads.txt". |
| `docs/` | Türkçe dokümanlar. |

Kurallar:

- Bir oyun kuralı (tahta, yerçekimi, kelime bulma, zincir, puan, harf dağıtımı,
  oyun sonu) yalnızca `wordris_core` içinde durur ve orada test edilir. Çizim
  katmanı kural içermez; çekirdeğin döndürdüğü olayları (`GameEvent`) oynatır.
- Çekirdek belirlenimci kalmalı: rastgelelik yalnızca `SeededRng` üzerinden,
  aynı tohum aynı oyunu verir. Tarayıcıda (JavaScript) da aynı sonucu vermeli;
  32 biti aşan tam sayı işlemi yazma.
- Dokunma girdisi `PlayFrame` içindeki `Listener` ile oyuna iletilir
  (`pointerDown/Move/Up`). Flame'in jest sınıfları kullanılmıyor.
- Üç mekanik ayrı oyun türleridir: bölümler `LevelGame` (`TurnBasedGame`
  üzerine), sonsuz mod `RealtimeGame`, bonus `BonusGame` (`TapSelectGame`
  üzerine). Kapışma dördüncü oyun türüdür: `DuelGame` (`TurnBasedGame`
  üzerine).
- Sonsuz mod bu sürümde kapalıdır (`Features.endless`,
  `lib/app/features.dart`; ekranlar `AppServices.endlessEnabled` üzerinden
  sorar). Kapalıyken oyuncunun gördüğü hiçbir yer moda götürmez ya da ondan
  söz etmez: ana ekran girişi, 10. bölüm kartındaki satır, istatistikler,
  `mod=sonsuz` bağlantısı. Kodu, testleri ve kayıttaki alanları silme;
  kullanıcı istemeden de açma. Oyuncuya moddan söz eden yeni bir yer
  eklersen aynı denetimi koy.
- Oyuncunun gördüğü metinlerde (uygulama, `web/`, mağaza metinleri) "düşen",
  "düşür" ve "patla-" geçmez: kelime "kurulur", "sayılır", "tahtadan kalkar";
  harf "bırakılır". İngilizce'de de aynı: "falling", "drop", "pop", "burst"
  geçmez; harf "is placed", kelime "is built", "counts", "leaves the board".
  `test/wording_test.dart` bunu denetler. Kod içi adlar,
  yorumlar ve geliştirici dokümanları bu kuralın dışındadır.
- Kapışma'nın kuralı çekirdektedir (`src/modes/duel_game.dart`): sıra, taraf
  başına puan ve hamle, oyun sonu. Bilgisayarın hamlesi `DuelRival`
  (`src/duel_rival.dart`); rakiplerin becerisi `GameConfig.duelRivals`
  içindedir ve `dart run tool/sim/duel_stats.dart` ile ölçülür. Kelime
  listesi, harf dağıtımı ya da bir oyun kuralı değişince ölçüm yeniden
  çalıştırılır ve [docs/kapisma.md](docs/kapisma.md) içindeki tablo
  güncellenir. Ekranda `DuelView` rakibin sırasını oynatır; rakiplerin adları
  metin tablosundadır (`Texts.rivals`, iki dilde) ve sayısı
  `GameConfig.duelRivals` ile aynı kalmalıdır. Bu modda joker ve Mixer yoktur.
  Biten oyun `AppServices.bookDuel` ile yazılır: bilgisayara karşı yalnızca
  oyuncunun kendi kelimeleri, iki kişilik oyunda hiçbir kelime.
- Ayarlanabilir bütün sayılar `GameConfig` içinde durur
  (`packages/wordris_core/lib/src/config.dart`); koda dağıtma.
- İlerleme `ProgressStore`, reklam `RewardedAds`, ölçüm `Analytics`
  arayüzlerinin arkasındadır. Kayıt tek JSON belgesidir (`SaveGame`,
  `src/save.dart`): `MemoryProgressStore`, `JokerInventory` ve `PlayerStats`
  her değişiklikte `onChange` ile haber verir, `AppServices` belgeyi
  `SaveVault` ile cihaza yazar. Kayda yeni alan eklerken eksik alanı sıfır
  oku; anlamı değiştirirsen `SaveGame.version`'ı artırıp geçiş adımı yaz
  ([docs/kayit-ve-olcum.md](docs/kayit-ve-olcum.md)). Olaylar
  `AppServices.logEvent` ile gider (ortak `mode` ve `lang`); olay adları ve
  alanları o belgedeki tabloyla aynı kalmalı, kelime metni olaya girmez.
  Ödüllü reklam `AppServices.showRewardedAd` ile gösterilir: günlük sayacı
  ve `rewarded_ad` olayı orada. Biten bir oyunun kartından çıkan her düğme
  `AppServices.betweenGames` çağırır: araya giren reklam (`InterstitialAds`),
  sıklık kuralı (çekirdekte `InterstitialPacer`) ve reklamdan önce sorulması
  gerekenler (`AdConsent`) orada. Kaybedilen bölümden sonra çağrılmaz.
- Reklam ağına giden her çağrı `AdNetwork` arkasındadır
  (`lib/app/services/ad_network.dart`; iOS'ta `ad_network_native.dart`,
  tarayıcıda ağ yok, deneme kartları var). Ne zaman sorulacağı, yükleneceği
  ve gösterileceği `NetworkAds` içindedir ve sahte ağla test edilir
  (`test/ads_test.dart`). Depoda yalnızca Google'ın deneme kimlikleri durur
  (`ios/AdIdentity.xcconfig`); gerçek kimlik yazma. Banner ve aracı ağ
  (mediation) kullanıcı kararı olmadan eklenmez.
- Mixer'in kuralı çekirdektedir (`src/mixer.dart`, `GameSession.planMix` /
  `applyMix`): plan önce hesaplanır, reklam varsa ondan sonra uygulanır; aynı
  durum aynı planı verir. Ekranlar `MixerHost` karışımını kullanır ve
  `MixerButton` gösterir (`lib/app/screens/mixer_button.dart`); hak, reklam
  ve bildirim akışı orada tek yerdedir.
- Jokerlerin kuralı çekirdektedir: joker harf `TileKind.wild`
  (`WordFinder` yerine geçeceği harfi seçer), silgi `GameSession.erase`, ipucu
  `TurnBasedGame.takeHint` / `RealtimeGame.takeHint`; oyun başına sınır
  `GameSession.canUseJoker`. Stok, kazanım sayaçları, günlük hediye ve
  reklamlı joker sınırları `JokerInventory` içindedir (`src/jokers.dart`;
  `AppServices.jokers`, kayıtla birlikte saklanır). Ekranlar `JokerHost` karışımını
  kullanır (`lib/app/screens/joker_bar.dart`): çekmece, düğmeler, reklam ve
  `joker_used` / `joker_earned` ölçümleri orada tek yerdedir.
- `RewardedAds.show` üç sonuçtan birini döndürür (`AdResult`: ödül, yarıda
  kapatma, yüklenememe). Ödül yalnızca `rewarded` ile verilir; bildirim
  yalnızca `failed` ile çıkar.
- Ses ve titreşim yalnızca `GameFeedback` üzerinden çalınır. Tarayıcıya özgü
  kod (`package:web`) koşullu içe aktarmayla ayrı dosyada durur
  (`*_web.dart`); testler ve mağaza uygulamaları öbür dosyayı kullanır
  (`*_native.dart`). Sonraki adımların getireceği parçalar (reklam, ölçüm) da
  aynı biçimde bir arayüzün arkasına konur.
- Seslerin notaları tek yerdedir: `soundScore` (`sound_score.dart`). Tarayıcı
  bu notaları Web Audio ile çalar; iOS aynı notalardan ses dosyası üretir
  (`sound_synth.dart`) ve `audioplayers` ile çalar (`sound_clips.dart`,
  `sound_native.dart`). Bir sesi değiştirirken yalnızca notayı değiştir; iki
  platform birlikte değişir. iOS ses kategorisi "ambient" kalmalı (sessiz
  anahtarı, ses düğmeleri, oyuncunun müziği). Android uygulaması gelene kadar
  ses yalnızca iOS hedefinde açıktır; testlerde sessizdir.
- Ses ve titreşim bu makinede cihazda denenemez; bu alanda değişiklik yapınca
  PR'da neyin dinlenmediğini yaz ve [docs/ios.md](docs/ios.md) içindeki "İlk
  derlemede bakılacaklar" listesini güncelle.
- Ekranda gösterilen puan kural puanının 10 katıdır; çarpma yalnızca
  `lib/app/score_display.dart` içinde yapılır. Çekirdek ham puanı tutar.
- Ekranlar şu görünüm boyutlarında taşmamalı: 320×454, 375×553, 390×664,
  430×740. 375×553 ve üstünde tahta karesi en az 44 pt, her düğme en az
  44 pt olmalı. `test/app_test.dart` bunları denetler; yeni düğme eklerken
  oraya ekle.
- Harf dağıtımı değişirse ölçümü yeniden çalıştır ve `docs/prototip.md`
  içindeki tabloyu güncelle:
  `(cd packages/wordris_core && WORDRIS_SIM_GAMES=300 dart test test/dealing_measure_test.dart)`.
  `LetterDealing.bag` ilk prototipin dağıtımını aynen verir; karşılaştırma
  onunla yapılır.
- Ekran testleri gerçek yazı tipini (Nunito) yükler; Flutter'ın test yazı
  tipi çok daha geniş olduğu için kartlar onunla yapay olarak taşar.
- Oyunun tek bir görünümü vardır: renkler ve yazı tipi yalnızca
  `lib/app/theme.dart` içinde durur (`WordrisColors`, `wordrisFont` = Nunito;
  açık zemin, yuvarlak harf pulları, lacivert ve mercan). Ekrana renk sabiti
  yazma; paletten al.
- Düğme, kart, işaret ve bildirim oyunun kendi parçalarıdır
  (`lib/app/kit/`): `PillButton`, `LinkButton`, `RoundButton`, `ChoicePills`,
  `showGameDialog` / `DialogCard`, `showGameSheet`, `showNotice`, `Spinner`,
  `ProgressBar`, `cardDecoration`; işaretler `GameIcon(Glyph.…)` ile çizilir
  (`glyphs.dart`, 24 birimlik ızgara). Ekranlarda Material'in hazır düğmesi,
  `Icons.*`, `AlertDialog`, `SnackBar`, alt sayfası ya da ilerleme çubuğu
  kullanılmaz; `test/app_test.dart` ("the look of the game") bunu denetler.
  Yeni bir işaret gerekiyorsa `Glyph`'e ekle ve çiz. Yeni ekran `gameRoute`
  ile açılır.
- Yeni bir yazı tipi eklerken iki dilin bütün harflerinin (İ, ı, Ş, Ğ dahil)
  dosyada bulunduğunu doğrula; `test/fonts_test.dart` bunu denetler.
- Platformlar: web (yayında) ve iOS (`ios/`, bulutta derlenir;
  [docs/ios.md](docs/ios.md)). Android klasörü, paket kimliği belli olunca
  eklenecek; önce ekleme.
- iOS uygulamasının kimliği (bundle kimliği, takım kimliği, simge altındaki
  ad, paketin adı) yalnızca `ios/AppIdentity.xcconfig` içinde durur; Xcode
  projesine, `Info.plist`'e ya da `codemagic.yaml`'a yazılmaz. Bundle kimliği
  (`com.diagrun.wordgame`) ve takım kimliği kullanıcının Apple hesabında
  kayıtlıdır; kullanıcı istemeden değiştirme.
- Paketin içindeki uygulama klasörü ve çalıştırılabilir dosya `Lettiko` adını
  taşır (`WORDRIS_PRODUCT_NAME` → `PRODUCT_NAME`), Flutter'ın hazır adı
  `Runner`'ı değil. Xcode hedefi, şeması, proje dosyası ve `ios/Runner/`
  klasörü `Runner` adıyla kalır: Flutter'ın araçları bunları bu adla arar;
  yeniden adlandırma. `EXECUTABLE_NAME` ya da `PRODUCT_MODULE_NAME` ayrıca
  yazılmaz. Ayrıntı: [docs/ios.md](docs/ios.md), "Paketin adı".
- Material'ın simge yazı tipi pakete konmaz (`uses-material-design: false`).
  Simge gereken yerde `GameIcon` / `Glyph` kullan (`lib/app/kit/glyphs.dart`);
  `Icons.` ya da `Icon(` boş kutu çizer (`test/fonts_test.dart` denetler).
- iOS derlemesi bu makinede denenemez (macOS ister). `ios/` ya da
  `codemagic.yaml` değişince `test/ios_project_test.dart` çalışmalı, PR'da
  neyin denenemediği yazılmalı. Derleme Codemagic'in ücretsiz dakikalarını
  harcar: `mac_mini_m2` dışında makine seçme, her gönderimde başlayan
  tetikleyici ekleme.
- Bulut derlemesi çıkan paketi yüklemeden önce denetler
  (`ios/ci_scripts/check_ipa.py`, "Paket denetimi" adımı): reklam uygulama
  kimliği, iOS'un istediği `Info.plist` alanları, cihazda bulunmayacak
  zorunlu kitaplıklar ve paketin adı. Bu adımı kaldırma ya da hatasını
  uyarıya çevirme;
  açılışta kapanmaya yol açabilecek yeni bir şey eklenince (yeni `Info.plist`
  zorunluluğu, yeni sistem çerçevesi) denetime ve
  `test/ios_package_check_test.dart` dosyasına ekle. Bağlama ayarları
  `ios/Linking.xcconfig` içindedir. Oyun, geçerli bir reklam uygulama kimliği
  olmadan Google'ın reklam yazılımını çağırmaz (`AdIds.usable`); yeni bir
  çağrı eklerken `GoogleAdNetwork._usableIds` üzerinden geç.
- Kayıt ve ayarlar `KeyValueStore` arkasındadır: tarayıcıda `localStorage`
  (`key_value_store_web.dart`), iOS'ta uygulama tercihleri
  (`key_value_store_native.dart`, `shared_preferences`). Depo uygulama
  açılırken bir kez okunur (`openKeyValueStore`, `lib/main.dart`); okuma ve
  yazma eşzamanlıdır.
- Uygulamaya eklenen her paket iOS gizlilik bildirimini etkileyebilir
  (`ios/Runner/PrivacyInfo.xcprivacy`); ölçüm paketi eklenince bildirimi,
  App Store gizlilik yanıtlarını ve [docs/ios.md](docs/ios.md) içindeki
  bölümü güncelle. Veri toplayan ya da paylaşan her değişiklikte (yeni
  reklam ağı, ölçüm) gizlilik politikasını da iki dilde güncelle
  (`web/privacy/`); `test/store_pages_test.dart` sayfaları denetler.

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
flutter build web --release --no-web-resources-cdn --base-href /
```

iOS derlemesi bulutta yapılır; nasıl başlatılacağı
[docs/ios.md](docs/ios.md) içindedir.

Bir değişikliği bitmiş saymadan önce: biçim, analiz ve iki test takımı temiz
olmalı; ekranı etkileyen değişiklikte web derlemesi tarayıcıda telefon
boyutunda açılıp denenmeli.

## Bölüm verisi ve denge

- Bölüm dosyaları elle düzenlenebilir ama sayıları botla ölçülmeden
  değiştirilmez. Bir bölümün sayıları iki dilde ortaktır; dile özgü olan
  yalnızca yıldız eşikleri (`stars`) ve başlangıç tahtası seçimidir
  (`layout`).
- Kelime listesi (oyun katmanı), harf dağıtımı ya da bir oyun kuralı her
  değiştiğinde bölümler yeniden ayarlanır; ölçülmeden birleştirilmez. Sıra:
  `dart run tool/sim/tune.dart --write` (ilk 60 bölümü Türkçe'de tasarımdaki
  geçme oranına getirir), `dart run tool/sim/tune.dart --lang en --write`
  (İngilizce tahtaları seçer), `dart run tool/levels/generate.dart` (61–300;
  yaklaşık 30 dakika), `dart run tool/sim/sim.dart --write` (yıldız
  eşikleri), `dart run tool/sim/sim.dart --bonus` (bonus kademe eşikleri;
  `GameConfig.bonusThresholds` içine elle yazılır), sonra
  `docs/bolum-dengesi.md` güncellenir. Ayrıntılı sıra ve gerekçe o belgede,
  "Kural: kelime listesi her değiştiğinde bölümler yeniden ayarlanır"
  başlığındadır.
- 4. bölümün senaryosu (`scripts.<dil>.json` içindeki `mixer`: sıkışmış tahta
  `layout`, karışımın sonucu `mixed`, tepsi `tray`) elle yazılmaz;
  `dart run tool/levels/mixer_script.dart` çizer ve dosyaya yazar (`--dry`
  yalnızca gösterir). Kelime listesi değişirse yeniden çalıştırılır.
- `test/levels_test.dart` her bölüm dosyasını iki dilde de kurar; yeni bir
  hedef, engel ya da alan eklenince orası da güncellenir.
- Kayıt henüz yok; ileri bir bölüm bağlantıyla açılır
  (`?bolum=38`, `?mod=harita&ilerleme=23`; liste `docs/bolumler.md` içinde).

## Bu sürümde dikkat edilecekler

- Material bileşenleri `package:material_ui/material_ui.dart` içinden gelir
  (`package:flutter/material.dart` değil).
- `GameWidget` her zaman `autofocus: false` ile kurulur; yoksa klavye
  tuşlarını yutar.
- Flame bileşenleri `notify()` ile ekranı yeniler. Yerleşim sırasında doğrudan
  `setState` ya da `ValueNotifier` tetiklenmez.
- `GameWidget` her yeniden kurulduğunda (yani her `notify()` sonrası)
  `onGameResize` çağırır. `PrototypeGame` tahtayı yalnızca boyut gerçekten
  değiştiyse yeniden yerleştirir; yoksa süren animasyon yarıda kesilir. Bu
  denetimi kaldırma.
- Oyunun dışına giden bağlantılar `AppServices.openLink` ile telefonun
  tarayıcısında açılır (`lib/app/services/links.dart`); ekranlar
  `url_launcher`'ı doğrudan çağırmaz. Ana ekrandaki "Gizlilik politikası"
  bağlantısı App Store incelemesi için gereklidir (5.1.1(i)); kaldırma,
  adresi değişirse `links.dart` ile mağaza kaydındaki adresi birlikte değiştir.
- Site kendi alan adında yayınlanır: `lettiko.diagrun.com` (`web/CNAME`).
  Oyuncunun ya da inceleyicinin gördüğü hiçbir adreste `wordris` ya da
  `github.io` geçmez; `test/store_pages_test.dart` bunu ve alan adının
  `links.dart`, `web/CNAME` ve CI'da (`SITE_DOMAIN`) aynı olduğunu denetler.
  Web derlemesi kök için yapılır (`--base-href /`); `web/` altındaki sayfalar
  birbirine göreli bağlantı verir, öyle kalmalı.

## Kelime listeleri

`assets/dict/*.txt` dosyaları `dart run tool/dict/build_dict.dart` ile üretilir
ve depoya işlenir. Kaynak, sürüm ya da süzgeç değişirse betiği ve
`tool/dict/sources.lock.json` dosyasını değiştir, listeleri yeniden üret,
`docs/sozluk.md` dosyasını güncelle. Yeni bir kaynak eklemeden önce lisansını
doğrula; atıf ya da "aynı lisansla paylaş" şartı olan kaynak kullanıcı onayı
olmadan eklenmez. Lisans metinleri `third_party/` altında durur ve uygulamanın
lisans ekranına `lib/main.dart` içinden eklenir.

Her dilin iki listesi vardır (ayrıntı: `docs/sozluk.md`):

- **Oyun katmanı** (`<dil>.txt`): tahtada kendiliğinden patlayan, harf
  dağıtımının, ipucunun, botların ve bölüm kurucunun kullandığı kelimeler.
  `Dictionary.contains` bunu sorar; `DictionaryRepository.load` yalnızca bunu
  yükler.
- **Geniş katman** (`<dil>.wide.txt`): yalnızca oyuncu kelimeyi kendi seçip
  gönderdiğinde (bonus turu) sayılan ek kelimeler. `Dictionary.accepts` iki
  katmana birden bakar; `DictionaryRepository.loadWide` ikisini de yükler.
- Başında `!` olan satır **gizli** kelimedir (kaba ya da sakıncalı): geçerli
  sayılır ve puan verir ama oyun onu önermez, ona doğru harf dağıtmaz ve
  ekranda göstermez (`Dictionary.isHidden`). Oyuncuya bir kelime gösteren yeni
  bir yer eklenirse bu denetim orada da yapılmalı. Liste
  `tool/dict/blocklist.<dil>.txt` içindedir; elle yazılır, başka bir listeden
  kopyalanmaz.
- Türkçe çekimli biçimler `tool/dict/turkish_forms.dart` içindeki eklerle
  üretilir ve yalnızca sıklık listesinde geçenler alınır; yeni bir ek
  eklenince `docs/sozluk.md` içindeki tablo da güncellenir.

Oyun katmanı değişince 1, 4 ve 17. bölümlerin senaryoları
(`test/levels_test.dart` denetler) ve bölüm dengesi etkilenir; yukarıdaki
"Bölüm verisi ve denge" adımları aynı PR'da uygulanır.

## Depo ve yayın

- `main` dalına doğrudan gönderme; dal aç, PR aç, CI yeşil olsun.
- `main`'e birleşen her değişiklik CI tarafından GitHub Pages'e yayınlanır
  (`.github/workflows/ci.yml`). Kullanıcı oyunu bu adresten oynar:
  <https://lettiko.diagrun.com/>. Alan adı depo ayarında (Settings → Pages →
  Custom domain) durur; `web/CNAME` yalnızca depodaki kaydıdır, GitHub Actions
  ile yayında ayarın yerine geçmez. Ayarda bu ad yazılı değilse CI yayınlamaz
  ve uyarı verir (kurulum [README.md](README.md) içinde). Eski
  `yusufcanakier.github.io/wordris/` adreslerini GitHub yeni adrese
  yönlendirir; mağaza kaydındaki eski adresler bu yüzden çalışmaya devam eder.
- **Otomatik birleştirme** (`.github/workflows/auto-merge.yml`): CI bir PR
  için başarıyla bitince PR `main`'e birleştirilir. Koşullar: PR bu depodan
  (çatal değil), dal adı `cursor/` ile başlıyor, hedef `main`, taslak değil,
  `no-automerge` etiketi yok ve CI'ın koştuğu commit PR'ın güncel başı.
  Birleştirmeden sonra iş akışı `main` için CI'ı (`workflow_dispatch`)
  kendisi başlatır; çünkü iş akışının yaptığı birleştirme yeni koşu
  tetiklemez. Yani birleşmesini istemediğin bir PR'ı taslak aç ya da
  `no-automerge` etiketi koy; tamamen durdurmak için dosyayı sil.
- Otomatik birleştirme iş akışı depoyu çekmez ve PR'dan gelen kodu ya da
  metni çalıştırmaz; bu böyle kalmalı. `.github/workflows/` altını değiştiren
  PR'lar da kendiliğinden birleşir (PR #20 `ci.yml` dosyasını değiştirdiği
  hâlde birleşti); iş akışı dosyaları için ayrı bir koruma yoktur.
  Kendiliğinden birleşmemesi gereken her PR (örneğin kullanıcının önce bir
  ayar yapması ya da karar vermesi gereken) taslak olarak ya da
  `no-automerge` etiketiyle açılır.
- Gizli anahtarlar depoya ya da sohbete yazılmaz; CI gizli değişkenlerine
  konur.
