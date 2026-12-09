import 'dart:convert';

import 'days.dart' as days;
import 'jokers.dart';
import 'progress.dart';

/// The player's own records: words made, the longest of them, the days
/// played in a row. Nothing here leaves the device.
class PlayerStats {
  PlayerStats();

  /// Word lengths are counted up to this; longer words count with it.
  static const longestCountedLength = 7;

  int _totalWords = 0;
  final Map<int, int> _wordsByLength = {};
  String? _longestWord;
  String? _longestWordLanguage;
  int _streak = 0;
  int _bestStreak = 0;
  int? _lastDay;
  int _bestChain = 0;
  int _endlessGames = 0;

  void Function()? onChange;

  void _changed() => onChange?.call();

  /// Words cleared in every mode.
  int get totalWords => _totalWords;

  /// Words cleared by length, 3 to [longestCountedLength] (and longer).
  int wordsOfLength(int length) => _wordsByLength[length] ?? 0;

  /// The longest word cleared; the first one made keeps a tie.
  String? get longestWord => _longestWord;

  /// The language code of [longestWord].
  String? get longestWordLanguage => _longestWordLanguage;

  int get bestChain => _bestChain;

  int get endlessGames => _endlessGames;

  int get bestStreak => _bestStreak;

  /// Days in a row, up to [today], on which a level or an endless game was
  /// finished. A day missed ends the streak.
  int streakOn(int today) {
    final last = _lastDay;
    if (last == null || today > last + 1) return 0;
    return _streak;
  }

  /// Books [words]. A word [isHidden] says must not be displayed is
  /// counted but never kept as the longest word.
  void wordsMade(
    Iterable<String> words,
    String languageCode, {
    bool Function(String word)? isHidden,
  }) {
    var changed = false;
    for (final word in words) {
      final length = word.runes.length;
      _totalWords++;
      final bucket = length.clamp(3, longestCountedLength);
      _wordsByLength[bucket] = wordsOfLength(bucket) + 1;
      final shown = isHidden == null || !isHidden(word);
      if (shown && length > (_longestWord?.runes.length ?? 0)) {
        _longestWord = word;
        _longestWordLanguage = languageCode;
      }
      changed = true;
    }
    if (changed) _changed();
  }

  void chainMade(int chains) {
    if (chains <= _bestChain) return;
    _bestChain = chains;
    _changed();
  }

  void endlessGameEnded() {
    _endlessGames++;
    _changed();
  }

  /// Books [today] as a day played. A day before the last one (a clock set
  /// back) changes nothing.
  void dayPlayed(int today) {
    final last = _lastDay;
    if (last != null && today <= last) return;
    _streak = last != null && today == last + 1 ? _streak + 1 : 1;
    if (_streak > _bestStreak) _bestStreak = _streak;
    _lastDay = today;
    _changed();
  }

  Map<String, Object?> toJson() => {
    'totalWords': _totalWords,
    'wordsByLength': {
      for (final MapEntry(:key, :value) in _wordsByLength.entries)
        '$key': value,
    },
    'longestWord': _longestWord == null
        ? null
        : {'word': _longestWord, 'lang': _longestWordLanguage},
    'dailyStreak': {
      'current': _streak,
      'best': _bestStreak,
      'lastDay': _lastDay,
    },
    'bestChain': _bestChain,
    'endlessGames': _endlessGames,
  };

  /// Reads what [toJson] wrote. Fields that are missing start from zero;
  /// fields of the wrong type throw.
  factory PlayerStats.fromJson(Map<String, Object?> json) {
    final stats = PlayerStats()
      .._totalWords = (json['totalWords'] as int?) ?? 0;
    for (final MapEntry(:key, :value)
        in ((json['wordsByLength'] as Map?) ?? const {}).entries) {
      stats._wordsByLength[int.parse(key as String)] = value as int;
    }
    final longest = json['longestWord'] as Map?;
    if (longest != null) {
      stats
        .._longestWord = longest['word'] as String
        .._longestWordLanguage = longest['lang'] as String?;
    }
    final streak = (json['dailyStreak'] as Map?) ?? const {};
    stats
      .._streak = (streak['current'] as int?) ?? 0
      .._bestStreak = (streak['best'] as int?) ?? 0
      .._lastDay = streak['lastDay'] as int?
      .._bestChain = (json['bestChain'] as int?) ?? 0
      .._endlessGames = (json['endlessGames'] as int?) ?? 0;
    return stats;
  }
}

/// Why a save could not be read.
enum SaveProblem {
  /// Not a save of this game: unreadable, cut short or of the wrong shape.
  corrupt,

  /// Written by a version of the save format this one cannot read.
  version,
}

class SaveFormatException implements Exception {
  const SaveFormatException(this.problem);

  final SaveProblem problem;

  @override
  String toString() => 'SaveFormatException(${problem.name})';
}

/// Everything about the player that is kept on the device, as one JSON
/// document.
///
/// [version] is the format's version. Adding a field does not raise it:
/// missing fields read as zero. A change of meaning raises it and adds a
/// step to [migrations].
class SaveGame {
  SaveGame({
    required this.progress,
    required this.jokers,
    required this.stats,
    required this.createdDay,
    Set<String>? tutorialSeen,
  }) : tutorialSeen = tutorialSeen ?? {};

  factory SaveGame.fresh({int Function()? today}) => SaveGame(
    progress: MemoryProgressStore(today: today),
    jokers: JokerInventory(),
    stats: PlayerStats(),
    createdDay: (today ?? days.today)(),
  );

  static const version = 1;

  /// Steps from one version to the next, by the version they read.
  static const Map<int, Map<String, Object?> Function(Map<String, Object?>)>
  migrations = {};

  final MemoryProgressStore progress;
  final JokerInventory jokers;
  final PlayerStats stats;

  /// The calendar day of the first visit.
  final int createdDay;

  /// The lessons and walk-throughs that have been shown.
  final Set<String> tutorialSeen;

  set onChange(void Function()? listener) {
    progress.onChange = listener;
    jokers.onChange = listener;
    stats.onChange = listener;
  }

  Map<String, Object?> toJson() => {
    'v': version,
    'createdDay': createdDay,
    'progress': progress.toJson(),
    'stats': stats.toJson(),
    'jokers': jokers.toJson(),
    'tutorial': {'seen': tutorialSeen.toList()..sort()},
  };

  String encode() => jsonEncode(toJson());

  /// Reads a save; throws [SaveFormatException] when it cannot.
  static SaveGame decode(String text, {int Function()? today}) {
    Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const SaveFormatException(SaveProblem.corrupt);
    }
    if (json is! Map<String, Object?>) {
      throw const SaveFormatException(SaveProblem.corrupt);
    }
    var document = json;
    var v = document['v'];
    if (v is! int) throw const SaveFormatException(SaveProblem.corrupt);
    if (v > version || (v < version && !migrations.containsKey(v))) {
      throw const SaveFormatException(SaveProblem.version);
    }
    while (v is int && v < version) {
      final step = migrations[v];
      if (step == null) throw const SaveFormatException(SaveProblem.version);
      document = step(document);
      v = document['v'];
    }
    try {
      Map<String, Object?> group(String name) =>
          ((document[name] as Map?) ?? const {}).cast<String, Object?>();
      return SaveGame(
        progress: MemoryProgressStore.fromJson(group('progress'), today: today),
        jokers: JokerInventory.fromJson(group('jokers')),
        stats: PlayerStats.fromJson(group('stats')),
        createdDay: (document['createdDay'] as int?) ?? (today ?? days.today)(),
        tutorialSeen: {
          for (final step in (group('tutorial')['seen'] as List?) ?? const [])
            step as String,
        },
      );
    } on Object {
      throw const SaveFormatException(SaveProblem.corrupt);
    }
  }
}

/// How a save was loaded.
class SaveLoad {
  const SaveLoad(this.game, {this.problem, this.fromBackup = false});

  final SaveGame game;

  /// Why the save was not read as it was; null when it was, or when there
  /// was none (a first visit).
  final SaveProblem? problem;

  /// True when the save was unreadable and its backup was read instead.
  final bool fromBackup;

  /// True when there was a save but nothing of it could be read, so the
  /// game starts over.
  bool get startedOver => problem != null && !fromBackup;
}

/// Keeps the save under [key] in a store of strings, with the previous good
/// write under [backupKey] in case the latest one is unreadable.
class SaveVault {
  SaveVault({required this.read, required this.write, this.key = 'save.v1'});

  final String? Function(String key) read;
  final void Function(String key, String value) write;
  final String key;

  String get backupKey => '$key.bak';

  /// The last document that was read or written in good order.
  String? _lastGood;

  /// Reads the save, then its backup; starts over when neither can be read.
  /// Never throws.
  SaveLoad load({int Function()? today}) {
    final text = _read(key);
    if (text == null) {
      return SaveLoad(_fromBackup(today) ?? SaveGame.fresh(today: today));
    }
    try {
      final game = SaveGame.decode(text, today: today);
      _lastGood = text;
      return SaveLoad(game);
    } on SaveFormatException catch (error) {
      final backup = _fromBackup(today);
      if (backup != null) {
        return SaveLoad(backup, problem: error.problem, fromBackup: true);
      }
      return SaveLoad(SaveGame.fresh(today: today), problem: error.problem);
    }
  }

  SaveGame? _fromBackup(int Function()? today) {
    final text = _read(backupKey);
    if (text == null) return null;
    try {
      final game = SaveGame.decode(text, today: today);
      _lastGood = text;
      return game;
    } on SaveFormatException {
      return null;
    }
  }

  String? _read(String name) {
    try {
      return read(name);
    } on Object {
      return null;
    }
  }

  void store(SaveGame game) {
    final text = game.encode();
    final previous = _lastGood;
    try {
      if (previous != null && previous != text) write(backupKey, previous);
      write(key, text);
      _lastGood = text;
    } on Object {
      // The device refused; the game goes on and tries again next time.
    }
  }

  /// Starts over: the save and its backup both become [game].
  void reset(SaveGame game) {
    final text = game.encode();
    try {
      write(backupKey, text);
      write(key, text);
      _lastGood = text;
    } on Object {
      // As in [store].
    }
  }
}
