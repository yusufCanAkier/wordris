import 'config.dart';
import 'tile.dart';

/// How a level looks on the map and how often it is meant to be passed.
enum LevelKind { tutorial, normal, hard, boss }

/// Where a group of obstacles goes; see `buildLevelBoard`.
enum ObstaclePattern { base, top, buried, column }

/// How much the game points moves out.
enum GuideLevel {
  /// The columns where the picked letter completes a word glow, and a move
  /// is shown after a short pause.
  full,

  /// A move is shown after a long pause, a few times per level.
  idle,

  none,
}

class ObstacleGroup {
  const ObstacleGroup(this.type, this.count, this.pattern);

  factory ObstacleGroup.fromJson(Map<String, Object?> json) => ObstacleGroup(
    _obstacleTypes[json['type']] ??
        (throw FormatException('unknown obstacle type ${json['type']}')),
    json['count']! as int,
    ObstaclePattern.values.byName(json['pattern']! as String),
  );

  static const _obstacleTypes = {
    'stone': TileKind.stone,
    'ice': TileKind.ice,
    'ice2': TileKind.ice2,
    'lock': TileKind.lock,
  };

  final TileKind type;
  final int count;
  final ObstaclePattern pattern;

  Map<String, Object?> toJson() => {
    'type': type.name,
    'count': count,
    'pattern': pattern.name,
  };
}

/// What a level asks for.
sealed class Goal {
  const Goal();

  factory Goal.fromJson(Map<String, Object?> json) => switch (json['type']) {
    'score' => ScoreGoal(json['points']! as int),
    'words' => WordsGoal(json['count']! as int),
    'longWords' => LongWordsGoal(json['count']! as int, json['minLen']! as int),
    'obstacles' => const ObstaclesGoal(),
    final other => throw FormatException('unknown goal type $other'),
  };

  Map<String, Object?> toJson();
}

/// Reach [points] (raw score; for Turkish, see
/// [GameConfig.scoreGoalFactor]).
class ScoreGoal extends Goal {
  const ScoreGoal(this.points);

  final int points;

  /// The points needed in the language with [languageCode].
  int pointsFor(String languageCode) =>
      (points * (GameConfig.scoreGoalFactor[languageCode] ?? 1)).round();

  @override
  Map<String, Object?> toJson() => {'type': 'score', 'points': points};
}

/// Clear [count] words.
class WordsGoal extends Goal {
  const WordsGoal(this.count);

  final int count;

  @override
  Map<String, Object?> toJson() => {'type': 'words', 'count': count};
}

/// Clear [count] words of at least [minLen] letters.
class LongWordsGoal extends Goal {
  const LongWordsGoal(this.count, this.minLen);

  final int count;
  final int minLen;

  @override
  Map<String, Object?> toJson() => {
    'type': 'longWords',
    'count': count,
    'minLen': minLen,
  };
}

/// Leave no obstacle on the board.
class ObstaclesGoal extends Goal {
  const ObstaclesGoal();

  @override
  Map<String, Object?> toJson() => {'type': 'obstacles'};
}

/// Move counts up to which a level earns three and two stars.
class StarThresholds {
  const StarThresholds({required this.three, required this.two});

  factory StarThresholds.fromJson(Map<String, Object?> json) =>
      StarThresholds(three: json['three']! as int, two: json['two']! as int);

  final int three;
  final int two;

  /// Stars for finishing in [moves] moves.
  int starsFor(int moves, {bool continued = false}) {
    final stars = moves <= three ? 3 : (moves <= two ? 2 : 1);
    if (continued && stars > GameConfig.maxStarsAfterContinue) {
      return GameConfig.maxStarsAfterContinue;
    }
    return stars;
  }

  Map<String, Object?> toJson() => {'three': three, 'two': two};

  @override
  bool operator ==(Object other) =>
      other is StarThresholds && other.three == three && other.two == two;

  @override
  int get hashCode => three * 1000 + two;

  @override
  String toString() => '$three / $two';
}

/// One level of the map, independent of the language it is played in.
class LevelSpec {
  const LevelSpec({
    required this.id,
    required this.kind,
    required this.width,
    required this.height,
    required this.goals,
    this.prefillRows = 0,
    this.obstacles = const [],
    this.assist = 0.3,
    this.minWordLength = 3,
    this.guide = GuideLevel.none,
    this.stars = const {},
    this.layout = const {},
    this.script,
    this.template,
  });

  factory LevelSpec.fromJson(Map<String, Object?> json) {
    final board = json['board']! as Map<String, Object?>;
    final goals = [
      for (final goal in json['goals']! as List<Object?>)
        Goal.fromJson(goal! as Map<String, Object?>),
    ];
    if (goals.isEmpty || goals.length > 2) {
      throw FormatException('level ${json['id']}: 1 or 2 goals expected');
    }
    return LevelSpec(
      id: json['id']! as int,
      kind: LevelKind.values.byName(json['kind']! as String),
      width: board['w']! as int,
      height: board['h']! as int,
      prefillRows: json['prefillRows'] as int? ?? 0,
      obstacles: [
        for (final group in json['obstacles'] as List<Object?>? ?? const [])
          ObstacleGroup.fromJson(group! as Map<String, Object?>),
      ],
      goals: goals,
      assist: (json['assist']! as num).toDouble(),
      minWordLength: json['minWordLen'] as int? ?? 3,
      guide: GuideLevel.values.byName(json['guide'] as String? ?? 'none'),
      stars: {
        for (final MapEntry(key: code, value: thresholds)
            in (json['stars'] as Map<String, Object?>? ?? const {}).entries)
          code: StarThresholds.fromJson(thresholds! as Map<String, Object?>),
      },
      layout: {
        for (final MapEntry(key: code, value: number)
            in (json['layout'] as Map<String, Object?>? ?? const {}).entries)
          code: number! as int,
      },
      script: json['script'] as String?,
      template: json['template'] as String?,
    );
  }

  final int id;
  final LevelKind kind;
  final int width;
  final int height;

  /// Rows filled with letters at the start, counted from the bottom.
  final int prefillRows;
  final List<ObstacleGroup> obstacles;

  /// One goal, or two for a boss level; all have to be met.
  final List<Goal> goals;

  /// Chance of a letter that helps with the goal; see `LevelGame`.
  final double assist;

  /// The shortest word that clears in this level.
  final int minWordLength;
  final GuideLevel guide;

  /// Star thresholds per language code.
  final Map<String, StarThresholds> stars;

  /// Which of the level's possible starting boards is used, per language
  /// code; 0 where nothing is given. The numbers of a level describe many
  /// boards and some play far harder than others, so the level tools pick
  /// one that plays as intended.
  final Map<String, int> layout;

  /// Name of the scripted opening or lesson, if the level has one.
  final String? script;

  /// Generated levels: the template the level was made from.
  final String? template;

  bool get hasObstacleGoal => goals.any((goal) => goal is ObstaclesGoal);

  /// The longest `minLen` among the level's long-word goals, or 0.
  int get longWordLength {
    var longest = 0;
    for (final goal in goals) {
      if (goal is LongWordsGoal && goal.minLen > longest) {
        longest = goal.minLen;
      }
    }
    return longest;
  }

  int get obstacleCount => obstacles.fold(0, (sum, group) => sum + group.count);

  StarThresholds? starsFor(String languageCode) => stars[languageCode];

  int layoutFor(String languageCode) => layout[languageCode] ?? 0;

  LevelSpec copyWith({
    int? id,
    LevelKind? kind,
    int? prefillRows,
    List<ObstacleGroup>? obstacles,
    List<Goal>? goals,
    double? assist,
    Map<String, StarThresholds>? stars,
    Map<String, int>? layout,
    String? template,
  }) => LevelSpec(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    width: width,
    height: height,
    prefillRows: prefillRows ?? this.prefillRows,
    obstacles: obstacles ?? this.obstacles,
    goals: goals ?? this.goals,
    assist: assist ?? this.assist,
    minWordLength: minWordLength,
    guide: guide,
    stars: stars ?? this.stars,
    layout: layout ?? this.layout,
    script: script,
    template: template ?? this.template,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'board': {'w': width, 'h': height},
    'prefillRows': prefillRows,
    'obstacles': [for (final group in obstacles) group.toJson()],
    'goals': [for (final goal in goals) goal.toJson()],
    'assist': assist,
    'minWordLen': minWordLength,
    'guide': guide.name,
    'stars': {
      for (final MapEntry(key: code, value: thresholds) in stars.entries)
        code: thresholds.toJson(),
    },
    if (layout.isNotEmpty) 'layout': layout,
    'script': ?script,
    'template': ?template,
  };
}

/// The scripted opening of a level in one language: a hand-drawn board,
/// the first tray letters and the moves that are pointed out.
class LevelScript {
  const LevelScript({
    this.layout = const [],
    this.tray = const [],
    this.moves = const [],
    this.mixed = const [],
  });

  factory LevelScript.fromJson(Map<String, Object?> json) => LevelScript(
    layout: [...?(json['layout'] as List<Object?>?)?.cast<String>()],
    tray: [...?(json['tray'] as List<Object?>?)?.cast<String>()],
    moves: [
      for (final move in json['moves'] as List<Object?>? ?? const [])
        ScriptedMove.fromJson(move! as Map<String, Object?>),
    ],
    mixed: [...?(json['mixed'] as List<Object?>?)?.cast<String>()],
  );

  /// Text rows, top row first, filling the board from the bottom. `.` is an
  /// empty cell and `?` a random letter; anything else is that letter.
  final List<String> layout;

  /// The first letters dealt to the tray, in order.
  final List<String> tray;

  /// The moves the player is walked through, in order.
  final List<ScriptedMove> moves;

  /// The level that teaches the Mixer: [layout] as the first mix leaves it,
  /// in rows of the same shape.
  final List<String> mixed;

  Map<String, Object?> toJson() => {
    'layout': layout,
    'tray': tray,
    'moves': [for (final move in moves) move.toJson()],
    if (mixed.isNotEmpty) 'mixed': mixed,
  };
}

/// One guided move: drop [letter] into [column] to make [word].
class ScriptedMove {
  const ScriptedMove({
    required this.letter,
    required this.column,
    required this.word,
  });

  factory ScriptedMove.fromJson(Map<String, Object?> json) => ScriptedMove(
    letter: json['letter']! as String,
    column: json['column']! as int,
    word: json['word']! as String,
  );

  final String letter;
  final int column;
  final String word;

  Map<String, Object?> toJson() => {
    'letter': letter,
    'column': column,
    'word': word,
  };
}
