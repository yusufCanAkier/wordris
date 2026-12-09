import 'package:wordris_core/wordris_core.dart';

import '../dictionary_repository.dart';
import '../feedback/game_feedback.dart';
import 'analytics.dart';
import 'level_repository.dart';
import 'rewarded_ads.dart';

/// Everything the screens share: the word lists, the levels, the player's
/// progress, and the things that stand in for services still to come.
class AppServices {
  AppServices({
    required this.feedback,
    DictionaryRepository? dictionaries,
    LevelRepository? levels,
    ProgressStore? progress,
    RewardedAds? ads,
    Analytics? analytics,
    JokerInventory? jokers,
    DateTime Function()? clock,
  }) : dictionaries = dictionaries ?? DictionaryRepository(),
       levels = levels ?? LevelRepository(),
       progress = progress ?? MemoryProgressStore(),
       ads = ads ?? FakeRewardedAds(),
       analytics = analytics ?? DebugAnalytics(),
       jokers = jokers ?? JokerInventory(),
       clock = clock ?? DateTime.now;

  final GameFeedback feedback;
  final DictionaryRepository dictionaries;
  final LevelRepository levels;

  /// Kept in memory for now: it lasts until the page is closed.
  final ProgressStore progress;
  final RewardedAds ads;
  final Analytics analytics;

  /// The player's jokers. Kept in memory for now, like the progress.
  final JokerInventory jokers;

  /// What time it is; the daily gift and the daily limits go by its day.
  final DateTime Function() clock;

  /// The number of today's calendar day.
  int get today => JokerInventory.dayNumber(clock());

  /// The jokers whose lesson has been played through.
  final Set<JokerKind> jokerLessonsDone = {};

  /// True once the endless mode's first-visit walk-through has been shown.
  bool endlessIntroSeen = false;
}
