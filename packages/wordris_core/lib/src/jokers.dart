import 'config.dart';
import 'days.dart';
import 'modes/bonus_game.dart';

/// The three jokers. Their order is the order in which a joker that does
/// not fit its own stock is handed to another one.
enum JokerKind {
  /// Points out a move that makes a word.
  hint,

  /// Takes one letter off the board.
  eraser,

  /// A letter that stands for any letter.
  wild,
}

/// Where a joker came from.
enum JokerSource {
  /// The gift of the level that teaches the joker.
  lesson,
  bonus,
  threeStars,
  streak,
  longWord,
  dailyGift,
  ad,
}

/// A joker that was earned, and what became of it.
class JokerGrant {
  const JokerGrant(this.earned, this.given, this.source);

  /// The kind that was earned.
  final JokerKind earned;

  /// The kind that went into the stock: [earned], another kind when that
  /// stock was full, or null when every stock was full and the joker was
  /// lost.
  final JokerKind? given;

  final JokerSource source;

  bool get lost => given == null;
}

/// What a day's gift was.
class DailyGift {
  const DailyGift(this.cycleDay, this.grants);

  /// The day of the gift cycle, from 1.
  final int cycleDay;
  final List<JokerGrant> grants;
}

/// The player's jokers: how many of each are in stock, and the counters
/// and limits by which more are earned.
///
/// Days are whole numbers that grow by one per calendar day (see
/// [dayNumber]); the caller says what day it is. [onChange] hears of every
/// change, so that the app can save it.
class JokerInventory {
  JokerInventory();

  void Function()? onChange;

  void _changed() => onChange?.call();

  final Map<JokerKind, int> _stock = {};
  final Set<JokerKind> _lessonGifts = {};
  final Set<int> _threeStarLevels = {};
  final Set<int> _bonusRewards = {};
  int _threeStars = 0;
  int _streak = 0;
  int _longWords = 0;

  int? _giftDay;
  int _giftCycleDay = 0;

  int? _adDay;
  int _adJokers = 0;
  int _adWilds = 0;

  /// The number of the calendar day [date] falls on, in its own time zone.
  static int dayNumber(DateTime date) => calendarDay(date);

  int stock(JokerKind kind) => _stock[kind] ?? 0;

  bool isFull(JokerKind kind) => stock(kind) >= GameConfig.jokerStockLimit;

  /// Puts an earned joker in stock. A joker whose own stock is full goes to
  /// the first kind that has room; when none has, it is lost.
  JokerGrant grant(JokerKind kind, JokerSource source) {
    JokerKind? given;
    if (!isFull(kind)) {
      given = kind;
    } else {
      for (final other in JokerKind.values) {
        if (!isFull(other)) {
          given = other;
          break;
        }
      }
    }
    if (given != null) _stock[given] = stock(given) + 1;
    _changed();
    return JokerGrant(kind, given, source);
  }

  /// Takes a joker out of stock to use it; false when there is none.
  bool spend(JokerKind kind) {
    if (stock(kind) == 0) return false;
    _stock[kind] = stock(kind) - 1;
    _changed();
    return true;
  }

  /// Sets every stock to [count], for trying things out.
  void fill(int count) {
    for (final kind in JokerKind.values) {
      _stock[kind] = count.clamp(0, GameConfig.jokerStockLimit);
    }
    _changed();
  }

  // ---- Earning -----------------------------------------------------------

  /// Levels finished with three stars since the last hint they earned.
  int get threeStarCount => _threeStars;

  /// New levels passed at the first attempt in a row since the last eraser
  /// they earned.
  int get streakCount => _streak;

  /// Long words made since the last wild letter they earned.
  int get longWordCount => _longWords;

  /// The gift of the level that teaches [kind]: one joker, once.
  JokerGrant? giveLessonGift(JokerKind kind) {
    if (!_lessonGifts.add(kind)) return null;
    return grant(kind, JokerSource.lesson);
  }

  /// Books a level that was won and returns the jokers that earned.
  ///
  /// [firstCompletion] says the level had not been passed before;
  /// [firstTry] that this was the first attempt at it and no "continue"
  /// was used. An attempt in which a joker was used moves no counter.
  List<JokerGrant> levelWon(
    int level, {
    required int stars,
    required bool firstCompletion,
    required bool firstTry,
    required bool usedJoker,
  }) {
    final grants = <JokerGrant>[];
    if (stars >= 3 && !usedJoker && _threeStarLevels.add(level)) {
      _threeStars++;
      if (_threeStars >= GameConfig.threeStarsPerJoker) {
        _threeStars = 0;
        grants.add(grant(JokerKind.hint, JokerSource.threeStars));
      }
    }
    if (firstCompletion) {
      if (!firstTry) {
        _streak = 0;
      } else if (!usedJoker) {
        _streak++;
        if (_streak >= GameConfig.streakPerJoker) {
          _streak = 0;
          grants.add(grant(JokerKind.eraser, JokerSource.streak));
        }
      }
    }
    _changed();
    return grants;
  }

  /// Books a lost attempt. Losing a level that has not been passed yet
  /// ends the streak; levels played again do not count either way.
  void levelLost({required bool alreadyPassed}) {
    if (!alreadyPassed) _streak = 0;
    _changed();
  }

  /// Books the long word of a level attempt or an endless game: one per
  /// game counts, and the game says whether it earned it
  /// ([GameSession.earnedLongWord]).
  JokerGrant? longWordMade() {
    _longWords++;
    _changed();
    if (_longWords < GameConfig.longWordsPerJoker) return null;
    _longWords = 0;
    return grant(JokerKind.wild, JokerSource.longWord);
  }

  /// The joker a bonus round's tier is worth, or null.
  static JokerKind? bonusReward(BonusTier tier) => switch (tier) {
    BonusTier.none => null,
    BonusTier.bronze => JokerKind.hint,
    BonusTier.silver => JokerKind.eraser,
    BonusTier.gold => JokerKind.wild,
  };

  /// Hands out the reward of bonus round [number], once.
  JokerGrant? bonusPlayed(int number, BonusTier tier) {
    final reward = bonusReward(tier);
    if (reward == null || !_bonusRewards.add(number)) return null;
    return grant(reward, JokerSource.bonus);
  }

  // ---- Daily gift --------------------------------------------------------

  /// The day of the gift cycle the last gift was for; 0 before the first.
  int get giftCycleDay => _giftCycleDay;

  /// True when [today]'s gift has not been taken. A day before the last
  /// gift's (a clock set back) is not a new day.
  bool giftWaits(int today) => _giftDay == null || today > _giftDay!;

  /// What the gift of cycle day [cycleDay] holds.
  static List<JokerKind> giftFor(int cycleDay) {
    if (cycleDay >= GameConfig.giftCycleDays) {
      return const [JokerKind.wild, JokerKind.hint];
    }
    return [cycleDay.isOdd ? JokerKind.hint : JokerKind.eraser];
  }

  /// Takes [today]'s gift; null when it has been taken. The cycle moves on
  /// when yesterday's gift was taken too and starts over otherwise.
  DailyGift? claimDailyGift(int today) {
    if (!giftWaits(today)) return null;
    final inARow = _giftDay != null && today == _giftDay! + 1;
    _giftCycleDay = inARow ? _giftCycleDay % GameConfig.giftCycleDays + 1 : 1;
    _giftDay = today;
    _changed();
    return DailyGift(_giftCycleDay, [
      for (final kind in giftFor(_giftCycleDay))
        grant(kind, JokerSource.dailyGift),
    ]);
  }

  // ---- Ads ---------------------------------------------------------------

  void _rollAdDay(int today) {
    if (_adDay != null && today <= _adDay!) return;
    _adDay = today;
    _adJokers = 0;
    _adWilds = 0;
    _changed();
  }

  /// Jokers an ad has paid for today.
  int adJokersOn(int today) {
    _rollAdDay(today);
    return _adJokers;
  }

  /// True when an ad may pay for a [kind] joker: only while its stock is
  /// empty, and within the day's limits.
  bool adCanPayFor(JokerKind kind, int today) {
    _rollAdDay(today);
    if (stock(kind) > 0) return false;
    if (_adJokers >= GameConfig.dailyJokerAds) return false;
    return kind != JokerKind.wild || _adWilds < GameConfig.dailyWildAds;
  }

  /// Books a watched ad and hands out its joker; null when
  /// [adCanPayFor] says no.
  JokerGrant? adWatchedFor(JokerKind kind, int today) {
    if (!adCanPayFor(kind, today)) return null;
    _adJokers++;
    if (kind == JokerKind.wild) _adWilds++;
    return grant(kind, JokerSource.ad);
  }

  // ---- Saving ------------------------------------------------------------

  Map<String, Object?> toJson() => {
    'stock': {for (final kind in JokerKind.values) kind.name: stock(kind)},
    'lessonGifts': [for (final kind in _lessonGifts) kind.name],
    'threeStarLevels': _threeStarLevels.toList()..sort(),
    'bonusRewards': _bonusRewards.toList()..sort(),
    'threeStarCount': _threeStars,
    'winStreak': _streak,
    'longWordCount': _longWords,
    'gift': {'lastDay': _giftDay, 'cycleDay': _giftCycleDay},
    'ads': {'day': _adDay, 'jokers': _adJokers, 'wilds': _adWilds},
  };

  /// Reads what [toJson] wrote. Fields that are missing start from zero;
  /// fields of the wrong type throw.
  factory JokerInventory.fromJson(Map<String, Object?> json) {
    final inventory = JokerInventory();
    final stock = (json['stock'] as Map?) ?? const {};
    for (final kind in JokerKind.values) {
      final count = (stock[kind.name] as int?) ?? 0;
      inventory._stock[kind] = count.clamp(0, GameConfig.jokerStockLimit);
    }
    for (final name in (json['lessonGifts'] as List?) ?? const []) {
      final kind = JokerKind.values.asNameMap()[name as String];
      if (kind != null) inventory._lessonGifts.add(kind);
    }
    inventory._threeStarLevels.addAll(
      ((json['threeStarLevels'] as List?) ?? const []).cast<int>(),
    );
    inventory._bonusRewards.addAll(
      ((json['bonusRewards'] as List?) ?? const []).cast<int>(),
    );
    inventory
      .._threeStars = (json['threeStarCount'] as int?) ?? 0
      .._streak = (json['winStreak'] as int?) ?? 0
      .._longWords = (json['longWordCount'] as int?) ?? 0;
    final gift = (json['gift'] as Map?) ?? const {};
    inventory
      .._giftDay = gift['lastDay'] as int?
      .._giftCycleDay = (gift['cycleDay'] as int?) ?? 0;
    final ads = (json['ads'] as Map?) ?? const {};
    inventory
      .._adDay = ads['day'] as int?
      .._adJokers = (ads['jokers'] as int?) ?? 0
      .._adWilds = (ads['wilds'] as int?) ?? 0;
    return inventory;
  }
}
