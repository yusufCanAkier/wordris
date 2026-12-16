import 'package:wordris_core/wordris_core.dart';

import 'endless_texts.dart';
import 'texts.dart';

final class EnglishTexts implements Texts {
  const EnglishTexts();

  /// "1 word", "3 words".
  static String _count(int count, String one, [String? many]) =>
      '$count ${count == 1 ? one : many ?? '${one}s'}';

  @override
  UiLanguage get language => UiLanguage.english;
  @override
  EndlessTexts get endless => const EnglishEndlessTexts();

  @override
  String get ok => 'OK';
  @override
  String get cancel => 'Cancel';
  @override
  String get continueOn => 'Continue';
  @override
  String get skip => 'Skip';
  @override
  String get start => 'Start';
  @override
  String get close => 'Close';
  @override
  String get back => 'Back';
  @override
  String get backToHome => 'Back to home';
  @override
  String get rules => 'Rules';
  @override
  String get loading => 'Loading…';
  @override
  String get map => 'Map';
  @override
  String get backToMap => 'Back to map';
  @override
  String get play => 'Play';
  @override
  String get playAgain => 'Play again';
  @override
  String get scoreLabel => 'SCORE';
  @override
  String get movesLabel => 'MOVES';
  @override
  String get wordsLabel => 'WORDS';
  @override
  String get gameOver => 'Game over';
  @override
  String get leftToRight => 'left to right';
  @override
  String get topToBottom => 'top to bottom';
  @override
  String get anyDirection => 'neighboring letters, any direction';
  @override
  String minLetters(int count) => 'min. $count letters';
  @override
  String get pickAndPlace => 'Pick a letter below, then tap a column.';
  @override
  String get eraserPick => 'Tap the top letter you want to erase.';
  @override
  String get adFailed => 'The ad could not be loaded. Try again later.';
  @override
  String wordCount(int count) => _count(count, 'word');
  @override
  String moveCount(int count) => _count(count, 'move');
  @override
  String pointCount(int points) => _count(points, 'point');
  @override
  String letterCount(int count) => _count(count, 'letter');
  @override
  String longestIs(String word) => 'longest: $word';
  @override
  String bestChainIs(int chain) => 'best chain: x$chain';
  @override
  String get keepPlaying => 'Keep playing';
  @override
  String get keepPlayingForAd => 'watch an ad · clears room at the top';
  @override
  String get usesSpent => 'none left';
  @override
  String get noAd => 'no ad';

  @override
  String get homeTagline => 'Build the word before your rival does';
  @override
  String get duelTitle => 'Face-Off';
  @override
  String get duelFirstDetail => 'You and a rival on one board';
  @override
  String nextRival(String name) => 'Next rival: $name';
  @override
  String get levelsTitle => 'Levels';
  @override
  String level(int id) => 'Level $id';
  @override
  String resumeLevel(int id) => 'Continue: Level $id';
  @override
  String get mapFresh => 'Levels and bonus rounds';
  @override
  String mapSummary(int levels, int stars) =>
      '${_count(levels, 'level')} · ${_count(stars, 'star')}';
  @override
  String get wordLanguage => 'WORD LANGUAGE';
  @override
  String get sound => 'Sound';
  @override
  String get vibration => 'Vibration';
  @override
  String get on => 'On';
  @override
  String get off => 'Off';
  @override
  String get noVibration => 'This browser does not support vibration.';
  @override
  String get statsTitle => 'Statistics';
  @override
  String get howToPlay => 'How to play?';
  @override
  String get resetProgress => 'Reset progress';
  @override
  String get adPrivacyOptions => 'Ad privacy options';
  @override
  String get savedInBrowser =>
      'Progress is kept only on this device, in this browser. If the '
      'browser data is cleared or the app is removed, the save goes too.';
  @override
  String get savedOnDevice =>
      'Progress is kept only on this device. If the app is removed, the '
      'save goes too.';
  @override
  String get privacyPolicy => 'Privacy policy';
  @override
  String get licensesTitle => 'Word lists and licenses';
  @override
  String version(String label) => 'Version: $label';
  @override
  String get resetTitle => 'Reset progress?';
  @override
  String get resetBody =>
      'Levels, stars, best scores, jokers and statistics are deleted; the '
      'game starts again at level 1. The sound, vibration and language '
      'settings stay. This cannot be undone.';
  @override
  String get resetConfirm => 'Reset';
  @override
  String get resetDone => 'Progress has been reset.';
  @override
  String pageNotOpened(Uri address) =>
      'The page could not be opened. Address: $address';
  @override
  String dailyGift(int day, List<JokerKind> given) => given.isEmpty
      ? 'Daily gift · day $day: the joker stock is full'
      : 'Daily gift · day $day: '
            '${[for (final kind in given) '1 ${jokerName(kind)}'].join(' and ')}';

  @override
  String jokerName(JokerKind kind) => switch (kind) {
    JokerKind.hint => 'hint',
    JokerKind.eraser => 'eraser',
    JokerKind.wild => 'wild letter',
  };
  @override
  String jokerTitle(JokerKind kind) => switch (kind) {
    JokerKind.hint => 'Hint',
    JokerKind.eraser => 'Eraser',
    JokerKind.wild => 'Wild letter',
  };
  @override
  String grant(JokerSource source, JokerKind earned, JokerKind? given) {
    final from = switch (source) {
      JokerSource.lesson => 'Gift',
      JokerSource.bonus => 'Bonus reward',
      JokerSource.threeStars => '3-star reward',
      JokerSource.streak => 'Streak reward',
      JokerSource.longWord => 'Long word reward',
      JokerSource.dailyGift => 'Daily gift',
      JokerSource.ad => 'Ad reward',
    };
    if (given == null) {
      return '$from: the stock is full, the ${jokerName(earned)} '
          'could not be added';
    }
    if (given != earned) {
      return '$from: 1 ${jokerName(given)} '
          '(the ${jokerName(earned)} stock is full)';
    }
    return '$from: 1 ${jokerName(given)}';
  }

  @override
  String get jokerStockFull =>
      'The joker stock is full: the joker you earned could not be added.';
  @override
  String get eraseRefused =>
      'The eraser only removes the top letter of a column; it cannot '
      'remove a stone, ice or a lock.';
  @override
  String jokerAdded(JokerKind kind) => '1 ${jokerName(kind)} added.';
  @override
  String get noWordNow => 'No word can be built right now.';
  @override
  String get jokers => 'Jokers';
  @override
  String get closeJokers => 'Close the jokers';
  @override
  String jokersLeftTooltip(int left) => 'Jokers: $left left in this game';
  @override
  String get takeBack => 'Take back';
  @override
  String get forAnAd => 'for an ad';
  @override
  String jokerInStock(JokerKind kind, int count) =>
      '${jokerTitle(kind)}: $count in stock';
  @override
  String jokerForAnAd(JokerKind kind) =>
      '${jokerTitle(kind)}: by watching an ad';
  @override
  String jokerNoAd(JokerKind kind) => '${jokerTitle(kind)}: no ad available';
  @override
  String jokerNone(JokerKind kind) => '${jokerTitle(kind)}: none';
  @override
  String jokerUsesLeft(int left) => 'jokers left in this game: $left';
  @override
  String get jokerUsesOver => 'no jokers left in this game';
  @override
  String jokerCounters({
    required int threeStars,
    required int threeStarsFor,
    required int streak,
    required int streakFor,
    required int longWords,
    required int longWordsFor,
  }) =>
      '3 stars $threeStars/$threeStarsFor · '
      'Streak $streak/$streakFor · '
      'Long word $longWords/$longWordsFor';
  @override
  String get shelfForAnAd => '+1 for an ad';
  @override
  String shelfInStock(int count) => '$count in stock';
  @override
  String shelfAdTooltip(JokerKind kind) =>
      '${jokerTitle(kind)}: get 1 for an ad';

  @override
  String get mixer => 'Shuffle';
  @override
  String get mixerDoneToday => 'done for today';
  @override
  String get mixerFreeTooltip => 'Shuffle: 1 free use';
  @override
  String get mixerAdTooltip => 'Shuffle: by watching an ad';
  @override
  String get mixerNoAdTooltip => 'Shuffle: no ad available';
  @override
  String get mixerDoneTodayTooltip => 'Shuffle: done for today';
  @override
  String get mixerSpentTooltip => 'Shuffle: none left';
  @override
  String get mixNoEffect => 'Shuffling does not help on this board.';

  @override
  String levelRulesTitle(int id) => 'Level $id · rules';
  @override
  List<String> levelRules({
    required int minWordLength,
    required int jokersPerGame,
    required bool obstacles,
  }) => [
    'Pick one of the three letters below and place it in a column.',
    'Words read left to right or top to bottom.',
    'When a word of at least $minWordLength letters forms, it counts and '
        'leaves the board.',
    'The level ends when you reach the goal. There is no move limit; fewer '
        'moves earn more stars.',
    'If the board fills up completely, the level is lost.',
    'The Shuffle button rearranges the letters on the board; it does not '
        'count as a move. It is free once per attempt.',
    'Jokers: the hint shows a word that can be built, the eraser removes a '
        'letter, the wild letter stands in for any letter. At most '
        '$jokersPerGame jokers can be used per attempt.',
    if (obstacles)
      'Stone and ice break when a word is built next to them. A locked '
          'letter goes together with the word it is part of.',
    'When a word leaves the board, the letters above it move down; if they '
        'build a new word, that is a chain, and each chain step multiplies '
        'the score.',
  ];
  @override
  String get goalScore => 'Score';
  @override
  String get goalWords => 'Words';
  @override
  String goalLongWords(int minLength) => '$minLength+ letters';
  @override
  String get goalObstacles => 'Obstacles';
  @override
  String goalScoreSentence(int points) => 'Score $points points';
  @override
  String goalWordsSentence(int count) => 'Build ${_count(count, 'word')}';
  @override
  String goalLongWordsSentence(int count, int minLength) =>
      'Build ${_count(count, 'word')} of $minLength or more letters';
  @override
  String get goalObstaclesSentence => 'Clear all the obstacles';
  @override
  String kindLabel(LevelKind kind) => switch (kind) {
    LevelKind.tutorial => 'Tutorial',
    LevelKind.normal => 'Normal',
    LevelKind.hard => 'Hard',
    LevelKind.boss => 'Boss',
  };
  @override
  String levelHeader(LevelKind kind) => switch (kind) {
    LevelKind.hard => 'HARD LEVEL',
    LevelKind.boss => 'BOSS',
    _ => 'LEVEL',
  };
  @override
  String get startOver => 'Start over';
  @override
  String finishedIn(int moves) => 'finished in ${_count(moves, 'move')}';
  @override
  String get noMoveLimit => 'no move limit';
  @override
  String movesLeftFor(int stars, int moves) =>
      '${_count(moves, 'move')} left for ${_count(stars, 'star')}';
  @override
  String get guidePickWild => 'Tap the glowing wild letter below.';
  @override
  String guidePickLetter(String letter) =>
      'Tap the glowing letter $letter below.';
  @override
  String get guidePickColumn =>
      'Now tap the glowing column. You can also drag the letter into place.';
  @override
  String get firstMoveHint =>
      'Pick a letter below, then tap a column. '
      'You can also drag the letter into place.';
  @override
  String lessonGift(JokerKind kind) => 'A gift: 1 ${jokerName(kind)}. ';
  @override
  String levelDone(int id) => 'Level $id complete!';
  @override
  String get continueUsed =>
      'Kept playing after a full board: 2 stars at most.';
  @override
  String get bonusOpened => 'A bonus round opened on the map';
  @override
  String get nextLevel => 'Next level';
  @override
  String get replay => 'Replay';
  @override
  String get boardFull => 'The board is full';
  @override
  String get keepPlayingFree => 'free the first time · clears room at the top';
  @override
  String get startOverDetail => 'same board, new letters';

  @override
  Map<String, List<String>> get lessonsAfterMove => const {
    'horizontal': ['Words read left to right. At least 3 letters.'],
    'vertical': ['They read top to bottom too. The top letter comes first.'],
    'longWord': ['A longer word scores more: 4 letters x1.5, 5 letters x2.'],
    'wild': [
      'The wild letter stood in for the missing letter. It scores 0 itself.',
    ],
  };
  @override
  Map<JokerKind, String> get lessonsBeforeJoker => const {
    JokerKind.hint:
        'Choose Hint under the Jokers button: it shows a word that can be '
        'built.',
    JokerKind.eraser:
        'Choose Eraser under the Jokers button, then tap a top letter.',
    JokerKind.wild:
        'Choose it under the Jokers button: it stands in for any letter.',
  };
  @override
  Map<JokerKind, String> get lessonsAfterJoker => const {
    JokerKind.hint:
        'A hint does not count as a move. At most 2 jokers can be used in '
        'a level.',
    JokerKind.eraser:
        'The eraser does not count as a move. It only removes a top letter.',
  };
  @override
  String get lessonBeforeMix =>
      'These letters make no word. Tap the glowing Shuffle button.';
  @override
  String get lessonAfterMix =>
      'Shuffling does not count as a move. It is free once in every level.';
  @override
  Map<String, String> get lessonIntros => const {
    'score':
        'Each letter shows its points in the corner. Rarer letters score '
        'more.',
    'stone':
        'A stone cannot be part of a word. It breaks when a word is built '
        'next to it. Break all the stones.',
    'ice':
        'An iced letter cannot be part of a word. When a word is built next '
        'to it, the ice breaks and the letter is free.',
    'longGoal':
        'In this level only words of 4 or more letters count towards the '
        'goal. Shorter words still leave the board and make room.',
    'lock':
        'A locked letter can be part of a word. When the word it is in is '
        'built, the lock goes too.',
    'ice2':
        'Double ice has to break twice: build two separate words next to it.',
    'minLen4':
        'In this level 3-letter words do not count. Build words of at least '
        '4 letters.',
  };

  @override
  String get duelLobbyIntro =>
      'The board and the letters are shared. Whoever places the letter '
      'that completes a word gets its points.';
  @override
  String rivalLocked(String name) => 'This rival opens once you beat $name.';
  @override
  String get twoPlayersTitle => 'Two players, one phone';
  @override
  String get twoPlayersAbout =>
      'Put the phone between you and take turns: Blue against Orange.';
  @override
  List<RivalText> get rivals => const [
    (name: 'Defne', about: 'New to the game; misses most words.'),
    (name: 'Kerem', about: 'Hasty; takes what he sees and never looks back.'),
    (name: 'Elif', about: 'Plays evenly; blocks you now and then.'),
    (name: 'Baran', about: 'Misses few words and leaves you few chances.'),
    (
      name: 'Prof. Nermin',
      about: 'Knows the dictionary by heart; forgives no mistake.',
    ),
  ];
  @override
  List<String> duelIntro(int turnsPerSide) => [
    'The board and the three letters below are shared. You take turns '
        'picking a letter and placing it in a column.',
    'Whoever places the letter that completes a word gets the points. Do '
        'not leave your rival a word that is almost done!',
    'Each side has ${_count(turnsPerSide, 'move')}. The higher score wins '
        'in the end.',
  ];
  @override
  String get blue => 'Blue';
  @override
  String get orange => 'Orange';
  @override
  String get you => 'You';
  @override
  String round(int round, int of) => 'Round $round/$of';
  @override
  String get bluesTurn => 'Blue to move';
  @override
  String get orangesTurn => 'Orange to move';
  @override
  String get yourTurn => 'Your turn';
  @override
  String isPlaying(String name) => '$name is playing';
  @override
  String get leave => 'Leave';
  @override
  String get backToRivals => 'Back to rivals';
  @override
  String get duelRulesTitle => 'Face-Off · rules';
  @override
  List<String> duelRules({
    required int minWordLength,
    required int turnsPerSide,
  }) => [
    'The board and the three letters below belong to both sides. The side '
        'to move picks a letter and places it in a column.',
    'Words read left to right or top to bottom; when a word of at least '
        '$minWordLength letters forms, it counts and leaves the board.',
    'The points go to whoever placed the letter that completed the word. '
        'A chain built by the letters that move down afterwards is theirs '
        'too.',
    'A letter you leave in the tray can be taken by your rival: the letter '
        'you do not play matters as much as the one you do.',
    'Each side has ${_count(turnsPerSide, 'move')}. When the moves run '
        'out, the higher score wins. If the board fills up, the game ends '
        'at once.',
    'There are no jokers and no shuffling in this mode.',
  ];
  @override
  String get draw => 'A draw!';
  @override
  String sideWon(String name) => '$name wins!';
  @override
  String get youWon => 'You won!';
  @override
  String rivalWon(String name) => '$name won';
  @override
  String youBuilt(int words) => 'you built ${_count(words, 'word')}';
  @override
  String rivalOpened(String name) => 'New rival opened: $name';
  @override
  String get rematch => 'Rematch';
  @override
  String get rivalsTitle => 'Rivals';
  @override
  String movesUnit(int count) => count == 1 ? 'move' : 'moves';

  @override
  String finishFirst(int level) => 'Finish Level $level first.';
  @override
  String bonusPlayed(String tier) => 'This bonus round was played: $tier.';
  @override
  String opensAfter(int level) => 'Opens once Level $level is finished.';
  @override
  String levelTooltip(int id, {required bool open}) =>
      'Level $id${open ? '' : ', locked'}';
  @override
  String bonusTooltip(int number, {required bool open}) =>
      'Bonus $number${open ? '' : ', locked'}';
  @override
  String get bonus => 'Bonus';
  @override
  String obstacles(int count, TileKind kind) => switch (kind) {
    TileKind.stone => _count(count, 'stone'),
    TileKind.ice => _count(count, 'iced letter'),
    TileKind.ice2 => _count(count, 'double-iced letter'),
    TileKind.lock => _count(count, 'locked letter'),
    TileKind.letter || TileKind.wild => _count(count, 'letter'),
  };
  @override
  String wordsAtLeast(int letters) => 'Words need at least $letters letters';
  @override
  String starMoves({required int three, required int two, int? best}) =>
      '3 stars: ${_count(three, 'move')} · '
      '2 stars: ${_count(two, 'move')}'
      '${best == null ? '' : ' · your best: $best'}';

  @override
  String tierName(BonusTier tier) => switch (tier) {
    BonusTier.none => 'No tier',
    BonusTier.bronze => 'Bronze',
    BonusTier.silver => 'Silver',
    BonusTier.gold => 'Gold',
  };
  @override
  String get tierLabel => 'TIER';
  @override
  String get endBonusTitle => 'End the bonus round?';
  @override
  String endBonusBody(String tier) =>
      'A bonus round is played only once. Your tier so far: $tier.';
  @override
  String get carryOn => 'Carry on';
  @override
  String get finish => 'Finish';
  @override
  String get bonusRulesTitle => 'Bonus · rules';
  @override
  List<String> bonusRules({required int minWordLength}) => [
    'Select letters that touch each other, one after another; diagonals '
        'are fine too.',
    'Confirm a word of at least $minWordLength letters with Submit.',
    'No new letters come in. The bonus round ends when no words are left.',
    'The Shuffle button rearranges the letters; it is free once. It is '
        'also offered when no words are left.',
    'You cannot lose and there is no timer. Your score decides your tier.',
    'You can end the round whenever you like with Finish. Each bonus round '
        'is played only once.',
  ];
  @override
  String get bonusFirstHint =>
      'Slide your finger across neighboring letters or tap them in order, '
      'then Submit.';
  @override
  String get noWordsLeft => 'No words left';
  @override
  String get noWordsLeftNote =>
      'Shuffling the letters brings new words. Or end the bonus round here.';
  @override
  String get mixAndCarryOn => 'Shuffle and carry on';
  @override
  String get free => 'free';
  @override
  String get watchAnAd => 'watch an ad';
  @override
  String get noAdTryAnyway => 'no ad · try anyway';
  @override
  String get endBonus => 'End the bonus round';
  @override
  String get bonusOver => 'Bonus round over';
  @override
  String get bonusRewardRule => 'Bronze or better earns a joker.';
  @override
  String get bonusRewardTaken =>
      'The reward of this bonus round was given before.';
  @override
  String get clear => 'Clear';
  @override
  String get pickLetters => 'Pick letters';
  @override
  String get submit => 'SUBMIT';
  @override
  String get notAWord => 'Not in the word list';

  @override
  String get totalWords => 'Total words';
  @override
  String get dailyStreak => 'Daily streak';
  @override
  String days(int count) => _count(count, 'day');
  @override
  String bestDays(int count) => 'Best: ${_count(count, 'day')}';
  @override
  String get longestWord => 'Longest word';
  @override
  String get noWordsYet => 'No words yet';
  @override
  String get levelsDone => 'Levels finished';
  @override
  String get totalStars => 'Total stars';
  @override
  String get longestChain => 'Longest chain';
  @override
  String wins(int count) => _count(count, 'win');
  @override
  String rivalsBeaten(int beaten, int of) => 'Rivals beaten: $beaten / $of';
  @override
  String get wordLengths => 'WORD LENGTHS';
  @override
  String get statsNote =>
      'These records are kept only on this device; they are not sent '
      'anywhere.';
  @override
  String lettersLong(String length) => '$length letters';

  @override
  String chain(int steps) => 'CHAIN x$steps';
  @override
  String streak(int words) => 'STREAK x$words';

  @override
  String get adLoading => 'Loading the ad…';
  @override
  String get trialAd => 'Ad (trial)';
  @override
  String get trialAdFails => 'Trial: this ad will fail to load.';
  @override
  String get trialAdBody =>
      'A real ad will play here. For now, wait a few seconds; your reward '
      'comes by itself. If you close this early, there is no reward.';
  @override
  String get closeAd => 'Close the ad';
  @override
  String get trialInterstitialBody =>
      'In the app a full-screen ad comes up here, between two games. When '
      'you close it, the game goes on where it was.';
  @override
  String get trackingTitle => 'About the ads';
  @override
  String get trackingBody =>
      'This game is free; ads pay for it.\n\n'
      'In a moment your iPhone will ask whether this app may track you '
      'across other companies\' apps and websites. If you allow it, you '
      'see ads that may interest you. If you do not, the number of ads '
      'stays the same; they are just not chosen for you.\n\n'
      'No feature of the game depends on this choice. You can change your '
      'mind later in the iPhone settings.';
}
