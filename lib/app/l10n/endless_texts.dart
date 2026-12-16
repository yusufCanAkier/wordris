/// What the endless mode says. It is the one place where letters do fall, so
/// its wording is kept apart from the rest (`test/wording_test.dart` leaves
/// this file out, as it does the mode's screen); the mode is not in the
/// builds that go to the store (`Features.endless`).
abstract interface class EndlessTexts {
  String get title;
  String get homeSummary;
  String opensAfterLevel(int level);
  String lockedNotice(int level);
  String get opened;
  String statsBest(String wordLanguage);
  String stage(int stage);
  String get notPlayedYet;
  String get statsGames;
  List<String> get intro;
  String get stageLabel;
  String get nextStageLabel;
  String get rulesTitle;
  List<String> rules({
    required int minWordLength,
    required int wordsPerStage,
    required int jokersPerGame,
  });
  String get restart;
  String get newRecord;
  String best(int points);
  String bestOnCard(int points);
  String get firstMoveHint;
  String stageOnCard(int stage);
  String get left;
  String get placeNow;
  String get right;
  String get next;
}

final class TurkishEndlessTexts implements EndlessTexts {
  const TurkishEndlessTexts();

  @override
  String get title => 'Sonsuz mod';
  @override
  String get homeSummary => 'Harfler kendiliğinden gelir, hız artar';
  @override
  String opensAfterLevel(int level) => '$level. bölümü bitirince açılır';
  @override
  String lockedNotice(int level) =>
      'Sonsuz mod, $level. bölümü bitirince açılır.';
  @override
  String get opened => 'Sonsuz mod açıldı';
  @override
  String statsBest(String wordLanguage) => 'Sonsuz · $wordLanguage';
  @override
  String stage(int stage) => 'Kademe $stage';
  @override
  String get notPlayedYet => 'Henüz oynanmadı';
  @override
  String get statsGames => 'Sonsuz oyun';
  @override
  List<String> get intro => const [
    'Harf yukarıdan düşer. Bir sütuna dokun ya da parmağını kaydır: harf o '
        'sütuna geçer.',
    'Parmağını kaldırınca harf hemen yerine oturur. Alttaki orta düğme de '
        'aynı işi yapar.',
    'Sağ üstte sıradaki iki harf görünür. Kelimeni onlara göre kur.',
  ];
  @override
  String get stageLabel => 'KADEME';
  @override
  String get nextStageLabel => 'SONRAKİ KADEME';
  @override
  String get rulesTitle => 'Sonsuz mod · kurallar';
  @override
  List<String> rules({
    required int minWordLength,
    required int wordsPerStage,
    required int jokersPerGame,
  }) => [
    'Harfler yukarıdan düşer. Bir sütuna dokun: harf oraya düşer.',
    'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur.',
    'En az $minWordLength harfli bir kelime oluşunca '
        'kendiliğinden patlar.',
    'Her $wordsPerStage kelimede kademe artar: '
        'harfler hızlanır, kelimeler daha çok puan getirir.',
    'Yığın tepeye yaklaşınca düşüş biraz yavaşlar.',
    'Harfin çıktığı sütun tepeye kadar dolarsa oyun biter.',
    'Karıştır düğmesi yığındaki harflerin yerini değiştirir. '
        'Her oyunda bir kez ücretsizdir.',
    'Jokerler: ipucu düşen harf için bir sütun gösterir, silgi '
        'bir harfi siler, joker harf düşen harfi her harfin '
        'yerine geçen bir harfe çevirir. Bir oyunda en çok '
        '$jokersPerGame joker kullanılır.',
  ];
  @override
  String get restart => 'Yeniden başlat';
  @override
  String get newRecord => 'Yeni rekor!';
  @override
  String best(int points) => 'en iyi: $points';
  @override
  String bestOnCard(int points) => 'En iyi: $points';
  @override
  String get firstMoveHint =>
      'Bir sütuna dokun: harf oraya düşer. '
      'Parmağını kaydırarak yer seç, bırakınca düşer.';
  @override
  String stageOnCard(int stage) => 'kademe $stage';
  @override
  String get left => 'Sola';
  @override
  String get placeNow => 'Hemen bırak';
  @override
  String get right => 'Sağa';
  @override
  String get next => 'SIRADAKİ';
}

final class EnglishEndlessTexts implements EndlessTexts {
  const EnglishEndlessTexts();

  @override
  String get title => 'Endless mode';
  @override
  String get homeSummary => 'Letters come by themselves and speed up';
  @override
  String opensAfterLevel(int level) => 'Opens after level $level';
  @override
  String lockedNotice(int level) =>
      'Endless mode opens once you finish level $level.';
  @override
  String get opened => 'Endless mode opened';
  @override
  String statsBest(String wordLanguage) => 'Endless · $wordLanguage';
  @override
  String stage(int stage) => 'Stage $stage';
  @override
  String get notPlayedYet => 'Not played yet';
  @override
  String get statsGames => 'Endless games';
  @override
  List<String> get intro => const [
    'A letter comes down from the top. Tap a column or slide your finger: '
        'the letter moves to that column.',
    'When you lift your finger the letter settles at once. The middle '
        'button below does the same.',
    'The next two letters show at the top right. Plan your word around '
        'them.',
  ];
  @override
  String get stageLabel => 'STAGE';
  @override
  String get nextStageLabel => 'NEXT STAGE';
  @override
  String get rulesTitle => 'Endless mode · rules';
  @override
  List<String> rules({
    required int minWordLength,
    required int wordsPerStage,
    required int jokersPerGame,
  }) => [
    'Letters come down from the top. Tap a column: the letter lands there.',
    'Words read left to right or top to bottom.',
    'When a word of at least $minWordLength letters forms, it counts and '
        'leaves the board by itself.',
    'The stage goes up every $wordsPerStage words: letters speed up and '
        'words score more.',
    'When the pile nears the top, the letters slow down a little.',
    'The game ends when the column a letter comes in on is full to the top.',
    'The Shuffle button rearranges the letters in the pile. It is free '
        'once per game.',
    'Jokers: the hint shows a column for the letter on its way, the eraser '
        'removes a letter, the wild letter turns the letter on its way into '
        'one that stands in for any letter. At most $jokersPerGame jokers '
        'can be used per game.',
  ];
  @override
  String get restart => 'Restart';
  @override
  String get newRecord => 'New record!';
  @override
  String best(int points) => 'best: $points';
  @override
  String bestOnCard(int points) => 'Best: $points';
  @override
  String get firstMoveHint =>
      'Tap a column: the letter lands there. '
      'Slide your finger to choose a place; it lands when you let go.';
  @override
  String stageOnCard(int stage) => 'stage $stage';
  @override
  String get left => 'Left';
  @override
  String get placeNow => 'Place now';
  @override
  String get right => 'Right';
  @override
  String get next => 'NEXT';
}
