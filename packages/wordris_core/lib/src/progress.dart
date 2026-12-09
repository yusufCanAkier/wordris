import 'config.dart';
import 'days.dart' as days;
import 'modes/bonus_game.dart';

/// The best result at one level.
class LevelRecord {
  const LevelRecord({
    required this.stars,
    required this.bestMoves,
    required this.bestScore,
    required this.firstTry,
  });

  final int stars;
  final int bestMoves;
  final int bestScore;

  /// True when the level was passed at the first attempt without a
  /// "continue".
  final bool firstTry;
}

class BonusRecord {
  const BonusRecord(this.tier, this.score);

  final BonusTier tier;
  final int score;
}

class EndlessRecord {
  const EndlessRecord({
    required this.score,
    required this.stage,
    required this.words,
  });

  final int score;
  final int stage;
  final int words;
}

/// What completing a level opened.
class LevelOutcome {
  const LevelOutcome({
    required this.stars,
    required this.improved,
    this.openedLevel,
    this.openedBonus,
    this.openedEndless = false,
  });

  final int stars;

  /// True when this was the first completion or a better star count.
  final bool improved;

  /// The level this completion unlocked, if it was not open already.
  final int? openedLevel;

  /// The bonus round this completion unlocked.
  final int? openedBonus;
  final bool openedEndless;
}

/// The player's progress through the map: which levels are open, the best
/// result at each, the bonus rounds played, the endless mode's records.
///
/// The rules of what opens when live here; where the data is kept is up to
/// the implementation. Progress is shared by all game languages; only the
/// endless records are kept per language.
abstract class ProgressStore {
  /// The highest level that is open (1 at the start).
  int get nextLevel;

  /// Levels completed at least once.
  int get completedLevels;

  int get totalStars;

  LevelRecord? level(int id);

  bool isLevelOpen(int id);

  /// Starts an attempt at level [id] and returns its number, from 1.
  int startAttempt(int id);

  /// Books a lost attempt at level [id].
  void recordLoss(int id);

  /// Losses in a row at level [id] since it was last passed.
  int consecutiveLosses(int id);

  LevelOutcome completeLevel(
    int id, {
    required int stars,
    required int moves,
    required int score,
    bool continued = false,
  });

  bool get endlessUnlocked;

  /// Bonus rounds that exist so far: one per [GameConfig.bonusEvery]
  /// completed levels.
  bool isBonusOpen(int number);

  BonusRecord? bonus(int number);

  /// Books bonus round [number]; a round is played once.
  void recordBonus(int number, BonusTier tier, int score);

  EndlessRecord? endlessBest(String languageCode);

  /// Books an endless game; true when it set a new best score.
  bool recordEndless(String languageCode, EndlessRecord result);

  /// The one "continue" that is given without an ad.
  bool get freeContinueUsed;
  set freeContinueUsed(bool value);

  /// Rewarded ads shown today. The count starts over on a new calendar
  /// day; a clock set back does not start it over.
  int get rewardedAdsToday;

  void countRewardedAd();

  /// Whether the ad placements are on yet: not before
  /// [GameConfig.adsAfterLevel] is done, and not past the daily cap.
  bool get adsAllowed;

  /// Opens every level up to [level] without results, for links that jump
  /// into the map and for trying things out.
  void unlockThrough(int level);
}

/// The bonus round that follows level [levelId], or null.
int? bonusAfterLevel(int levelId) => levelId % GameConfig.bonusEvery == 0
    ? levelId ~/ GameConfig.bonusEvery
    : null;

/// The level whose completion opens bonus round [number].
int levelBeforeBonus(int number) => number * GameConfig.bonusEvery;

/// Progress kept in memory. [onChange] hears of every change, so that the
/// app can save it; [toJson] and [MemoryProgressStore.fromJson] carry it
/// across visits.
class MemoryProgressStore implements ProgressStore {
  MemoryProgressStore({int Function()? today}) : _today = today ?? days.today;

  final int Function() _today;
  final Map<int, LevelRecord> _levels = {};
  final Map<int, int> _attempts = {};
  final Map<int, int> _losses = {};
  final Map<int, BonusRecord> _bonus = {};
  final Map<String, EndlessRecord> _endless = {};
  int _nextLevel = 1;
  int _rewardedAds = 0;
  int? _adDay;
  bool _freeContinueUsed = false;

  void Function()? onChange;

  void _changed() => onChange?.call();

  @override
  bool get freeContinueUsed => _freeContinueUsed;

  @override
  set freeContinueUsed(bool value) {
    _freeContinueUsed = value;
    _changed();
  }

  @override
  int get nextLevel => _nextLevel;

  @override
  int get completedLevels => _nextLevel - 1;

  @override
  int get totalStars =>
      _levels.values.fold(0, (sum, record) => sum + record.stars);

  @override
  LevelRecord? level(int id) => _levels[id];

  /// Attempts started at level [id].
  int attempts(int id) => _attempts[id] ?? 0;

  @override
  bool isLevelOpen(int id) => id >= 1 && id <= _nextLevel;

  @override
  int startAttempt(int id) {
    final attempt = _attempts[id] = (_attempts[id] ?? 0) + 1;
    _changed();
    return attempt;
  }

  @override
  void recordLoss(int id) {
    _losses[id] = (_losses[id] ?? 0) + 1;
    _changed();
  }

  @override
  int consecutiveLosses(int id) => _losses[id] ?? 0;

  @override
  LevelOutcome completeLevel(
    int id, {
    required int stars,
    required int moves,
    required int score,
    bool continued = false,
  }) {
    final before = _levels[id];
    final firstTime = before == null;
    _levels[id] = LevelRecord(
      stars: firstTime || stars > before.stars ? stars : before.stars,
      bestMoves: firstTime || moves < before.bestMoves
          ? moves
          : before.bestMoves,
      bestScore: firstTime || score > before.bestScore
          ? score
          : before.bestScore,
      firstTry: firstTime
          ? (_attempts[id] ?? 1) <= 1 && !continued
          : before.firstTry,
    );
    _losses.remove(id);

    final opens = id + 1 > _nextLevel;
    if (opens) _nextLevel = id + 1;
    _changed();
    return LevelOutcome(
      stars: stars,
      improved: firstTime || stars > before.stars,
      openedLevel: opens ? id + 1 : null,
      openedBonus: opens ? bonusAfterLevel(id) : null,
      openedEndless: opens && id == GameConfig.endlessUnlockLevel,
    );
  }

  @override
  bool get endlessUnlocked => completedLevels >= GameConfig.endlessUnlockLevel;

  @override
  bool isBonusOpen(int number) =>
      number >= 1 && completedLevels >= levelBeforeBonus(number);

  @override
  BonusRecord? bonus(int number) => _bonus[number];

  @override
  void recordBonus(int number, BonusTier tier, int score) {
    _bonus.putIfAbsent(number, () => BonusRecord(tier, score));
    _changed();
  }

  @override
  EndlessRecord? endlessBest(String languageCode) => _endless[languageCode];

  @override
  bool recordEndless(String languageCode, EndlessRecord result) {
    final best = _endless[languageCode];
    if (best != null && best.score >= result.score) return false;
    _endless[languageCode] = result;
    _changed();
    return true;
  }

  void _rollAdDay() {
    final today = _today();
    if (_adDay != null && today <= _adDay!) return;
    _adDay = today;
    if (_rewardedAds == 0) return;
    _rewardedAds = 0;
    _changed();
  }

  @override
  int get rewardedAdsToday {
    _rollAdDay();
    return _rewardedAds;
  }

  @override
  void countRewardedAd() {
    _rollAdDay();
    _rewardedAds++;
    _changed();
  }

  @override
  bool get adsAllowed =>
      completedLevels >= GameConfig.adsAfterLevel &&
      rewardedAdsToday < GameConfig.dailyRewardedAds;

  @override
  void unlockThrough(int level) {
    if (level <= _nextLevel) return;
    _nextLevel = level;
    _changed();
  }

  // ---- Saving ------------------------------------------------------------

  Map<String, Object?> toJson() => {
    'nextLevel': _nextLevel,
    'levels': {
      for (final MapEntry(key: id, value: record) in _levels.entries)
        '$id': {
          'stars': record.stars,
          'bestMoves': record.bestMoves,
          'bestScore': record.bestScore,
          'firstTry': record.firstTry,
        },
    },
    'attempts': {
      for (final MapEntry(key: id, value: count) in _attempts.entries)
        '$id': count,
    },
    'losses': {
      for (final MapEntry(key: id, value: count) in _losses.entries)
        '$id': count,
    },
    'bonus': {
      for (final MapEntry(key: number, value: record) in _bonus.entries)
        '$number': {'tier': record.tier.index, 'score': record.score},
    },
    'endlessUnlocked': endlessUnlocked,
    'endless': {
      for (final MapEntry(key: language, value: record) in _endless.entries)
        language: {
          'score': record.score,
          'stage': record.stage,
          'words': record.words,
        },
    },
    'freeContinueUsed': _freeContinueUsed,
    'ads': {'day': _adDay, 'rewarded': _rewardedAds},
  };

  /// Reads what [toJson] wrote. Fields that are missing start from zero;
  /// fields of the wrong type throw.
  factory MemoryProgressStore.fromJson(
    Map<String, Object?> json, {
    int Function()? today,
  }) {
    final store = MemoryProgressStore(today: today);
    Map<int, T> byNumber<T>(String field, T Function(Object? value) read) => {
      for (final MapEntry(:key, :value)
          in ((json[field] as Map?) ?? const {}).entries)
        int.parse(key as String): read(value),
    };

    store._nextLevel = ((json['nextLevel'] as int?) ?? 1).clamp(1, 1 << 30);
    store._levels.addAll(
      byNumber('levels', (value) {
        final record = value! as Map;
        return LevelRecord(
          stars: (record['stars'] as int).clamp(1, 3),
          bestMoves: record['bestMoves'] as int,
          bestScore: record['bestScore'] as int,
          firstTry: (record['firstTry'] as bool?) ?? false,
        );
      }),
    );
    store._attempts.addAll(byNumber('attempts', (value) => value! as int));
    store._losses.addAll(byNumber('losses', (value) => value! as int));
    store._bonus.addAll(
      byNumber('bonus', (value) {
        final record = value! as Map;
        return BonusRecord(
          BonusTier.values[record['tier'] as int],
          record['score'] as int,
        );
      }),
    );
    for (final MapEntry(:key, :value)
        in ((json['endless'] as Map?) ?? const {}).entries) {
      final record = value as Map;
      store._endless[key as String] = EndlessRecord(
        score: record['score'] as int,
        stage: record['stage'] as int,
        words: record['words'] as int,
      );
    }
    store._freeContinueUsed = (json['freeContinueUsed'] as bool?) ?? false;
    final ads = (json['ads'] as Map?) ?? const {};
    store
      .._adDay = ads['day'] as int?
      .._rewardedAds = (ads['rewarded'] as int?) ?? 0;
    return store;
  }
}
