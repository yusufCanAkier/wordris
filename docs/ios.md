# iOS uygulaması

iOS uygulaması `ios/` klasöründedir ve bulutta derlenir: Codemagic derler,
imzalar ve TestFlight'a yükler (`codemagic.yaml`). Geliştirme makinesi Linux
olduğu için **iOS derlemesi henüz hiç çalıştırılmadı**; ilk derleme, aşağıdaki
kurulum bittikten sonra Codemagic'te yapılacak.

Kullanıcının Apple ve Codemagic tarafında yapacağı işler ayrı bir kılavuzda
adım adım yazılıdır; o kılavuz bu depoda değil, proje belgeleri arasındadır
(`ios-kurulum-adimlari.md`). Bu belge deponun içindekileri anlatır.

## Kimlik tek yerde durur

Dosya: `ios/AppIdentity.xcconfig`

| Değer | Şu an | Ne zaman değişir |
| --- | --- | --- |
| `WORDRIS_BUNDLE_ID` | `com.diagrun.wordgame` (Apple Developer'da kayıtlı) | İlk derleme yüklendikten sonra değişmez |
| `WORDRIS_TEAM_ID` | `9TLRT2N8SF` | Değişmez. Mac'te ve Xcode Cloud'da derlemek için gerekir; Codemagic takımı imza dosyalarından alır |
| `WORDRIS_DISPLAY_NAME` | `Lettiko` (mağaza adı) | Mağaza adı değişirse. Simgenin altındaki ad ve iPhone'un izin sorularında yazan ad budur; aynı ad `lib/app/app_name.dart` ve `web/` içinde de durur |
| `WORDRIS_PRODUCT_NAME` | `Lettiko` | Paketin içindeki uygulama klasörünün (`Lettiko.app`), çalıştırılabilir dosyanın ve uygulamanın kendi Swift modülünün adı. Oyuncu görmez. Yalnızca harf ve rakam: boşluk ve Türkçe harf olmaz. Bkz. "Paketin adı" |

Xcode projesi, `Info.plist` ve `codemagic.yaml` bu değerleri buradan okur;
başka hiçbir yere yazılmaz (`test/ios_project_test.dart` bunu denetler).
Bundle kimliği boş ya da `com.example.` ile başlayan bir yer tutucuysa bulut
derlemesi ilk adımda durur ve nedenini yazar.

Bundle kimliği, ilk derleme App Store Connect'e yüklendikten sonra
**değiştirilemez**. Oyuncu bu kimliği görmez; mağaza adından bağımsız seçilir.

### Paketin adı

Flutter'ın hazır projesinde çıkan uygulamanın adı her zaman `Runner`'dır:
paketin içinde `Runner.app` klasörü ve `Runner` adlı çalıştırılabilir dosya.
Bu oyunda ikisi de `Lettiko` adını taşır; uygulamanın kendi Swift sınıfları
da (`AppDelegate`, `SceneDelegate`) `Lettiko` modülünde durur.

- Ad `WORDRIS_PRODUCT_NAME` ile verilir; Xcode projesindeki uygulama hedefi
  `PRODUCT_NAME` ayarını oradan alır. Çalıştırılabilir dosyanın ve modülün
  adı ayrıca yazılmaz, `PRODUCT_NAME`'den türer.
- **Hedefin, şemanın, proje dosyasının ve klasörlerin adı `Runner` kalır**
  (`ios/Runner/`, `Runner.xcodeproj`, `Runner` şeması). Flutter'ın araçları
  ve Codemagic bunları bu adla arar; yeniden adlandırma. Değişen yalnızca
  derlemenin ürettiği şeyin adıdır.
- Bundle kimliği, takım, App Store Connect'teki uygulama kaydı ve simgenin
  altındaki ad bundan etkilenmez. Yeni derleme aynı uygulamanın yeni
  derlemesi olarak yüklenir.
- Bulut derlemesi çıkan paketin bu adı taşıdığını denetler ("Paket
  denetimi"); `Runner` adıyla çıkan paket yüklenmez.

## Projede ayarlı olanlar

| Konu | Ayar | Yer |
| --- | --- | --- |
| Cihaz | Yalnızca iPhone. iPad sonradan eklenebilir; yayından sonra **çıkarılamaz**, bu yüzden şimdilik kapalı | `TARGETED_DEVICE_FAMILY = 1` (Xcode projesi) |
| Yön | Yalnızca dik | `Info.plist` |
| En düşük iOS | 15.0 (Flutter 3.50'nin önerdiği) | Xcode projesi |
| Simge | Açık zemin üstünde oyunun iki pulu (lacivert ve mercan), harf yok; 1024 px, saydamlık yok | `ios/Runner/Assets.xcassets/AppIcon.appiconset/` |
| Açılış ekranı | Oyunun açık zemin rengi ve ortada aynı iki pul | `LaunchScreen.storyboard`, `LaunchImage.imageset/` |
| Şifreleme beyanı | `ITSAppUsesNonExemptEncryption = false`: uygulama kendi şifrelemesini kullanmaz; her yüklemede sorulan ihracat sorusu böylece sorulmaz | `Info.plist` |
| Gizlilik bildirimi | Uygulamanın kendi kodu için: toplanan veri yok; `UserDefaults` kullanımı (kayıt ve ayarlar, gerekçe `CA92.1`). Reklam paketlerinin topladıkları kendi bildirimlerindedir; bkz. "Reklamlar" | `ios/Runner/PrivacyInfo.xcprivacy` |
| Reklam kimlikleri | Depoda yalnızca Google'ın deneme kimlikleri; gerçekleri derlemede Codemagic değişkenlerinden gelir | `ios/AdIdentity.xcconfig` |
| İzleme izni metni | Türkçe ve İngilizce; telefonun diline göre | `ios/Runner/tr.lproj/`, `en.lproj/InfoPlist.strings` |
| Arayüz dili | Türkçe ve İngilizce. Telefonun dili Türkçe ise Türkçe, başka her dilde İngilizce; uygulamada ayrı bir ayar yok. iOS'a iki dil `CFBundleLocalizations` ile bildirilir (App Store kaydındaki "Diller" satırı ve iPhone Ayarları'ndaki uygulama dili seçimi buradan gelir); iki dilden biri olmayan telefonda iOS'un kendi soruları da İngilizce çıkar (`developmentRegion = en`) | `Info.plist`, `lib/app/l10n/` |
| SKAdNetwork listesi | Google'ın yayımladığı 50 kimlik (9 Aralık 2026) | `Info.plist` |
| Eklentiler | Swift Package Manager; `Podfile` yok | Flutter 3.50 varsayılanı |
| Sürüm | `pubspec.yaml` içindeki `version` (şu an 1.0.0+4). Derleme numarasını bulut verir: TestFlight'taki en yüksek sürümün son derleme numarasının bir fazlası; sürüm yükselince kaldığı yerden saymaya devam eder. `+` işaretinden sonraki sayı alt sınırdır: derleme bundan küçük numara almaz | `pubspec.yaml`, `codemagic.yaml` |
| Bağlama (linker) | `MarketplaceKit` zayıf bağlanır: Google'ın reklam yazılımı bu sistem çerçevesini ister, çerçeve ise iOS 17.4 ile geldi; zorunlu bağlanırsa uygulama daha eski iOS'ta açılmadan kapanır | `ios/Linking.xcconfig` |
| Simge yazı tipi | Yok. Oyun kendi işaretlerini çizer (`lib/app/kit/glyphs.dart`); Material'ın simge yazı tipi pakete konmaz. `Icons.` kullanan bir yer eklenirse simge boş kutu görünür; `test/fonts_test.dart` bunu denetler | `pubspec.yaml` (`uses-material-design: false`) |
| Gizlilik politikası | Ana ekranın altındaki "Gizlilik politikası" bağlantısı sayfayı telefonun tarayıcısında açar (App Review 5.1.1(i)); arayüz İngilizce ise bağlantı "Privacy policy" yazar ve İngilizce sayfayı (`privacy/en/`) açar. Aynı adres App Store Connect'teki "Privacy Policy URL" alanına yazılır | `lib/app/services/links.dart` |

Simge, açılış görseli ve web simgeleri (`web/favicon.png`, `web/icons/`) aynı
işaretten üretilir: `python3 tool/icons/make_icons.py` (Python 3 ve Pillow
ister). İşaret oyunun iki puludur: lacivert pul ve yanına konan mercan pul,
açık zemin üstünde; harf ve yazı tipi yoktur. Renkler `lib/app/theme.dart`
ile aynıdır; açılış ekranının (`LaunchScreen.storyboard`), web sayfasının
(`web/index.html`, `web/manifest.json`) ve gizlilik / destek sayfalarının
(`web/pages.css`) zemini de aynı renktir. Renk ya da işaret değişecekse betiği
değiştir, görselleri yeniden üret ve birlikte işle; görselleri elle düzenleme.
`test/ios_project_test.dart` renklerin birbirini tuttuğunu denetler.

Ölçüm paketi eklenince gizlilik bildirimi ve App Store'daki gizlilik
yanıtları birlikte güncellenmelidir.

## Bulut derlemesi: Codemagic

`codemagic.yaml` içindeki `ios-testflight` iş akışı sırayla şunları yapar:

1. **Kimlik denetimi.** Bundle kimliği yer tutucuysa, paketin adı
   (`WORDRIS_PRODUCT_NAME`) boşsa ya da gizli değerler eksikse durur ve eksik
   olanı yazar.
2. **Reklam kimlikleri.** Codemagic değişkenlerindeki üç kimliği
   `ios/AdIdentity.xcconfig` dosyasına yazar; bkz. "Reklam kimlikleri".
3. **Bağımlılıklar.** `flutter pub get`.
4. **İmzalama dosyaları.** Dağıtım sertifikasını ve App Store profilini
   Apple'dan alır; yoksa oluşturur. Elle sertifika ya da profil hazırlamak
   gerekmez.
5. **Derleme numarası.** TestFlight'taki son derleme numarasına 1 ekler;
   sonuç `pubspec.yaml` içindeki `+` sonrasındaki sayıdan küçükse o sayıyı
   alır.
6. **iOS derlemesi.** `flutter build ipa`.
7. **Paket denetimi.** Çıkan `.ipa` dosyasına bakar; açılışta kapanacak bir
   paketi yüklemeden durdurur. Bkz. "Paket denetimi".
8. **Yükleme.** `.ipa` App Store Connect'e yüklenir; Apple işledikten sonra
   TestFlight'ta görünür.

İş akışının Codemagic'te hazır bulması gerekenler:

| Ne | Adı | Nerede |
| --- | --- | --- |
| App Store Connect API anahtarı | `wordris` | Codemagic → Integrations → Developer Portal |
| Dağıtım sertifikasının özel anahtarı | `CERTIFICATE_PRIVATE_KEY` (Secret), grup `wordris_ios` | Codemagic → uygulama → Environment variables |
| Uygulama kaydı | Aynı bundle kimliğiyle | App Store Connect → Apps |
| Reklam kimlikleri (AdMob hesabı açılınca) | `WORDRIS_ADMOB_APP_ID`, `WORDRIS_AD_REWARDED`, `WORDRIS_AD_INTERSTITIAL` (Secret), grup `wordris_ios` | Codemagic → uygulama → Environment variables |

Bu değerlerin hiçbiri depoya ya da sohbete yazılmaz; depo herkese açıktır.

### Derlemeyi başlatmak

- Codemagic'te uygulama sayfasında **Start new build** → `ios-testflight`, ya da
- `ios-` ile başlayan bir etiket göndermek:
  `git tag ios-1 && git push origin ios-1`.

`main`'e birleşen değişiklikler iOS derlemesi **başlatmaz**; ücretsiz
dakikalar yalnızca istenince harcanır. Oyunun web adresi eskisi gibi her
birleşmede güncellenir.

Yüklenen derleme, App Store Connect'te "otomatik dağıtım" açık bir iç test
grubu varsa o gruba kendiliğinden gider. Dış testçilere gönderme elle yapılır
(ilk derleme Apple incelemesinden geçer).

### Paket denetimi

Derlemeden sonra `ios/ci_scripts/check_ipa.py` çıkan paketi açar ve
açılışta kapanmaya yol açan kusurları arar. Biri bile varsa adım `HATA:`
satırlarıyla durur, paket yükleme klasöründen çıkarılır
(`build/ios/refused/`) ve App Store Connect'e hiçbir şey gitmez.

| Bakılan | Neden |
| --- | --- |
| `Info.plist` içindeki `GADApplicationIdentifier` var, dolu ve biçimi doğru (`ca-app-pub-…~…`); içinde çözülmemiş `$(…)` kalmamış | Google'ın reklam yazılımı, bu kimlik eksik ya da bozukken başlatılırsa uygulamayı kapatır |
| Paketin içindeki `AdIdentity.xcconfig` aynı uygulama kimliğini taşıyor; iki reklam birimi aynı AdMob hesabından | Oyun birimleri bu kopyadan okur; `Info.plist` ile ayrı düşmemeli |
| Codemagic'teki `WORDRIS_ADMOB_APP_ID` pakettekiyle aynı | Değişken verildiği hâlde paket deneme kimliğiyle çıkmasın |
| `NSUserTrackingUsageDescription`, `SKAdNetworkItems`, açılış ekranı, sahne tanımı | İzleme sorusu açıklamasız sorulursa iOS uygulamayı kapatır; ötekiler eksikse uygulama açılmaz ya da reddedilir |
| Bundle kimliği, sürüm ve derleme numarası istenenle aynı | Yanlış paket yüklenmesin |
| Uygulama klasörünün ve çalıştırılabilir dosyanın adı `WORDRIS_PRODUCT_NAME` ile aynı | Paket Flutter'ın hazır adıyla (`Runner`) çıkmasın; bkz. "Paketin adı" |
| Uygulamanın ve içindeki çerçevelerin **zorunlu** yüklediği kitaplıklar: en düşük iOS'ta (15.0) bulunmayan sistem çerçevesi (`MarketplaceKit`, iOS 17.4) ve pakete konmamış `@rpath` çerçevesi | Zorunlu bir kitaplık bulunamazsa uygulama, kendi kodu hiç çalışmadan kapanır; hata ekranı ya da kayıt çıkmaz |

Paket Google'ın deneme kimlikleriyle çıkmışsa adım durmaz, `UYARI:` yazar.
Kimliklerin kendisi günlüğe yazılmaz. Betik yalnızca Python 3 ister ve
elle de çalıştırılabilir:
`python3 ios/ci_scripts/check_ipa.py <dosya.ipa>`. Sahte paketlerle test
edilir (`test/ios_package_check_test.dart`).

`MarketplaceKit` hatası çıkarsa `ios/Linking.xcconfig` içindeki zayıf
bağlama satırı etkisiz kalmış demektir; düzeltme depoda yapılır. Yeni bir
sistem çerçevesi aynı sorunu çıkarırsa betikteki `NEWER_SYSTEM_FRAMEWORKS`
listesine ve `ios/Linking.xcconfig` dosyasına eklenir.

## Ücretsiz kullanım koşulları

Resmî sayfalardan 9 Aralık 2026'da okundu.

### Codemagic

| Konu | Koşul |
| --- | --- |
| Ücretsiz dakika | Kişisel hesapta ayda 500 dakika, yalnızca macOS M2 makinede; her ayın 1'inde yenilenir |
| Takım (Team) hesabı | Ücretsiz dakika **yok**; 14 günlük denemeden sonra faturalama ister |
| Ortak çalışan | Kişisel plana kimse davet edilemez |
| Sınırlar | Aynı anda 1 derleme, derleme başına en çok 120 dakika, kayıtlar 30 gün saklanır |
| 500 dakika bitince | Ya ayın 1'i beklenir ya faturalama açılır (M2 dakikası 0,095 USD). **Faturalama açılmadığı sürece ücret çıkmaz** |
| Öbür makineler | M4, Linux ve Windows'ta ücretsiz dakika yok; `codemagic.yaml` bu yüzden `mac_mini_m2` kullanır |
| TestFlight'a yükleme adımı | Dakikadan düşmez |
| Hatalı derlemeler | Kullanıcı hatasıyla biten derlemeler de dakikadan düşer |

Şirket kullanımı: Codemagic ücretsiz planı "hobi ya da bağımsız projelerde
çalışan bireyler" ve "kavram kanıtı" için tanımlıyor; SSS'de "ücretsiz
dakikalar kişisel hesaplardaki kişisel ve hobi projelerine ayrılmıştır"
yazıyor. Hizmet koşullarında (son güncelleme 28.10.2020) ücretsiz planın
ticari kullanımını yasaklayan bir madde yok. Yani bir şirkete ait uygulamayı
kişisel hesaptan ücretsiz derlemek **açıkça yasak değil, açıkça izinli de
değil**. Kesinlik istenirse Codemagic desteğine yazılı sorulabilir; Xcode
Cloud'da bu belirsizlik yoktur.

Kaynaklar: <https://codemagic.io/pricing/>,
<https://docs.codemagic.io/billing/pricing/>,
<https://docs.codemagic.io/getting-started/faq/>,
<https://codemagic.io/terms/>.

### Xcode Cloud (yedek)

| Konu | Koşul |
| --- | --- |
| Ücretsiz süre | Ayda 25 işlem saati, Apple Developer Program üyeliğine dahil (şirketin zaten ödediği yıllık 99 USD) |
| Devir | Kullanılmayan saat sonraki aya geçmez |
| Ücretli katmanlar | 100 saat 49,99 USD/ay, 250 saat 99,99 USD/ay, 1.000 saat 399,99 USD/ay; yalnızca hesap sahibi abone olabilir |
| Kurulum | İlk iş akışı Mac'te Xcode içinden kurulur |

Kaynaklar: <https://developer.apple.com/xcode-cloud/>,
<https://developer.apple.com/xcode-cloud/get-started/>.

## Yedek yol: Xcode Cloud

Codemagic kullanılamazsa aynı proje Xcode Cloud'da derlenebilir.
`ios/ci_scripts/ci_post_clone.sh` hazırdır: Flutter'ı `.flutter-version`
sürümüyle kurar ve Xcode'un beklediği ayar dosyasını üretir. **Bu betik hiç
çalıştırılmadı.** Gerekenler:

1. `ios/AppIdentity.xcconfig` içinde `WORDRIS_TEAM_ID` dolu olmalı (Xcode
   Cloud otomatik imzalama için takımı ister).
2. Mac'te Xcode ile `ios/Runner.xcodeproj` açılır; **Product → Xcode Cloud →
   Create Workflow** ile iş akışı kurulur, GitHub deposuna erişim verilir.
3. İş akışına **Archive** eylemi ve TestFlight (iç test) dağıtımı eklenir;
   başlangıç koşulu olarak her gönderim yerine etiket ya da elle başlatma
   seçilir.

## Ses ve titreşim

Oyunun sesleri ve titreşimleri iOS'ta da çalışır; ana ekrandaki **Ses** ve
**Titreşim** ayarları ikisini de kapatır. Kod `lib/app/feedback/` içindedir.

| Konu | iOS'ta nasıl | Yer |
| --- | --- | --- |
| Sesler | Tarayıcıdakiyle aynı notalar. Notalar tek yerde yazılıdır; tarayıcı bunları kendi üretir, iOS'ta uygulama ilk dokunuşta kısa ses dosyalarına çevirir (uygulamanın geçici klasörüne, 1 MB'den az) | `sound_score.dart`, `sound_synth.dart` |
| Çalma | `audioplayers` paketi (MIT, ücretsiz). Her ses için önceden yüklenmiş bir çalıcı; aynı ses üst üste istenirse baştan başlar | `sound_clips.dart`, `sound_native.dart` |
| Sessiz mod | Telefonun yanındaki sessiz anahtarı (ya da Eylem düğmesi) sessizdeyken oyun da sessizdir. Ekran kilitlenince ses kesilir | iOS ses kategorisi "ambient" |
| Ses düzeyi | Telefonun ses düğmeleri oyunun sesini ayarlar | aynı |
| Oyuncunun müziği | Arkada çalan müzik ya da podcast durmaz; oyun sesleri üstüne çalar | aynı |
| Gecikme | Oyuncu ekrana dokundukça ses donanımı uyanık tutulur (duyulmayan bir döngü), son dokunuştan 20 saniye sonra bırakılır. Geç kalacak ses (250 ms'den fazla) hiç çalınmaz | `sound_clips.dart` |
| Titreşim | Flutter'ın kendi dokunsal geri bildirimi (paket yok): hafif, orta, güçlü darbe. iPhone'un ses ve dokunuş ayarlarında sistem dokunuşları kapalıysa titreşim de olmaz | `haptics_native.dart` |

Ses üç kez üst üste çalınamazsa oyun o oturumda sessiz devam eder; oyun
hiçbir durumda ses yüzünden durmaz. Ses için izin istenmez; `Info.plist`'e ve
gizlilik bildirimine ek gerekmedi.

Seslerin tarayıcıdakiyle aynı olduğu Chrome'un kendi ses üretimiyle
karşılaştırılarak ölçüldü (her nota ayrı ayrı; yükseklik, süre ve ses düzeyi
aynı). **Gerçek bir iPhone'da ise hiç dinlenmedi**; aşağıdaki "İlk derlemede
bakılacaklar" listesi bunun içindir.

## Reklamlar

iOS'ta reklamlar Google Mobile Ads (AdMob) ile gelir; tarayıcıda deneme
kartı kalır. Kod `lib/app/services/` içindedir: `network_ads.dart` (ne zaman
sorulur, yüklenir, gösterilir), `ad_network_native.dart` (Google paketine
giden çağrılar). Kullanılan paketler ücretsizdir: `google_mobile_ads`
(Apache-2.0) ve `app_tracking_transparency` (MIT).

| Konu | Nasıl |
| --- | --- |
| Ödüllü reklam | Karıştır, devam ve joker için; ödül / yarıda kapatma / yüklenememe sonuçları ve günlük sınırlar tarayıcıdakiyle aynı. Reklam hazır değilken düğmeye basılırsa 5 saniyeye kadar "Reklam yükleniyor…" görünür, olmazsa "Reklam yüklenemedi" |
| Araya giren reklam | Kazanılan bölümün kartından çıkarken (Sonraki bölüm, Tekrar, Harita), bonus sonucundan ve sonsuz modun oyun sonu kartından çıkarken. Kural çekirdektedir (`InterstitialPacer`): ilk 5 bölümde yok, uygulama açıldıktan sonraki ilk 4 dakikada yok, iki reklam arasında en az 90 saniye; izlenen ödüllü reklam bu süreyi baştan başlatır. Kaybedilen bölümden sonra gösterilmez. Yüklü reklam yoksa beklenmez |
| İlk 5 bölüm | Hiçbir şey sorulmaz, hiçbir reklam yüklenmez |
| Avrupa onayı | Google UMP: AEA, Birleşik Krallık ve İsviçre'deki oyuncuya Google'ın onay formu gösterilir. Form AdMob'da oluşturulur (kılavuz). Seçimini sonradan değiştirebilmesi gereken oyuncuya ana ekranda **Reklam gizlilik seçenekleri** düğmesi çıkar |
| İzleme izni (ATT) | Önce oyunun kendi açıklaması (tek düğme: Devam), sonra iPhone'un sorusu. Ana ekranda ya da iki oyun arasında sorulur; oyunun ortasında sorulmaz |
| İzin verilmezse | Reklam isteği "kişiselleştirilmemiş" olarak gider. Tek satırlık bir ayardır: `NetworkAds.nonPersonalisedWithoutTracking` |
| Ses | Ana ekrandaki **Ses** kapalıysa reklamlar da sessiz başlar. Reklam kapanınca oyunun ses ayarı yeniden kurulur |

### Reklam kimlikleri

Üç kimlik tek dosyada durur: `ios/AdIdentity.xcconfig` (uygulama kimliği ve
iki reklam birimi). `Info.plist` uygulama kimliğini buradan alır; dosya
uygulamayla birlikte paketlenir ve oyun reklam birimlerini o kopyadan okur.

Depodaki değerler Google'ın herkese açık **deneme kimlikleridir**: deneme
reklamı gösterir, gelir getirmez, dokunmak serbesttir. Gerçek kimlikler
depoya yazılmaz; Codemagic'te `wordris_ios` grubuna üç değişken olarak
girilir ve derlemenin "Reklam kimlikleri" adımı
(`ios/ci_scripts/write_ad_identity.sh`) dosyayı yalnızca o derleme için
yeniden yazar. Değişkenler yoksa derleme deneme reklamlarıyla çıkar ve bunu
günlüğe yazar; eksik ya da biçimi bozuk bir değer derlemeyi durdurur (yanlış
uygulama kimliği uygulamayı açılışta kapatır).

Eksik ya da bozuk bir uygulama kimliğine karşı üç ayrı önlem vardır:

1. **Yazarken.** Betik değerlerin başındaki ve sonundaki boşlukları
   (yapıştırırken gelen satır sonu dahil) atar, biçimi denetler, dosyayı
   önce bir kopyaya yazar ve kopyayı yeniden okuyup denetledikten sonra
   yerine koyar. Değişken verilmemişse depodaki dosyayı aynı biçimde
   denetler.
2. **Paketlerken.** "Paket denetimi" adımı, çıkan paketin `Info.plist`
   dosyasındaki kimliğe bakar; geçerli değilse paket yüklenmez.
3. **Çalışırken.** Oyun, paketteki `AdIdentity.xcconfig` içinde geçerli bir
   uygulama kimliği bulamazsa Google'ın reklam yazılımını hiç çağırmaz
   (`AdIds.usable`, `GoogleAdNetwork`): reklam çıkmaz, reklam düğmeleri
   "Reklam yüklenemedi" der, oyun çalışmaya devam eder.

### app-ads.txt

Google, uygulamanın reklamlarını hangi hesabın satabileceğini sitenin
kökündeki `app-ads.txt` dosyasından okur. Dosya depoda `web/app-ads.txt`
olarak durur ve web derlemesiyle birlikte
<https://lettiko.diagrun.com/app-ads.txt> adresinde yayınlanır. İçinde tek
satır vardır: AdMob hesabının yayıncı kimliği (`pub-…`). Bu kimlik gizli
değildir; reklam uygulama kimliği ve reklam birimi kimlikleri bu dosyaya da
depoya da yazılmaz.

Google dosyayı, App Store kaydındaki geliştirici sitesinin alan adında arar
(Marketing URL: `https://lettiko.diagrun.com/`). Doğrulamanın sonucu AdMob'da
**Apps → app-ads.txt** sekmesinde görünür; tarama 24 saate kadar sürebilir.
AdMob hesabı değişirse satır o sekmedeki hazır satırla değiştirilir.
`test/store_pages_test.dart` dosyanın yerini ve biçimini denetler.

### Gizlilik

- Uygulamanın gizlilik bildirimi (`PrivacyInfo.xcprivacy`) değişmedi: Apple
  kuralına göre uygulamanın bildirimi, üçüncü taraf paketlerin topladığı
  veriyi kapsamak zorunda değildir; Google'ın ve izleme izni paketinin
  bildirimleri kendi paketlerinin içinde gelir ve Xcode bunları birleştirir.
  `NSPrivacyTracking` uygulama bildiriminde `false` kalır: `true` yapılırsa
  izleme alan adları da yazılmalıdır ve izin vermeyen oyuncuda o adreslere
  giden istekler (reklam istekleri) engellenir; Google'ın kendi bildirimi de
  alan adı yazmaz.
- **App Store Connect'teki gizlilik yanıtları elle güncellenmelidir** (App
  Privacy). Google'ın bildirdiği veriler: yaklaşık konum (IP adresinden),
  cihaz kimliği, reklam verisi, ürün etkileşimi, çökme / performans / diğer
  tanılama verisi; amaçlar üçüncü taraf reklamcılığı ve analiz; cihaz
  kimliği izleme için kullanılır. Adımlar kullanıcı kılavuzundadır.

- **Gizlilik politikası ve destek sayfası** depodadır ve web derlemesiyle
  birlikte yayınlanır: `web/privacy/` ve `web/support/` (Türkçe; `en/`
  altında İngilizce). Adresler:
  <https://lettiko.diagrun.com/privacy/> ve
  <https://lettiko.diagrun.com/support/> (İngilizceleri sonuna `en/`
  eklenerek). App Store Connect'teki "Privacy Policy URL" ve "Support URL"
  alanları ile AdMob'daki Avrupa onay mesajı (Privacy & messaging → European
  regulations → mesaj → gizlilik politikası adresi) bu adresleri göstermelidir;
  ikisi de elle değiştirilir. Eski adresler
  (`https://yusufcanakier.github.io/wordris/privacy/` gibi) alan adı GitHub
  Pages ayarında durdukça yeni adrese yönlendirilir; yani eski adresin yazılı
  kaldığı bir yer de çalışır, ama adreste kod adı görünür. Alan adının
  kurulumu [README.md](../README.md) içinde, "Oyna" başlığındadır. Politika bugünkü hâli anlatır: kayıt yalnızca
  cihazda, ölçüm hizmeti yok, reklam Google AdMob'dan. Bunlardan biri
  değişince sayfalar iki dilde güncellenir.

### Açık konular

Bu sürümde yok, karar bekliyor: oyun ekranındaki banner (plandaki açık
karar), aracı ağlar (mediation), sıklık değerlerinin uzaktan ayarlanması,
reklamları kaldırma seçeneği. Avrupa'da onay formunu reddeden oyuncuya
izleme sorusu yine de sorulur; formun sonucuna göre atlanması ayrıca
yazılmalıdır.

## iOS'ta henüz olmayanlar

- **Ölçüm.** Tarayıcıdaki gibi hata ayıklama günlüğü; gerçek servis
  bağlanmadı.
- **Bölüm bağlantıları** (`?bolum=38` gibi) yalnızca tarayıcı adresinde
  çalışır.

Kayıt ve ayarlar iOS'ta kalıcıdır:
[kayit-ve-olcum.md](kayit-ve-olcum.md).

## Denenemeyenler

Aşağıdakiler macOS ve Apple hesabı gerektirdiği için bu depoda yalnızca
yazıldı; ilk bulut derlemesinde görülecek:

- Xcode projesinin derlenmesi ve arşivlenmesi.
- Codemagic'in imzalama adımları ve TestFlight'a yükleme.
- Simgenin ve açılış ekranının cihazdaki görünümü.
- Xcode Cloud betiği.
- Sesin ve titreşimin cihazdaki hâli: duyulup duyulmadığı, zamanında gelip
  gelmediği, sessiz anahtarına ve ses düğmelerine uyduğu, titreşimin gücü.
- `audioplayers` ve `path_provider` paketlerinin iOS tarafının derlenmesi.
- `url_launcher` paketinin iOS tarafının derlenmesi ve "Gizlilik
  politikası" bağlantısının Safari'yi açması.
- Reklamların tamamı: `google_mobile_ads`, `webview_flutter_wkwebview` ve
  `app_tracking_transparency` paketlerinin iOS tarafının derlenmesi;
  uygulamanın reklam kimliğiyle açılması; reklamın yüklenmesi, gösterilmesi
  ve ödülün gelmesi; onay formu ve izleme sorusu; reklamdan sonra oyun
  sesi. Reklam mantığı sahte bir reklam ağıyla test edildi
  (`test/ads_test.dart`); Google'ın paketine giden çağrılar hiç çalışmadı.

- `MarketplaceKit` için zayıf bağlama satırının (`ios/Linking.xcconfig`)
  gerçek bir Xcode derlemesindeki etkisi ve paket denetiminin gerçek bir
  `.ipa` üzerindeki sonucu. Betik sahte paketlerle test edildi; gerçek
  paketi ilk kez 3. derlemede görecek. Gerçek pakette haksız yere durursa
  Codemagic günlüğündeki `HATA:` satırı neyi beğenmediğini söyler.
- Eklentilerin getirdiği Swift paketlerinin sürümü sabit değildir: Google
  Mobile Ads her derlemede o gün çıkmış en yeni 13.x sürümüyle gelir
  (depoda `Package.resolved` yok; dosyayı ancak bir Mac üretebilir). İki
  derleme arasında reklam yazılımı değişebilir; açılışta kapanma gibi bir
  sorun derlemeden derlemeye çıkıp kaybolursa ilk bakılacak yer burasıdır.

- Paketin adı (`WORDRIS_PRODUCT_NAME`): Xcode'un uygulamayı `Lettiko.app`
  ve `Lettiko` adıyla üretmesi, Flutter'ın arşivi bu adla bulması
  (`build/ios/archive/Lettiko.xcarchive`), uygulamanın yeni modül adıyla
  açılması. Linux'ta bakılabilenler: `xcodeproj` aracı üç yapılandırmada da
  `PRODUCT_NAME`'i `Lettiko` olarak çözüyor; Flutter 3.50.2'nin aracı arşivin
  ve içindeki uygulamanın yolunu `PRODUCT_NAME`'den kuruyor (`Runner` yalnızca
  ad okunamazsa kullandığı yedek); Codemagic'in imza aracı `PRODUCT_NAME`'e
  bakmıyor. İlk kez 4. derlemede görülecek; bakılacak satırlar aşağıda,
  "Paketin adı için" başlığındadır.

Linux'ta denetlenebilenler denetlendi: Xcode projesi `xcodeproj` aracıyla
açılıyor ve bundle kimliği `ios/AppIdentity.xcconfig`'ten çözülüyor;
Codemagic'in imza ayarlayan aracı (`xcode-project use-profiles`) sahte bir
profille bu projede doğru hedefi buluyor; `Info.plist` ve gizlilik bildirimi
geçerli; Dart kodu tarayıcı dışı hedef için çözümleniyor ve testleri geçiyor.
Ses tarafında: üretilen ses dosyaları Chrome'un ürettiği sesle karşılaştırıldı;
çalıcıya giden çağrılar (ses kategorisi, yükleme, çalma, baştan başlatma)
sahte bir cihazla test edildi (`test/sound_test.dart`).

## İlk derlemede bakılacaklar

### Paketin adı için (4. derleme)

Codemagic'teki derleme günlüğünde, adım adım:

1. **Kimlik denetimi** adımında şu satır çıkmalı:
   `Uygulamanın ve çalıştırılabilir dosyanın adı: Lettiko`.
2. **iOS derlemesi** adımı hatasız bitmeli. Günlükte
   `✓ Built build/ios/archive/Lettiko.xcarchive` yazmalı (`Runner.xcarchive`
   değil). Altındaki "App Settings Validation" bölümünde
   `Version Number: 1.0.0`, `Display Name: Lettiko` ve
   `Bundle Identifier: com.diagrun.wordgame` satırları olmalı;
   `Invalid iOS archive. Does not contain Info.plist.` yazmamalı. Adım
   `Built IPA to build/ios/ipa` ile biter.
3. **Paket denetimi** adımında şu iki satır çıkmalı:
   `Uygulama: Payload/Lettiko.app, çalıştırılabilir dosya: Lettiko.` ve
   `Denetlenen dosyalar: Frameworks/…, Lettiko; en düşük iOS 15.0.`
   (listede `Runner` geçmemeli). Adım `Paket denetimi temiz.` ile bitmeli.
4. Adım `HATA: uygulama klasörünün adı 'Runner', beklenen 'Lettiko'` ya da
   `HATA: çalıştırılabilir dosyanın adı (CFBundleExecutable) 'Runner'…` ile
   durursa ad pakete ulaşmamış demektir; paket yüklenmez, düzeltme depoda
   yapılır.
5. Derleme **iOS derlemesi** adımında `Runner`, `Lettiko`, `PRODUCT_NAME`,
   `SceneDelegate` ya da `module` kelimelerinden birini anan bir hatayla
   durursa hata satırı ve üstündeki on satır yeterlidir.

Telefonda (TestFlight):

1. Uygulama **eski derlemenin üstüne güncelleme olarak** kurulmalı: ayrı bir
   ikinci simge çıkmamalı, kayıt (bölüm ilerlemesi, jokerler, ayarlar)
   yerinde durmalı.
2. Uygulama açılmalı ve ana ekran gelmeli. Açılış görselinden sonra siyah
   ya da boş ekranda kalırsa haber ver: ilk bakılacak yer, uygulamanın
   Swift sınıflarının yeni modül adıyla bulunup bulunmadığıdır
   (`Info.plist` içindeki `UISceneDelegateClassName`).
3. Simgenin altındaki ad ve Ayarlar'daki ad yine `Lettiko` olmalı.
4. Ekranlarda boş kutu gibi görünen bir simge olmamalı (simge yazı tipi
   paketten çıkarıldı).

### Arayüz dili için

Bu makinede denenemedi: iPhone'un oyuna hangi dili bildirdiği ve iOS'un iki
dili tanıyıp tanımadığı. Mantık testlerde sahte bir cihaz diliyle denendi
(`test/app_test.dart`, "the language of the screens").

1. Telefonun dili Türkçe iken oyun Türkçe açılmalı (şimdiye kadarki gibi).
2. **Ayarlar → Genel → Dil ve Bölge**'den telefonun dilini İngilizce (ya da
   Türkçe dışında herhangi bir dil) yap, oyunu yeniden aç: ana ekran,
   Kapışma (**Face-Off**), bir bölüm, joker çekmecesi, harita ve
   **Statistics** İngilizce olmalı; Türkçe kalmış bir yazı ya da kutusuna
   sığmayan bir yazı varsa ekran görüntüsüyle haber ver.
3. Oyun ilk kez İngilizce açılıyorsa (kayıt yokken) kelime dili de
   **English** seçili gelmeli; daha önce Türkçe seçilmişse Türkçe kalmalı.
4. İlk açılışta bir an Türkçe görünüp İngilizce'ye dönüyorsa haber ver
   (telefon dilini geç bildiriyor demektir; oyun bunu yerinde düzeltir ama
   görünmemesi gerekir).
5. **Ayarlar → Lettiko → Dil** satırı çıkıyorsa oradan yalnızca oyunun dili
   de değiştirilebilir (Türkçe / English).
6. İzleme sorusundaki açıklama ve "Reklamlar hakkında" kartı aynı dilde mi?

### Ses ve titreşim için

İlk TestFlight derlemesi telefona kurulunca, ses ve titreşim için:

1. Telefonun sesi açık ve sessiz anahtarı kapalıyken bir bölüm aç. Harfe
   dokununca, harf yerine oturunca ve kelime patlayınca ses geliyor mu?
2. Ses hareketle aynı anda mı geliyor, yoksa gözle görülür biçimde geç mi?
   Özellikle bir süre dokunmadan bekledikten sonraki ilk seste.
3. Sessiz anahtarını sessize al: oyun sesi kesilmeli. Geri aç: ses dönmeli.
4. Oyundayken ses düğmelerine bas: oyun sesi kısılıp açılmalı.
5. Müzik uygulamasında bir şarkı başlat, oyuna dön: şarkı durmamalı, oyun
   sesleri üstüne duyulmalı.
6. Harf yerleşirken, kelime patlarken ve zincirde titreşim hissediliyor mu;
   gücü az mı, çok mu?
7. Ana ekrandan **Ses**'i kapat: ses kesilmeli. **Titreşim**'i kapat:
   titreşim kesilmeli.
8. Oyundayken ana ekrana çık, bir dakika sonra dön (ya da bir arama gelsin):
   ses hâlâ çalışıyor mu?
9. Sesler tarayıcıdaki oyuna göre kısık ya da fazla yüksek mi?
10. **Kapışma**'da bir oyunu bitir: kazanınca seri sesi, bilgisayara
    kaybedince oyun sonu sesi geliyor mu? Rakip harfini seçerken ve bırakırken
    ses ve titreşim senin hamlendekiyle aynı mı?

Derleme "audioplayers" ya da "path_provider" adını anan bir hatayla durursa
Codemagic'teki hata satırı yeterlidir; düzeltme depoda yapılır.

Reklamlar için (ilk derlemeler Google'ın deneme reklamlarıyla çıkar; üstünde
"Test Ad" / "Test mode" yazar):

1. Uygulama açılıyor mu? Açılır açılmaz kapanıyorsa "Açılışta kapanırsa"
   başlığına bak.
2. İlk 5 bölümde hiçbir şey sorulmamalı, hiçbir reklam çıkmamalı.
3. 5. bölümü bitirdikten sonra ana ekrana dönünce (ya da bir sonraki bölüm
   sonunda) önce "Reklamlar hakkında" açıklaması, **Devam**'a basınca
   iPhone'un izleme sorusu gelmeli. Sorudaki açıklama telefonun dilinde mi
   (Türkçe / İngilizce)?
4. Karıştır'ın ikinci kullanımı, bölüm kaybedince **Devam et** ve joker
   çekmecesindeki reklam düğmesi: reklam açılıyor mu; sonuna kadar izlenince
   ödül geliyor mu; yarıda kapatınca ödül verilmiyor ve hak yanmıyor mu?
5. Uçak modunda aynı düğmeler: birkaç saniye "Reklam yükleniyor…", sonra
   "Reklam yüklenemedi" görünmeli; oyun takılmamalı.
6. Uygulama açıldıktan 4 dakika sonra bir bölümü kazanıp **Sonraki bölüm**'e
   bas: tam ekran reklam çıkmalı, kapatınca sonraki bölüm açılmalı. Hemen
   ardından kazanılan bölümde (90 saniye dolmadan) çıkmamalı.
7. Reklam kapandıktan sonra oyun sesleri çalışıyor mu; sessiz anahtarı hâlâ
   oyunu susturuyor mu? **Ses** kapalıyken reklam sessiz mi başlıyor?
8. Reklamdayken arkadaki müzik duruyor mu, reklamdan sonra geri geliyor mu?
   (Bilgi için; reklam sesi Google'ın denetimindedir.)

Derleme "google_mobile_ads", "GoogleMobileAds", "webview_flutter" ya da
"app_tracking_transparency" adını anan bir hatayla durursa Codemagic'teki
hata satırı yeterlidir.

## Açılışta kapanırsa

Apple, 1.0.0 sürümünün 2. derlemesini "uygulama açılışta kapandı" diyerek
reddetti (Guideline 2.1, Aralık 2026). Aynı derleme geliştiricinin kendi
iPhone'unda açılıyordu; depodaki dosyalarda her cihazda kapanmaya yol
açacak bir kusur bulunamadı. Yani neden incelemecinin cihazına ya da iOS
sürümüne bağlıdır ve **kesin nedeni yalnızca çökme kaydı söyler**.

Çökme kaydının bulunduğu yerler, sırayla:

1. App Store Connect → uygulama → **App Review** → ret mesajı. Apple çoğu
   zaman çökme kaydını (`.ips` / `.crash`) ve denediği cihazı ile iOS
   sürümünü bu mesaja ekler.
2. App Store Connect → **TestFlight** → derleme → **Crashes**.
3. Bir Mac varsa Xcode → Window → Organizer → Crashes.

Kayıtta bakılacak satırlar:

| Kayıtta görülen | Anlamı |
| --- | --- |
| `Termination Reason: DYLD` ve `Library not loaded: …` | Uygulama, cihazda olmayan bir kitaplığı zorunlu istiyor; adı satırda yazar. "Paket denetimi" bunu arar |
| `GADInvalidInitializationException` | Reklam uygulama kimliği eksik ya da bozuk |
| `NSUserTrackingUsageDescription` anan bir satır | İzleme sorusunun açıklaması eksik |
| `0x8badf00d` | Uygulama açılırken çok uzun bekledi (iOS kapattı) |
| Bunların hiçbiri | Kaydın "Crashed Thread" bölümündeki ilk satırlar, hangi parçanın kapandığını söyler; kayıt depoya değil sohbete getirilir |

Kayıt olmadan denenebilecekler, aynı derlemeyle: uygulamayı silip yeniden
kurmak (ilk açılış), telefonun dilini İngilizce ve bölgesini ABD yapmak,
uçak modunda açmak, varsa bir iPad'de açmak (uygulama orada iPhone
boyutunda çalışır).
