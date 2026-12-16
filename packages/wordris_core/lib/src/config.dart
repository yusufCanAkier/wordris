import 'duel_rival.dart';

/// The tunable numbers of the game design in one place. They are constants
/// for now; a remote configuration can replace them later without the rules
/// having to change.
abstract final class GameConfig {
  // ---- Levels ------------------------------------------------------------

  /// Levels with their own data file. Later levels reuse the data of
  /// [repeatFrom]..[lastAuthoredLevel] with new seeds.
  static const lastAuthoredLevel = 300;
  static const repeatFrom = 201;

  /// Levels tuned by hand; the rest come from the generator.
  static const handTunedLevels = 60;

  /// The first levels cannot be lost: a full board loses its top row.
  static const unlosableLevels = 3;

  /// Levels are hard because the board is full, so a filling board does not
  /// raise the chance of a helpful letter there.
  static const levelCrowdedAssist = 0.0;

  /// Extra assist after repeated losses on one level: nothing for the first
  /// loss, then [ddaStep] per loss up to [ddaMax].
  static const ddaStep = 0.05;
  static const ddaMax = 0.15;

  /// Added to every level's assist, per language, to even out how hard the
  /// same level is in different languages.
  static const assistDelta = {'tr': 0.0, 'en': -0.10};

  /// Score goals are multiplied by this per language (points per word
  /// differ between languages).
  static const scoreGoalFactor = {'tr': 1.0, 'en': 0.93};

  /// A "continue" removes this many free letters from the top of every
  /// column.
  static const continueTilesPerColumn = 2;

  /// The most stars an attempt that used "continue" can earn.
  static const maxStarsAfterContinue = 2;

  /// Star thresholds are percentiles of the casual bot's move counts in the
  /// games it won.
  static const threeStarPercentile = 0.35;
  static const twoStarPercentile = 0.75;
  static const minStarGap = 2;

  /// Guidance: seconds without a move before a move is pointed out.
  static const fullGuideIdleSeconds = 6.0;
  static const idleGuideSeconds = 15.0;
  static const idleGuideLimit = 2;

  static double ddaFor(int consecutiveLosses) {
    if (consecutiveLosses < 2) return 0;
    final extra = ddaStep * (consecutiveLosses - 1);
    return extra > ddaMax ? ddaMax : extra;
  }

  // ---- Map ---------------------------------------------------------------

  /// A bonus round opens after every this many levels.
  static const bonusEvery = 5;

  /// Completing this level opens the endless mode.
  static const endlessUnlockLevel = 10;

  // ---- Bonus round -------------------------------------------------------

  /// A bonus board is redrawn until it holds this many different words, and
  /// this many of at least [bonusLongWordLength] letters.
  static const bonusMinWords = 25;
  static const bonusMinLongWords = 3;
  static const bonusLongWordLength = 5;

  /// Raw score needed for bronze, silver and gold, per language: 0.65 and
  /// 1.2 times the median of a player who picks words at random and 0.8
  /// times that of one who always picks the longest; both take the free
  /// mix when the words run out (tool/sim, --bonus).
  static const bonusThresholds = {
    'tr': [65, 115, 190],
    'en': [60, 110, 180],
  };

  // ---- Endless mode ------------------------------------------------------

  /// Milliseconds per row at stage 1, the fastest it gets, and the step per
  /// stage; a stage lasts [endlessWordsPerStage] cleared words.
  static const endlessStartFallMs = 650;
  static const endlessMinFallMs = 350;
  static const endlessFallStepMs = 25;
  static const endlessWordsPerStage = 5;

  /// While any column is within [endlessDangerRows] cells of the top, the
  /// fall takes [endlessDangerSlowdown] times as long.
  static const endlessDangerRows = 2;
  static const endlessDangerSlowdown = 1.25;

  /// Word scores are multiplied by 1 + [endlessStageBonus] per stage after
  /// the first, up to [endlessMaxMultiplier].
  static const endlessStageBonus = 0.1;
  static const endlessMaxMultiplier = 2.0;

  /// Assist starts here, drops by [endlessAssistStep] per stage and stops
  /// at [endlessMinAssist].
  static const endlessStartAssist = 0.30;
  static const endlessAssistStep = 0.02;
  static const endlessMinAssist = 0.10;

  /// Seconds counted down before the letters fall again after a
  /// "continue".
  static const endlessResumeCountdown = 3;

  // ---- Duel --------------------------------------------------------------

  /// Letters each side puts on the board in one game.
  static const duelTurnsPerSide = 14;

  /// Rows of letters on the board when a game starts; none of them makes a
  /// word as it stands.
  static const duelStartRows = 1;

  /// Chance of a letter that completes a word while the shared tray holds
  /// none. Such a letter goes to the side that moves next, so a word left
  /// one letter short is a risk worth weighing.
  static const duelAssist = 0.5;

  /// The rivals, weakest first; beating one opens the next. The numbers
  /// are measured with `dart run tool/sim/duel_stats.dart`
  /// (docs/kapisma.md).
  static const duelRivals = [
    RivalSkill(notice: 0.3, care: 0),
    RivalSkill(notice: 0.45, care: 0.15),
    RivalSkill(notice: 0.6, care: 0.3),
    RivalSkill(notice: 0.75, care: 0.5),
    RivalSkill(notice: 0.9, care: 0.75),
  ];

  /// Seconds a rival takes before it picks a letter, and before it lets
  /// the letter go.
  static const duelRivalThinkSeconds = 0.7;
  static const duelRivalHoldSeconds = 0.45;

  // ---- Mixer -------------------------------------------------------------

  /// Mixes per attempt (and per endless game or bonus round): the free
  /// ones, then the ones an ad pays for. English gets one ad mix fewer: a
  /// mix helps far more there (docs/bolum-dengesi.md).
  static const freeMixes = 1;
  static const adMixes = {'tr': 2, 'en': 1};
  static const defaultAdMixes = 2;

  static int adMixesFor(String languageCode) =>
      adMixes[languageCode] ?? defaultAdMixes;

  /// A board with fewer free letters than this is not mixed.
  static const mixMinTiles = 4;

  /// Shuffles tried at most.
  static const mixTries = 200;

  /// How many acceptable shuffles are compared; the mix takes the one that
  /// leaves most words to make, so fewer of them make a weaker Mixer. Per
  /// language: a shuffled English board opens words far more readily than
  /// a Turkish one.
  static const mixCandidates = {'tr': 8, 'en': 2};
  static const defaultMixCandidates = 8;

  static int mixCandidatesFor(String languageCode) =>
      mixCandidates[languageCode] ?? defaultMixCandidates;

  /// A shuffle counts only if at least one free letter in this many has
  /// changed.
  static const mixMinChangedShare = 3;

  /// Letter swaps the repair of a shuffle may take.
  static const mixRepairSwaps = 100;

  /// Bonus round: words counted when a mixed board is rated.
  static const mixPathWords = 10;

  /// Seconds the letters take to change places.
  static const mixSeconds = 0.6;

  /// Seconds the endless mode waits after a mix before letters fall again.
  static const endlessMixResumeSeconds = 1.0;

  // ---- Jokers ------------------------------------------------------------

  /// The most of one kind of joker a player can hold.
  static const jokerStockLimit = 3;

  /// Jokers used per level attempt and per endless game, all kinds
  /// together.
  static const jokersPerGame = 2;

  /// Of those, wild letters: one at most, as two of them made a level far
  /// too easy (docs/bolum-dengesi.md).
  static const wildsPerGame = 1;

  /// Wild letters one word may hold.
  static const maxWildsPerWord = 2;

  /// Seconds a hint stays up, and seconds the endless mode holds the
  /// falling letter for it.
  static const hintSeconds = 6.0;
  static const endlessHintHoldSeconds = 2.0;

  /// Earning: levels finished with three stars for a hint, new levels
  /// passed at the first attempt in a row for an eraser, long words for a
  /// wild letter; a long word has [jokerLongWordLength] letters or more.
  static const threeStarsPerJoker = 5;
  static const streakPerJoker = 5;
  static const longWordsPerJoker = 3;
  static const jokerLongWordLength = 5;

  /// The daily gift comes in a cycle of this many days.
  static const giftCycleDays = 7;

  /// Jokers an ad can pay for per day, and how many of them wild letters.
  static const dailyJokerAds = 3;
  static const dailyWildAds = 1;

  // ---- Rewarded ads ------------------------------------------------------

  /// No ad placement shows before this level has been completed.
  static const adsAfterLevel = 5;

  /// Rewarded ads per calendar day, all placements together.
  static const dailyRewardedAds = 10;

  /// "Continue" uses per attempt (and per endless game).
  static const continuesPerAttempt = 1;

  // ---- Ads between games -------------------------------------------------

  /// No ad comes between two games before the app has been open this long,
  /// nor before [adsAfterLevel].
  static const interstitialFirstAfter = Duration(minutes: 4);

  /// The least time between two ads that come between games; a rewarded ad
  /// that was watched starts this wait anew.
  static const interstitialGap = Duration(seconds: 90);
}
