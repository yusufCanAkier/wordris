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
| `WORDRIS_BUNDLE_ID` | `com.example.wordris` (**yer tutucu**) | Kullanıcı Apple Developer'da bundle kimliğini kaydedince |
| `WORDRIS_TEAM_ID` | boş (**yer tutucu**) | Yalnızca Mac'te ya da Xcode Cloud'da derlenecekse; Codemagic takımı imza dosyalarından alır |
| `WORDRIS_DISPLAY_NAME` | `wordris` | Mağaza adı seçilince (simgenin altındaki ad) |

Xcode projesi, `Info.plist` ve `codemagic.yaml` bu değerleri buradan okur;
başka hiçbir yere yazılmaz (`test/ios_project_test.dart` bunu denetler).
Bundle kimliği yer tutucuyken bulut derlemesi ilk adımda durur ve nedenini
yazar.

Bundle kimliği, ilk derleme App Store Connect'e yüklendikten sonra
**değiştirilemez**. Oyuncu bu kimliği görmez; mağaza adından bağımsız seçilir.

## Projede ayarlı olanlar

| Konu | Ayar | Yer |
| --- | --- | --- |
| Cihaz | Yalnızca iPhone. iPad sonradan eklenebilir; yayından sonra **çıkarılamaz**, bu yüzden şimdilik kapalı | `TARGETED_DEVICE_FAMILY = 1` (Xcode projesi) |
| Yön | Yalnızca dik | `Info.plist` |
| En düşük iOS | 15.0 (Flutter 3.50'nin önerdiği) | Xcode projesi |
| Simge | Yer tutucu: lacivert zemin üstünde "W" taşı, 1024 px, saydamlık yok | `ios/Runner/Assets.xcassets/AppIcon.appiconset/` |
| Açılış ekranı | Oyunun zemin rengi ve ortada aynı taş | `LaunchScreen.storyboard`, `LaunchImage.imageset/` |
| Şifreleme beyanı | `ITSAppUsesNonExemptEncryption = false`: uygulama kendi şifrelemesini kullanmaz; her yüklemede sorulan ihracat sorusu böylece sorulmaz | `Info.plist` |
| Gizlilik bildirimi | İzleme yok, toplanan veri yok; `UserDefaults` kullanımı (kayıt ve ayarlar, gerekçe `CA92.1`) | `ios/Runner/PrivacyInfo.xcprivacy` |
| Eklentiler | Swift Package Manager; `Podfile` yok | Flutter 3.50 varsayılanı |
| Sürüm | `pubspec.yaml` içindeki `version` (şu an 0.1.0); derleme numarasını bulut verir | `pubspec.yaml` |

Simge ve açılış görseli yer tutucudur; mağaza adı ve görsel kimlik
belirlenince değişecek.

Reklam ya da ölçüm paketi eklenince gizlilik bildirimi, App Store'daki
gizlilik yanıtları ve (reklam için) izleme izni metni birlikte güncellenmelidir.

## Bulut derlemesi: Codemagic

`codemagic.yaml` içindeki `ios-testflight` iş akışı sırayla şunları yapar:

1. **Kimlik denetimi.** Bundle kimliği yer tutucuysa ya da gizli değerler
   eksikse durur ve eksik olanı yazar.
2. **Bağımlılıklar.** `flutter pub get`.
3. **İmzalama dosyaları.** Dağıtım sertifikasını ve App Store profilini
   Apple'dan alır; yoksa oluşturur. Elle sertifika ya da profil hazırlamak
   gerekmez.
4. **Derleme numarası.** TestFlight'taki son derleme numarasına 1 ekler; hiç
   derleme yoksa 1.
5. **iOS derlemesi.** `flutter build ipa`.
6. **Yükleme.** `.ipa` App Store Connect'e yüklenir; Apple işledikten sonra
   TestFlight'ta görünür.

İş akışının Codemagic'te hazır bulması gerekenler:

| Ne | Adı | Nerede |
| --- | --- | --- |
| App Store Connect API anahtarı | `wordris` | Codemagic → Integrations → Developer Portal |
| Dağıtım sertifikasının özel anahtarı | `CERTIFICATE_PRIVATE_KEY` (Secret), grup `wordris_ios` | Codemagic → uygulama → Environment variables |
| Uygulama kaydı | Aynı bundle kimliğiyle | App Store Connect → Apps |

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

## iOS'ta henüz olmayanlar

- **Ses ve titreşim.** İkisi de şu an yalnızca tarayıcıda çalışıyor
  (`sound_silent.dart`, `haptics_none.dart`); iOS'ta oyun sessizdir ve
  titreşim ayarı etkisizdir.
- **Reklam ve ölçüm.** Tarayıcıdaki gibi deneme kartı ve hata ayıklama
  günlüğü; gerçek servisler bağlanmadı.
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

Linux'ta denetlenebilenler denetlendi: Xcode projesi `xcodeproj` aracıyla
açılıyor ve bundle kimliği `ios/AppIdentity.xcconfig`'ten çözülüyor;
Codemagic'in imza ayarlayan aracı (`xcode-project use-profiles`) sahte bir
profille bu projede doğru hedefi buluyor; `Info.plist` ve gizlilik bildirimi
geçerli; Dart kodu tarayıcı dışı hedef için çözümleniyor ve testleri geçiyor.
