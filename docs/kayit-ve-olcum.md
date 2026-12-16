# Kayıt, istatistikler ve ölçüm

Oyuncunun ilerlemesi cihazda tutulur; hesap, giriş ya da sunucu yoktur.
Ölçüm olayları bir arayüzde toplanır ve hiçbir yere gönderilmez.

## Kayıt

Kayıt tek bir JSON belgesidir; `wordris.save.v1` anahtarında durur, bir
önceki başarılı yazım `wordris.save.v1.bak` anahtarındadır.

| Platform | Nerede | Ne zaman silinir |
| --- | --- | --- |
| Tarayıcı | `localStorage` | Tarayıcı verileri silinince; başka tarayıcıda görünmez |
| iOS | Uygulama tercihleri (`UserDefaults`, `shared_preferences` paketi) | Uygulama kaldırılınca |

iOS'ta kayıt uygulama açılırken bir kez okunur, sonra bellekten çalışılır;
her yazım hemen belleğe, arkasından sırayla cihaza gider. Cihaz okunamazsa
oyun o açılışta boş kayıtla ve yalnızca bellekte sürer, cihazdaki kayda
dokunulmaz; sonraki açılışta eski kayıt yeniden okunur.

| Grup | İçerik |
| --- | --- |
| `v`, `createdDay` | Biçimin sürümü (şu an 1); ilk açılış günü |
| `progress` | Açık en yüksek bölüm; bölüm başına en iyi yıldız, hamle, puan, deneme sayısı, ilk denemede geçildi mi; bonus kademeleri; sonsuz modda dil başına en iyi puan; Kapışma'da açık en yüksek rakip, rakip başına galibiyet / yenilgi / beraberlik ve iki kişilik oyun sayısı (`duel`); ilk reklamsız devam; günlük ödüllü reklam sayacı |
| `jokers` | Stok; 3 yıldız, seri ve uzun kelime sayaçları; günlük hediyenin günü ve döngü günü; günlük reklamlı joker sayaçları; öğretici hediyeleri |
| `stats` | Toplam kelime, uzunluğa göre kelime (3–7+), en uzun kelime ve dili, günlük seri (şimdiki, en iyi, son gün), en uzun zincir, sonsuz oyun sayısı |
| `tutorial` | Gösterilmiş joker dersleri, sonsuz mod tanıtımı ve Kapışma tanıtımı (`duel_intro`) |

Ayarlar (ses, titreşim, kelime dili) kayıt belgesinin dışında, kendi
anahtarlarında durur (`wordris.sound`, `wordris.haptics`, `wordris.lang`);
"İlerlemeyi sıfırla" onlara dokunmaz.

Kurallar:

- Kayıt her değişiklikten sonra yazılır (aynı anda gelen değişiklikler tek
  yazımda toplanır); sayfa gizlenince ya da uygulama arka plana geçince bir
  kez daha yazılır.
- Okunamayan kayıt (bozuk JSON, yanlış türde alan, sürümü olmayan belge)
  yedekten okunur; yedek de okunamazsa oyun sıfırdan başlar. Oyun hiçbir
  durumda kayıt yüzünden durmaz; tarayıcı ya da cihaz yazmayı reddederse
  (gizli pencere, dolu depo) oyun o ziyaret boyunca bellekte sürer.
- Alan eklemek sürümü artırmaz: eksik alan sıfır okunur. Bir alanın anlamı
  değişirse sürüm artar ve `SaveGame.migrations` içine bir geçiş adımı
  yazılır. Daha yeni ya da tanınmayan bir sürümün kaydı sıfırdan başlatır.
- Kayıt sıfırdan başlayınca `save_reset` olayı gönderilir (`reason`:
  `corrupt` ya da `version`; `backup`: yedekten mi okundu).
- Gün, cihazın yerel takvim günüdür. Saat geri alınırsa günlük seri, günlük
  hediye ve günlük sayaçlar değişmez.
- Süren bir deneme kaydedilmez: sayfa yenilenirse o deneme biter; yıldız ve
  ilerleme kaybolmaz.

Kod: `packages/wordris_core/lib/src/save.dart` (`SaveGame`, `SaveVault`,
`PlayerStats`), `MemoryProgressStore.toJson`, `JokerInventory.toJson`;
uygulamada `AppServices` ve `KeyValueStore`
(`lib/app/feedback/key_value_store*.dart`).

## Günlük seri

Bir bölümün, bir sonsuz oyunun ya da bir Kapışma oyununun bittiği gün
oynanmış sayılır. Ertesi gün
yine oynanırsa seri 1 artar; bir gün atlanırsa seri biter ve sonraki oyunda
1'den başlar.

## İstatistik ekranı

Ana ekrandaki **İstatistikler** düğmesi: toplam kelime, günlük seri (şimdiki
ve en iyi), en uzun kelime, tamamlanan bölüm, toplam yıldız, en uzun zincir,
Kapışma galibiyeti (ve yenilen rakip sayısı) ve kelime uzunluklarının
dağılımı. Sonsuz modun açık olduğu derlemede (`Features.endless`) dil başına
en iyi sonsuz mod puanı ve sonsuz oyun sayısı da görünür; kapalıyken kayıtta
durur ama gösterilmez.

## Ölçüm olayları

Olaylar `Analytics.log(ad, parametreler)` arayüzüne gider. Şu anki uygulama
(`DebugAnalytics`) olayları yalnızca hata ayıklama günlüğüne yazar ve son
200'ünü bellekte tutar; ağa hiçbir şey gitmez. Gerçek ölçüm servisi iOS
aşamasında aynı arayüze bağlanacak.

Kurulan kelimelerin metni hiçbir olayda yoktur; `longest` kelimenin harf
sayısıdır.

Oyun içi olayların hepsinde `mode` (`map` / `bonus` / `endless` / `duel`) ve
`lang` (kelime dili) bulunur.

| Olay | Ne zaman | Parametreler |
| --- | --- | --- |
| `tutorial_step` | Senaryolu bir bölüm geçilince | `level`, `step` |
| `level_start` | Deneme başlayınca | `level`, `attempt`, `kind` |
| `level_complete` | Bölüm geçilince | `level`, `attempt`, `stars`, `moves`, `score`, `duration_s`, `words`, `longest`, `mixer_free`, `mixer_ad`, `jokers`, `continued` |
| `level_fail` | Kayıpta | `level`, `attempt`, `moves`, `goal_pct`, `duration_s`, `mixer_free`, `mixer_ad`, `jokers` |
| `level_quit` | Bitmemiş denemeden çıkılınca ya da baştan alınınca | `level`, `moves`, `goal_pct` |
| `continue_offer` | Devam önerilince | `level` (bölümde), `ad_ready`, `free` (bölümde) |
| `continue_used` | Devam verilince | `level` (bölümde), `free` |
| `mixer_used` | Karışım uygulanınca ya da işe yaramayınca | `level` / `bonus`, `source` (`free` / `ad`), `result` (`ok` / `tray_swap` / `no_effect`), `fill_pct`, `moves` |
| `joker_used` | Joker etkisi uygulanınca | `level` (bölümde), `type`, `moves`, `fill_pct` |
| `joker_earned` | Joker kazanılınca | `type`, `source` (`bonus` / `three_star` / `streak` / `long_word` / `daily` / `ad` / `tutorial`), `overflow` |
| `daily_gift` | Günlük hediye alınınca | `cycle_day`, `streak` |
| `bonus_start`, `bonus_end` | Bonus başlayınca ve bitince | `bonus`; bitişte `score`, `tier`, `words`, `longest`, `ended_by` (`no_words` / `player`) |
| `endless_unlocked` | 10. bölüm ilk kez bitince (yalnızca sonsuz modun açık olduğu derlemede) | `level` |
| `endless_start`, `endless_end` | Sonsuz oyun başlayınca ve bitince (mod kapalıyken oyun açılamadığı için gitmez) | bitişte `score`, `stage`, `words`, `duration_s`, `continued`, `best` |
| `duel_start` | Kapışma oyunu başlayınca | `rival` (rakibin numarası; iki kişilik oyunda 0), `starts` (ilk hamle ilk tarafta mı) |
| `duel_end` | Kapışma oyunu bitince | `rival`, `result` (ilk taraf için `win` / `loss` / `draw`; bilgisayara karşı ilk taraf oyuncudur), `score`, `rival_score`, `words`, `rival_words`, `turns`, `duration_s`, `opened` (yalnızca galibiyet yeni bir rakip açtıysa: onun numarası) |
| `duel_quit` | Bitmemiş Kapışma oyunundan çıkılınca | `rival`, `turns`, `score`, `rival_score` |
| `rewarded_ad` | Ödüllü reklam bitince | `placement` (`mixer` / `continue` / `joker`), `result` (`rewarded` / `dismissed` / `failed`) |
| `interstitial_ad` | İki oyun arasında reklam sırası gelince | `placement` (`level_next` / `level_replay` / `level_map` / `bonus_end` / `endless_again` / `endless_home` / `duel_next` / `duel_again` / `duel_lobby`), `result` (`shown` / `notReady`: yüklü reklam yoktu) |
| `lang_changed` | Kelime dili değişince | `from`, `to` |
| `save_reset` | Kayıt okunamayınca | `reason`, `backup` |

`joker_earned`, `daily_gift` ve `lang_changed` bir oyunun içinde olmadığı
için `mode` ve `lang` taşımaz. `endless_end`, sonsuz oyun gerçekten bitince
bir kez gider: devam hakkı kalmadıysa kayıpta, kaldıysa oyuncu ekrandan
çıkınca ya da yeniden başlayınca.

Henüz olmayanlar: `capped`
sonucu (günlük sınır dolunca reklam düğmesi zaten görünmez), kullanıcı
özellikleri (`game_lang`, `max_level` …) ve D1/D7; bunlar ölçüm servisiyle
gelir.
