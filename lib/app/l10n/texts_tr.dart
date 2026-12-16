import 'package:wordris_core/wordris_core.dart';

import 'endless_texts.dart';
import 'texts.dart';

final class TurkishTexts implements Texts {
  const TurkishTexts();

  @override
  UiLanguage get language => UiLanguage.turkish;
  @override
  EndlessTexts get endless => const TurkishEndlessTexts();

  @override
  String get ok => 'Tamam';
  @override
  String get cancel => 'Vazgeç';
  @override
  String get continueOn => 'Devam';
  @override
  String get skip => 'Geç';
  @override
  String get start => 'Başla';
  @override
  String get close => 'Kapat';
  @override
  String get back => 'Geri dön';
  @override
  String get backToHome => 'Ana ekrana dön';
  @override
  String get rules => 'Kurallar';
  @override
  String get loading => 'Yükleniyor…';
  @override
  String get map => 'Harita';
  @override
  String get backToMap => 'Haritaya dön';
  @override
  String get play => 'Oyna';
  @override
  String get playAgain => 'Tekrar oyna';
  @override
  String get scoreLabel => 'PUAN';
  @override
  String get movesLabel => 'HAMLE';
  @override
  String get wordsLabel => 'KELİME';
  @override
  String get gameOver => 'Oyun bitti';
  @override
  String get leftToRight => 'soldan sağa';
  @override
  String get topToBottom => 'yukarıdan aşağıya';
  @override
  String get anyDirection => 'komşu harfler, her yöne';
  @override
  String minLetters(int count) => 'en az $count harf';
  @override
  String get pickAndPlace => 'Alttan bir harf seç, sonra bir sütuna dokun.';
  @override
  String get eraserPick => 'Silmek istediğin en üstteki harfe dokun.';
  @override
  String get adFailed => 'Reklam yüklenemedi. Sonra dene.';
  @override
  String wordCount(int count) => '$count kelime';
  @override
  String moveCount(int count) => '$count hamle';
  @override
  String pointCount(int points) => '$points puan';
  @override
  String letterCount(int count) => '$count harf';
  @override
  String longestIs(String word) => 'en uzun: $word';
  @override
  String bestChainIs(int chain) => 'en iyi zincir: x$chain';
  @override
  String get keepPlaying => 'Devam et';
  @override
  String get keepPlayingForAd => 'reklam izle · üstten yer açılır';
  @override
  String get usesSpent => 'hak bitti';
  @override
  String get noAd => 'reklam yok';

  @override
  String get homeTagline => 'Kelimeyi rakibinden önce kur';
  @override
  String get duelTitle => 'Kapışma';
  @override
  String get duelFirstDetail => 'Aynı tahtada rakibine karşı';
  @override
  String nextRival(String name) => 'Sıradaki rakip: $name';
  @override
  String get levelsTitle => 'Bölümler';
  @override
  String level(int id) => 'Bölüm $id';
  @override
  String resumeLevel(int id) => 'Devam: Bölüm $id';
  @override
  String get mapFresh => 'Bölümler ve bonuslar';
  @override
  String mapSummary(int levels, int stars) => '$levels bölüm · $stars yıldız';
  @override
  String get wordLanguage => 'KELİME DİLİ';
  @override
  String get sound => 'Ses';
  @override
  String get vibration => 'Titreşim';
  @override
  String get on => 'Açık';
  @override
  String get off => 'Kapalı';
  @override
  String get noVibration => 'Bu tarayıcı titreşimi desteklemiyor.';
  @override
  String get statsTitle => 'İstatistikler';
  @override
  String get howToPlay => 'Nasıl oynanır?';
  @override
  String get resetProgress => 'İlerlemeyi sıfırla';
  @override
  String get adPrivacyOptions => 'Reklam gizlilik seçenekleri';
  @override
  String get savedInBrowser =>
      'İlerleme yalnızca bu cihazda, bu tarayıcıda '
      'saklanır. Tarayıcı verileri silinirse ya da '
      'uygulama kaldırılırsa kayıt da gider.';
  @override
  String get savedOnDevice =>
      'İlerleme yalnızca bu cihazda saklanır. Uygulama '
      'kaldırılırsa kayıt da gider.';
  @override
  String get privacyPolicy => 'Gizlilik politikası';
  @override
  String get licensesTitle => 'Sözlük ve lisanslar';
  @override
  String version(String label) => 'Sürüm: $label';
  @override
  String get resetTitle => 'İlerleme sıfırlansın mı?';
  @override
  String get resetBody =>
      'Bölümler, yıldızlar, en iyi puanlar, jokerler ve istatistikler '
      'silinir; oyun 1. bölümden başlar. Ses, titreşim ve dil ayarları '
      'kalır. Bu geri alınamaz.';
  @override
  String get resetConfirm => 'Sıfırla';
  @override
  String get resetDone => 'İlerleme sıfırlandı.';
  @override
  String pageNotOpened(Uri address) => 'Sayfa açılamadı. Adres: $address';
  @override
  String dailyGift(int day, List<JokerKind> given) => given.isEmpty
      ? 'Günlük hediye · $day. gün: joker stoğu dolu'
      : 'Günlük hediye · $day. gün: '
            '${[for (final kind in given) '1 ${jokerName(kind)}'].join(' ve ')}';

  @override
  String jokerName(JokerKind kind) => switch (kind) {
    JokerKind.hint => 'ipucu',
    JokerKind.eraser => 'silgi',
    JokerKind.wild => 'joker harf',
  };
  @override
  String jokerTitle(JokerKind kind) => switch (kind) {
    JokerKind.hint => 'İpucu',
    JokerKind.eraser => 'Silgi',
    JokerKind.wild => 'Joker harf',
  };
  @override
  String grant(JokerSource source, JokerKind earned, JokerKind? given) {
    final from = switch (source) {
      JokerSource.lesson => 'Hediye',
      JokerSource.bonus => 'Bonus ödülü',
      JokerSource.threeStars => '3 yıldız ödülü',
      JokerSource.streak => 'Seri ödülü',
      JokerSource.longWord => 'Uzun kelime ödülü',
      JokerSource.dailyGift => 'Günlük hediye',
      JokerSource.ad => 'Reklam ödülü',
    };
    if (given == null) {
      return '$from: stok dolu, ${jokerName(earned)} eklenemedi';
    }
    if (given != earned) {
      return '$from: 1 ${jokerName(given)} '
          '(${jokerName(earned)} stoğu dolu)';
    }
    return '$from: 1 ${jokerName(given)}';
  }

  @override
  String get jokerStockFull => 'Joker stoğu dolu: kazanılan joker eklenemedi.';
  @override
  String get eraseRefused =>
      'Silgi yalnızca sütunun en üstündeki harfi siler; taşı, buzu '
      've kilidi silemez.';
  @override
  String jokerAdded(JokerKind kind) => '1 ${jokerName(kind)} eklendi.';
  @override
  String get noWordNow => 'Şu an kurulabilecek kelime yok.';
  @override
  String get jokers => 'Joker';
  @override
  String get closeJokers => 'Jokerleri kapat';
  @override
  String jokersLeftTooltip(int left) => 'Jokerler: bu oyunda $left hak';
  @override
  String get takeBack => 'Geri al';
  @override
  String get forAnAd => 'reklamla';
  @override
  String jokerInStock(JokerKind kind, int count) =>
      '${jokerTitle(kind)}: $count adet';
  @override
  String jokerForAnAd(JokerKind kind) =>
      '${jokerTitle(kind)}: reklam izleyerek';
  @override
  String jokerNoAd(JokerKind kind) => '${jokerTitle(kind)}: reklam yok';
  @override
  String jokerNone(JokerKind kind) => '${jokerTitle(kind)}: yok';
  @override
  String jokerUsesLeft(int left) => 'bu oyunda kalan hak: $left';
  @override
  String get jokerUsesOver => 'bu oyunda joker hakkı bitti';
  @override
  String jokerCounters({
    required int threeStars,
    required int threeStarsFor,
    required int streak,
    required int streakFor,
    required int longWords,
    required int longWordsFor,
  }) =>
      '3 yıldız $threeStars/$threeStarsFor · '
      'Seri $streak/$streakFor · '
      'Uzun kelime $longWords/$longWordsFor';
  @override
  String get shelfForAnAd => 'reklamla +1';
  @override
  String shelfInStock(int count) => '$count adet';
  @override
  String shelfAdTooltip(JokerKind kind) =>
      '${jokerTitle(kind)}: reklamla 1 tane al';

  @override
  String get mixer => 'Karıştır';
  @override
  String get mixerDoneToday => 'bugünlük bitti';
  @override
  String get mixerFreeTooltip => 'Karıştır: 1 ücretsiz hak';
  @override
  String get mixerAdTooltip => 'Karıştır: reklam izleyerek';
  @override
  String get mixerNoAdTooltip => 'Karıştır: reklam yok';
  @override
  String get mixerDoneTodayTooltip => 'Karıştır: bugünlük bitti';
  @override
  String get mixerSpentTooltip => 'Karıştır: hak bitti';
  @override
  String get mixNoEffect => 'Bu tahtada karıştırmak işe yaramıyor.';

  @override
  String levelRulesTitle(int id) => 'Bölüm $id · kurallar';
  @override
  List<String> levelRules({
    required int minWordLength,
    required int jokersPerGame,
    required bool obstacles,
  }) => [
    'Alttaki üç harften birini seç ve bir sütuna bırak.',
    'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur.',
    'En az $minWordLength harfli bir kelime oluşunca sayılır ve '
        'tahtadan kalkar.',
    'Hedefe ulaşınca bölüm biter. Hamle sınırı yok; az hamle daha çok '
        'yıldız getirir.',
    'Tahta tamamen dolarsa bölüm kaybedilir.',
    'Karıştır düğmesi tahtadaki harflerin yerini değiştirir; hamle saymaz. '
        'Her denemede bir kez ücretsizdir.',
    'Jokerler: ipucu kurulabilecek bir kelimeyi gösterir, silgi bir harfi '
        'siler, joker harf her harfin yerine geçer. Bir denemede en çok '
        '$jokersPerGame joker kullanılır.',
    if (obstacles)
      'Taş ve buz, yanında bir kelime kurulunca kırılır. Kilitli harf, '
          'içinde olduğu kelimeyle birlikte gider.',
    'Kelime kalkınca üstündeki harfler aşağı iner; yeni bir kelime '
        'kurarlarsa zincir olur ve her zincir adımı puanı katlar.',
  ];
  @override
  String get goalScore => 'Puan';
  @override
  String get goalWords => 'Kelime';
  @override
  String goalLongWords(int minLength) => '$minLength+ harfli';
  @override
  String get goalObstacles => 'Engel';
  @override
  String goalScoreSentence(int points) => '$points puan topla';
  @override
  String goalWordsSentence(int count) => '$count kelime kur';
  @override
  String goalLongWordsSentence(int count, int minLength) =>
      '$minLength ve daha çok harfli $count kelime kur';
  @override
  String get goalObstaclesSentence => 'Bütün engelleri temizle';
  @override
  String kindLabel(LevelKind kind) => switch (kind) {
    LevelKind.tutorial => 'Öğretici',
    LevelKind.normal => 'Normal',
    LevelKind.hard => 'Zor',
    LevelKind.boss => 'Boss',
  };
  @override
  String levelHeader(LevelKind kind) => switch (kind) {
    LevelKind.hard => 'ZOR BÖLÜM',
    LevelKind.boss => 'BOSS',
    _ => 'BÖLÜM',
  };
  @override
  String get startOver => 'Baştan başla';
  @override
  String finishedIn(int moves) => '$moves hamlede bitti';
  @override
  String get noMoveLimit => 'hamle sınırı yok';
  @override
  String movesLeftFor(int stars, int moves) =>
      '$stars yıldız için $moves hamle kaldı';
  @override
  String get guidePickWild => 'Alttaki parlayan joker harfe dokun.';
  @override
  String guidePickLetter(String letter) =>
      'Alttaki parlayan $letter harfine dokun.';
  @override
  String get guidePickColumn =>
      'Şimdi parlayan sütuna dokun. Harfi sürükleyip de bırakabilirsin.';
  @override
  String get firstMoveHint =>
      'Alttan bir harf seç, sonra bir sütuna dokun. '
      'Harfi sürükleyip de bırakabilirsin.';
  @override
  String lessonGift(JokerKind kind) => 'Hediye: 1 ${jokerName(kind)}. ';
  @override
  String levelDone(int id) => 'Bölüm $id tamam!';
  @override
  String get continueUsed => 'Devam kullanıldı: en çok 2 yıldız.';
  @override
  String get bonusOpened => 'Haritada bonus bölüm açıldı';
  @override
  String get nextLevel => 'Sonraki bölüm';
  @override
  String get replay => 'Tekrar';
  @override
  String get boardFull => 'Tahta doldu';
  @override
  String get keepPlayingFree => 'ilk seferlik ücretsiz · üstten yer açılır';
  @override
  String get startOverDetail => 'aynı tahta, yeni harfler';

  @override
  Map<String, List<String>> get lessonsAfterMove => const {
    'horizontal': ['Kelimeler soldan sağa okunur. En az 3 harf.'],
    'vertical': ['Yukarıdan aşağıya da okunur. En üstteki ilk harftir.'],
    'longWord': [
      'Uzun kelime daha çok puan getirir: 4 harf 1,5 kat, 5 harf 2 kat.',
    ],
    'wild': ['Joker harf eksik harfin yerine geçti. Kendi puanı 0.'],
  };
  @override
  Map<JokerKind, String> get lessonsBeforeJoker => const {
    JokerKind.hint:
        'Joker düğmesinden İpucu\'nu seç: kurulabilecek bir kelimeyi gösterir.',
    JokerKind.eraser:
        'Joker düğmesinden Silgi\'yi seç, en üstteki bir harfe dokun.',
    JokerKind.wild: 'Joker düğmesinden seç: her harfin yerine geçer.',
  };
  @override
  Map<JokerKind, String> get lessonsAfterJoker => const {
    JokerKind.hint:
        'İpucu hamle saymaz. Bir bölümde en çok 2 joker '
        'kullanılır.',
    JokerKind.eraser: 'Silgi hamle saymaz. Yalnızca en üstteki harfi siler.',
  };
  @override
  String get lessonBeforeMix =>
      'Bu harflerle kelime çıkmıyor. Parlayan Karıştır düğmesine dokun.';
  @override
  String get lessonAfterMix =>
      'Karıştırmak hamle saymaz. Her bölümde bir kez ücretsiz.';
  @override
  Map<String, String> get lessonIntros => const {
    'score':
        'Her harfin köşesinde puanı yazar. Az bulunan harfler daha çok puan '
        'getirir.',
    'stone':
        'Taş kelimeye girmez. Yanında bir kelime kurulunca kırılır. '
        'Bütün taşları kır.',
    'ice':
        'Buzlu harf kelimeye girmez. Yanında bir kelime kurulunca buz '
        'kırılır, harf serbest kalır.',
    'longGoal':
        'Bu bölümde hedefe yalnızca 4 ve daha çok harfli kelimeler sayılır. '
        'Kısa kelimeler yine tahtadan kalkar, yer açar.',
    'lock':
        'Kilitli harf kelimeye girer. İçinde olduğu kelime kurulunca '
        'kilit de gider.',
    'ice2': 'Çift katlı buz iki kez kırılmalı: yanında iki ayrı kelime kur.',
    'minLen4':
        'Bu bölümde 3 harfli kelimeler sayılmaz. En az 4 harfli kelime kur.',
  };

  @override
  String get duelLobbyIntro =>
      'Tahta da harfler de ortak. Kelimeyi tamamlayan '
      'harfi kim bırakırsa puanı o alır.';
  @override
  String rivalLocked(String name) => 'Bu rakip, $name yenilince açılır.';
  @override
  String get twoPlayersTitle => 'İki kişi, aynı telefonda';
  @override
  String get twoPlayersAbout =>
      'Telefonu ortaya koyun, sırayla oynayın: '
      'Mavi Turuncu\'ya karşı.';
  @override
  List<RivalText> get rivals => const [
    (name: 'Defne', about: 'Yeni başladı; çoğu kelimeyi gözden kaçırır.'),
    (name: 'Kerem', about: 'Aceleci; gördüğünü alır, arkasına bakmaz.'),
    (name: 'Elif', about: 'Dengeli oynar; arada bir önünü keser.'),
    (name: 'Baran', about: 'Az kelime kaçırır, sana fırsat da pek bırakmaz.'),
    (name: 'Nermin Hoca', about: 'Sözlüğü ezbere bilir; hata affetmez.'),
  ];
  @override
  List<String> duelIntro(int turnsPerSide) => [
    'Tahta da alttaki üç harf de ortak. Sırayla birer harf seçip bir '
        'sütuna bırakırsınız.',
    'Kelimeyi tamamlayan harfi bırakan puanı alır. Rakibine hazır kelime '
        'bırakma!',
    'Herkesin $turnsPerSide hamlesi var. Sonunda puanı yüksek olan '
        'kazanır.',
  ];
  @override
  String get blue => 'Mavi';
  @override
  String get orange => 'Turuncu';
  @override
  String get you => 'Sen';
  @override
  String round(int round, int of) => 'Tur $round/$of';
  @override
  String get bluesTurn => 'Sıra Mavi\'de';
  @override
  String get orangesTurn => 'Sıra Turuncu\'da';
  @override
  String get yourTurn => 'Sıra sende';
  @override
  String isPlaying(String name) => '$name oynuyor';
  @override
  String get leave => 'Çık';
  @override
  String get backToRivals => 'Rakiplere dön';
  @override
  String get duelRulesTitle => 'Kapışma · kurallar';
  @override
  List<String> duelRules({
    required int minWordLength,
    required int turnsPerSide,
  }) => [
    'Tahta ve alttaki üç harf iki tarafın ortağıdır. Sırası '
        'gelen bir harf seçer ve bir sütuna bırakır.',
    'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur; en az '
        '$minWordLength harfli bir kelime oluşunca '
        'sayılır ve tahtadan kalkar.',
    'Puanı, kelimeyi tamamlayan harfi bırakan alır. Kelime '
        'kalkınca aşağı inen harflerin kurduğu zincir de onundur.',
    'Tepsideki harfi sen almazsan rakibin alabilir: bıraktığın '
        'harf kadar bırakmadığın harf de önemlidir.',
    'Her tarafın $turnsPerSide hamlesi vardır. Hamleler '
        'bitince puanı yüksek olan kazanır. Tahta dolarsa oyun '
        'o anda biter.',
    'Bu modda joker ve karıştırma yoktur.',
  ];
  @override
  String get draw => 'Berabere!';
  @override
  String sideWon(String name) => '$name kazandı!';
  @override
  String get youWon => 'Kazandın!';
  @override
  String rivalWon(String name) => '$name kazandı';
  @override
  String youBuilt(int words) => '$words kelime kurdun';
  @override
  String rivalOpened(String name) => 'Yeni rakip açıldı: $name';
  @override
  String get rematch => 'Rövanş';
  @override
  String get rivalsTitle => 'Rakipler';
  @override
  String movesUnit(int count) => 'hamle';

  @override
  String finishFirst(int level) => 'Önce Bölüm $level bitmeli.';
  @override
  String bonusPlayed(String tier) => 'Bu bonus oynandı: $tier.';
  @override
  String opensAfter(int level) => 'Bölüm $level bitince açılır.';
  @override
  String levelTooltip(int id, {required bool open}) =>
      'Bölüm $id${open ? '' : ', kilitli'}';
  @override
  String bonusTooltip(int number, {required bool open}) =>
      'Bonus $number${open ? '' : ', kilitli'}';
  @override
  String get bonus => 'Bonus';
  @override
  String obstacles(int count, TileKind kind) =>
      '$count ${switch (kind) {
        TileKind.stone => 'taş',
        TileKind.ice => 'buzlu harf',
        TileKind.ice2 => 'çift katlı buz',
        TileKind.lock => 'kilitli harf',
        TileKind.letter || TileKind.wild => 'harf',
      }}';
  @override
  String wordsAtLeast(int letters) => 'Kelimeler en az $letters harfli';
  @override
  String starMoves({required int three, required int two, int? best}) =>
      '3 yıldız: $three hamle · '
      '2 yıldız: $two hamle'
      '${best == null ? '' : ' · en iyin: $best'}';

  @override
  String tierName(BonusTier tier) => switch (tier) {
    BonusTier.none => 'Kademe yok',
    BonusTier.bronze => 'Bronz',
    BonusTier.silver => 'Gümüş',
    BonusTier.gold => 'Altın',
  };
  @override
  String get tierLabel => 'KADEME';
  @override
  String get endBonusTitle => 'Bonus bitsin mi?';
  @override
  String endBonusBody(String tier) =>
      'Bu bonus bir kez oynanır. Şu anki kademen: $tier.';
  @override
  String get carryOn => 'Sürdür';
  @override
  String get finish => 'Bitir';
  @override
  String get bonusRulesTitle => 'Bonus · kurallar';
  @override
  List<String> bonusRules({required int minWordLength}) => [
    'Birbirine değen harfleri sırayla seç; çapraz da olur.',
    'En az $minWordLength harfli kelimeyi Gönder '
        'ile onayla.',
    'Yukarıdan yeni harf gelmez. Kelime kalmayınca bonus biter.',
    'Karıştır düğmesi harflerin yerini değiştirir; bir kez '
        'ücretsizdir. Kelime kalmayınca da önerilir.',
    'Kaybetmek yok, süre yok. Topladığın puan kademeni belirler.',
    'Bitir ile istediğin an bitirebilirsin. Her bonus bir kez '
        'oynanır.',
  ];
  @override
  String get bonusFirstHint =>
      'Komşu harflerin üzerinden parmağını kaydır ya da sırayla '
      'dokun, sonra Gönder.';
  @override
  String get noWordsLeft => 'Kelime kalmadı';
  @override
  String get noWordsLeftNote =>
      'Harfleri karıştırırsan yeni kelimeler çıkar. İstersen '
      'bonusu burada bitir.';
  @override
  String get mixAndCarryOn => 'Karıştır ve sürdür';
  @override
  String get free => 'ücretsiz';
  @override
  String get watchAnAd => 'reklam izle';
  @override
  String get noAdTryAnyway => 'reklam yok · yine de dene';
  @override
  String get endBonus => 'Bonusu bitir';
  @override
  String get bonusOver => 'Bonus bitti';
  @override
  String get bonusRewardRule => 'Bronz ve üstü bir joker kazandırır.';
  @override
  String get bonusRewardTaken => 'Bu bonusun ödülü daha önce alındı.';
  @override
  String get clear => 'Temizle';
  @override
  String get pickLetters => 'Harf seç';
  @override
  String get submit => 'GÖNDER';
  @override
  String get notAWord => 'Sözlükte yok';

  @override
  String get totalWords => 'Toplam kelime';
  @override
  String get dailyStreak => 'Günlük seri';
  @override
  String days(int count) => '$count gün';
  @override
  String bestDays(int count) => 'En iyi: $count gün';
  @override
  String get longestWord => 'En uzun kelime';
  @override
  String get noWordsYet => 'Henüz kelime yok';
  @override
  String get levelsDone => 'Biten bölüm';
  @override
  String get totalStars => 'Toplam yıldız';
  @override
  String get longestChain => 'En uzun zincir';
  @override
  String wins(int count) => '$count galibiyet';
  @override
  String rivalsBeaten(int beaten, int of) => 'Yenilen: $beaten / $of';
  @override
  String get wordLengths => 'KELİME UZUNLUKLARI';
  @override
  String get statsNote =>
      'Bu kayıtlar yalnızca bu cihazda tutulur; hiçbir yere '
      'gönderilmez.';
  @override
  String lettersLong(String length) => '$length harf';

  @override
  String chain(int steps) => 'ZİNCİR x$steps';
  @override
  String streak(int words) => 'SERİ x$words';

  @override
  String get adLoading => 'Reklam yükleniyor…';
  @override
  String get trialAd => 'Reklam (deneme)';
  @override
  String get trialAdFails => 'Deneme: bu reklam yüklenemeyecek.';
  @override
  String get trialAdBody =>
      'Burada gerçek bir reklam oynayacak. Şimdilik birkaç saniye '
      'bekle; ödülün kendiliğinden gelir. Erken kapatırsan ödül '
      'verilmez.';
  @override
  String get closeAd => 'Reklamı kapat';
  @override
  String get trialInterstitialBody =>
      'Uygulamada burada, iki oyun arasında, tam ekran bir reklam '
      'çıkar. Kapatınca oyun kaldığı yerden sürer.';
  @override
  String get trackingTitle => 'Reklamlar hakkında';
  @override
  String get trackingBody =>
      'Bu oyun ücretsiz; masrafını reklamlar karşılıyor.\n\n'
      'Birazdan iPhone, bu uygulamanın seni başka şirketlerin uygulama '
      've sitelerinde izlemesine izin verip vermediğini soracak. İzin '
      'verirsen ilgini çekebilecek reklamlar görürsün. Vermezsen '
      'reklam sayısı değişmez; yalnızca sana göre seçilmezler.\n\n'
      'Oyunun hiçbir özelliği bu seçime bağlı değil. Kararını sonradan '
      'iPhone ayarlarından değiştirebilirsin.';
}
