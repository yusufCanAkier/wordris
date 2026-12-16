import 'dart:ui' show Locale;

import 'package:wordris_core/wordris_core.dart';

import 'endless_texts.dart';
import 'texts_en.dart';
import 'texts_tr.dart';

/// The languages the game speaks to the player in. This is not the language
/// of the words on the board (`Language`), which the player chooses.
enum UiLanguage {
  turkish('tr'),
  english('en');

  const UiLanguage(this.code);

  /// ISO 639-1 code; also the value of the `arayuz` URL parameter.
  final String code;

  static UiLanguage? byCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }

  /// Turkish on a device set to Turkish, English on any other. A device
  /// that has not said yet what it is set to gets Turkish, as before there
  /// was a choice.
  static UiLanguage forLocale(Locale locale) =>
      switch (locale.languageCode.toLowerCase()) {
        'tr' || 'und' || '' => turkish,
        _ => english,
      };

  /// The word language a player who has not chosen one starts with.
  Language get wordLanguage => switch (this) {
    turkish => Language.turkish,
    english => Language.english,
  };
}

Texts _texts = const TurkishTexts();

/// What the game says, in the language in use.
Texts get texts => _texts;

/// Makes the game speak [language] from the next build on.
void useUiLanguage(UiLanguage language) {
  _texts = switch (language) {
    UiLanguage.turkish => const TurkishTexts(),
    UiLanguage.english => const EnglishTexts(),
  };
}

/// One rival of the duel mode as the player reads of it.
typedef RivalText = ({String name, String about});

/// Everything the player reads. One implementation per [UiLanguage]; a
/// text added here has to be written in each of them, or the build fails.
///
/// The rules of wording hold in every language: letters are placed, words
/// are built, count and leave the board (`test/wording_test.dart`).
abstract interface class Texts {
  UiLanguage get language;

  /// The texts of the endless mode, which this build may not have.
  EndlessTexts get endless;

  // Shared by several screens.
  String get ok;
  String get cancel;
  String get continueOn;
  String get skip;
  String get start;
  String get close;
  String get back;
  String get backToHome;
  String get rules;
  String get loading;
  String get map;
  String get backToMap;
  String get play;
  String get playAgain;
  String get scoreLabel;
  String get movesLabel;
  String get wordsLabel;
  String get gameOver;
  String get leftToRight;
  String get topToBottom;
  String get anyDirection;
  String minLetters(int count);
  String get pickAndPlace;
  String get eraserPick;
  String get adFailed;
  String wordCount(int count);
  String moveCount(int count);
  String pointCount(int points);
  String letterCount(int count);
  String longestIs(String word);
  String bestChainIs(int chain);
  String get keepPlaying;
  String get keepPlayingForAd;
  String get usesSpent;
  String get noAd;

  // The home screen.
  String get homeTagline;
  String get duelTitle;
  String get duelFirstDetail;
  String nextRival(String name);
  String get levelsTitle;
  String level(int id);
  String resumeLevel(int id);
  String get mapFresh;
  String mapSummary(int levels, int stars);
  String get wordLanguage;
  String get sound;
  String get vibration;
  String get on;
  String get off;
  String get noVibration;
  String get statsTitle;
  String get howToPlay;
  String get resetProgress;
  String get adPrivacyOptions;
  String get savedInBrowser;
  String get savedOnDevice;
  String get privacyPolicy;
  String get licensesTitle;
  String version(String label);
  String get resetTitle;
  String get resetBody;
  String get resetConfirm;
  String get resetDone;
  String pageNotOpened(Uri address);
  String dailyGift(int day, List<JokerKind> given);

  // Jokers.
  String jokerName(JokerKind kind);
  String jokerTitle(JokerKind kind);
  String grant(JokerSource source, JokerKind earned, JokerKind? given);
  String get jokerStockFull;
  String get eraseRefused;
  String jokerAdded(JokerKind kind);
  String get noWordNow;
  String get jokers;
  String get closeJokers;
  String jokersLeftTooltip(int left);
  String get takeBack;
  String get forAnAd;
  String jokerInStock(JokerKind kind, int count);
  String jokerForAnAd(JokerKind kind);
  String jokerNoAd(JokerKind kind);
  String jokerNone(JokerKind kind);
  String jokerUsesLeft(int left);
  String get jokerUsesOver;
  String jokerCounters({
    required int threeStars,
    required int threeStarsFor,
    required int streak,
    required int streakFor,
    required int longWords,
    required int longWordsFor,
  });
  String get shelfForAnAd;
  String shelfInStock(int count);
  String shelfAdTooltip(JokerKind kind);

  // The Mixer.
  String get mixer;
  String get mixerDoneToday;
  String get mixerFreeTooltip;
  String get mixerAdTooltip;
  String get mixerNoAdTooltip;
  String get mixerDoneTodayTooltip;
  String get mixerSpentTooltip;
  String get mixNoEffect;

  // A level.
  String levelRulesTitle(int id);
  List<String> levelRules({
    required int minWordLength,
    required int jokersPerGame,
    required bool obstacles,
  });
  String get goalScore;
  String get goalWords;
  String goalLongWords(int minLength);
  String get goalObstacles;
  String goalScoreSentence(int points);
  String goalWordsSentence(int count);
  String goalLongWordsSentence(int count, int minLength);
  String get goalObstaclesSentence;
  String kindLabel(LevelKind kind);
  String levelHeader(LevelKind kind);
  String get startOver;
  String finishedIn(int moves);
  String get noMoveLimit;
  String movesLeftFor(int stars, int moves);
  String get guidePickWild;
  String guidePickLetter(String letter);
  String get guidePickColumn;
  String get firstMoveHint;
  String lessonGift(JokerKind kind);
  String levelDone(int id);
  String get continueUsed;
  String get bonusOpened;
  String get nextLevel;
  String get replay;
  String get boardFull;
  String get keepPlayingFree;
  String get startOverDetail;

  // What the levels that introduce something say about it; the keys are the
  // levels' `script` names.
  Map<String, List<String>> get lessonsAfterMove;
  Map<JokerKind, String> get lessonsBeforeJoker;
  Map<JokerKind, String> get lessonsAfterJoker;
  String get lessonBeforeMix;
  String get lessonAfterMix;
  Map<String, String> get lessonIntros;

  // The duel.
  String get duelLobbyIntro;
  String rivalLocked(String name);
  String get twoPlayersTitle;
  String get twoPlayersAbout;

  /// Weakest first; as many as `GameConfig.duelRivals`.
  List<RivalText> get rivals;
  List<String> duelIntro(int turnsPerSide);
  String get blue;
  String get orange;
  String get you;
  String round(int round, int of);
  String get bluesTurn;
  String get orangesTurn;
  String get yourTurn;
  String isPlaying(String name);
  String get leave;
  String get backToRivals;
  String get duelRulesTitle;
  List<String> duelRules({
    required int minWordLength,
    required int turnsPerSide,
  });
  String get draw;
  String sideWon(String name);
  String get youWon;
  String rivalWon(String name);
  String youBuilt(int words);
  String rivalOpened(String name);
  String get rematch;
  String get rivalsTitle;
  String movesUnit(int count);

  // The map.
  String finishFirst(int level);
  String bonusPlayed(String tier);
  String opensAfter(int level);
  String levelTooltip(int id, {required bool open});
  String bonusTooltip(int number, {required bool open});
  String get bonus;
  String obstacles(int count, TileKind kind);
  String wordsAtLeast(int letters);
  String starMoves({required int three, required int two, int? best});

  // A bonus round.
  String tierName(BonusTier tier);
  String get tierLabel;
  String get endBonusTitle;
  String endBonusBody(String tier);
  String get carryOn;
  String get finish;
  String get bonusRulesTitle;
  List<String> bonusRules({required int minWordLength});
  String get bonusFirstHint;
  String get noWordsLeft;
  String get noWordsLeftNote;
  String get mixAndCarryOn;
  String get free;
  String get watchAnAd;
  String get noAdTryAnyway;
  String get endBonus;
  String get bonusOver;
  String get bonusRewardRule;
  String get bonusRewardTaken;
  String get clear;
  String get pickLetters;
  String get submit;
  String get notAWord;

  // The statistics.
  String get totalWords;
  String get dailyStreak;
  String days(int count);
  String bestDays(int count);
  String get longestWord;
  String get noWordsYet;
  String get levelsDone;
  String get totalStars;
  String get longestChain;
  String wins(int count);
  String rivalsBeaten(int beaten, int of);
  String get wordLengths;
  String get statsNote;
  String lettersLong(String length);

  // On the board.
  String chain(int steps);
  String streak(int words);

  // Ads.
  String get adLoading;
  String get trialAd;
  String get trialAdFails;
  String get trialAdBody;
  String get closeAd;
  String get trialInterstitialBody;
  String get trackingTitle;
  String get trackingBody;
}
