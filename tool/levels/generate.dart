// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:isolate';

import 'package:wordris_core/wordris_core.dart';

import 'level_files.dart';
import 'tuning.dart';

// Generates the levels after the hand-made ones (game design 4.11): a
// template per level, scaled by how far into the game it is, then checked
// with the bot in every language and adjusted until it plays as its kind
// should.
//
//   dart run tool/levels/generate.dart              levels 61-300
//   dart run tool/levels/generate.dart 61 80        a range (whole decades)

const languageCodes = ['tr', 'en'];

class Template {
  const Template(
    this.name,
    this.kind,
    this.goals, {
    this.obstacles = const [],
    required this.prefill,
    required this.assist,
    this.minWordLength = 3,
    this.breather = false,
  });

  final String name;
  final LevelKind kind;
  final List<Goal> goals;
  final List<ObstacleGroup> obstacles;
  final int prefill;
  final double assist;
  final int minWordLength;
  final bool breather;

  bool get hasObstacleGoal => goals.any((goal) => goal is ObstaclesGoal);

  /// The level this template gives at difficulty step [d] (0 to 10).
  LevelSpec at(int id, int d) {
    final floor = kind == LevelKind.boss ? 0.10 : 0.12;
    final scaled = assist - 0.01 * d;
    return LevelSpec(
      id: id,
      kind: kind,
      width: 6,
      height: 8,
      prefillRows: prefill,
      goals: [
        for (final goal in goals)
          switch (goal) {
            WordsGoal(:final count) => WordsGoal(count + d ~/ 2),
            ScoreGoal(:final points) => ScoreGoal(points + 10 * d),
            LongWordsGoal(:final count, :final minLen) => LongWordsGoal(
              count + d ~/ 3,
              minLen,
            ),
            ObstaclesGoal() => goal,
          },
      ],
      obstacles: [
        for (final (index, group) in obstacles.indexed)
          index == 0
              ? ObstacleGroup(group.type, group.count + d ~/ 2, group.pattern)
              : group,
      ],
      assist: assist == 0
          ? 0
          : ((scaled < floor ? floor : scaled) * 100).round() / 100,
      minWordLength: minWordLength,
      template: name,
    );
  }
}

const _stone = TileKind.stone;
const _ice = TileKind.ice;
const _ice2 = TileKind.ice2;
const _lock = TileKind.lock;
const _top = ObstaclePattern.top;
const _buried = ObstaclePattern.buried;
const _column = ObstaclePattern.column;
const _clear = ObstaclesGoal();

const templates = <Template>[
  Template(
    'Nefes',
    LevelKind.normal,
    [WordsGoal(10)],
    prefill: 4,
    assist: 0.30,
    breather: true,
  ),
  Template(
    'N-kelime',
    LevelKind.normal,
    [WordsGoal(12)],
    prefill: 6,
    assist: 0.20,
  ),
  Template(
    'N-puan',
    LevelKind.normal,
    [ScoreGoal(140)],
    prefill: 6,
    assist: 0.20,
  ),
  Template(
    'N-puan-sütun',
    LevelKind.normal,
    [ScoreGoal(150)],
    obstacles: [ObstacleGroup(_stone, 6, _column)],
    prefill: 5,
    assist: 0.15,
  ),
  Template(
    'N-uzun',
    LevelKind.normal,
    [LongWordsGoal(5, 4)],
    prefill: 5,
    assist: 0.25,
  ),
  Template(
    'N-engel-1',
    LevelKind.normal,
    [_clear],
    obstacles: [
      ObstacleGroup(_stone, 5, _buried),
      ObstacleGroup(_ice, 4, _buried),
    ],
    prefill: 5,
    assist: 0.25,
  ),
  Template(
    'N-engel-2',
    LevelKind.normal,
    [_clear],
    obstacles: [
      ObstacleGroup(_lock, 3, _buried),
      ObstacleGroup(_ice2, 2, _top),
    ],
    prefill: 4,
    assist: 0.30,
  ),
  Template(
    'N-engel-3',
    LevelKind.normal,
    [_clear],
    obstacles: [ObstacleGroup(_stone, 6, _column)],
    prefill: 4,
    assist: 0.25,
  ),
  Template(
    'N-dört',
    LevelKind.normal,
    [WordsGoal(7)],
    prefill: 2,
    assist: 0.35,
    minWordLength: 4,
  ),
  Template('Z-kelime', LevelKind.hard, [WordsGoal(14)], prefill: 6, assist: 0),
  Template(
    'Z-puan',
    LevelKind.hard,
    [ScoreGoal(110)],
    prefill: 6,
    assist: 0.15,
  ),
  Template(
    'Z-engel',
    LevelKind.hard,
    [_clear],
    obstacles: [ObstacleGroup(_stone, 6, _buried)],
    prefill: 6,
    assist: 0.20,
  ),
  Template(
    'Z-dört',
    LevelKind.hard,
    [WordsGoal(8)],
    prefill: 3,
    assist: 0.25,
    minWordLength: 4,
  ),
  Template(
    'B-1',
    LevelKind.boss,
    [_clear, ScoreGoal(80)],
    obstacles: [
      ObstacleGroup(_stone, 4, _buried),
      ObstacleGroup(_lock, 3, _top),
      ObstacleGroup(_ice2, 2, _top),
    ],
    prefill: 5,
    assist: 0.15,
  ),
  Template(
    'B-2',
    LevelKind.boss,
    [_clear, LongWordsGoal(2, 4)],
    obstacles: [
      ObstacleGroup(_stone, 4, _buried),
      ObstacleGroup(_ice2, 2, _buried),
      ObstacleGroup(_lock, 3, _top),
    ],
    prefill: 6,
    assist: 0.25,
  ),
  Template(
    'B-3',
    LevelKind.boss,
    [_clear, LongWordsGoal(2, 4)],
    obstacles: [
      ObstacleGroup(_stone, 6, _column),
      ObstacleGroup(_ice2, 2, _top),
    ],
    prefill: 5,
    assist: 0.20,
  ),
];

int difficultyStep(int id) {
  final step = (id - 61) ~/ 20;
  return step > 10 ? 10 : step;
}

/// The templates a level may use, in the order they are tried.
List<Template> poolFor(int id) {
  final p = id % 10;
  final pool = [
    for (final template in templates)
      if (p == 1 || p == 6
          ? template.breather
          : p == 5
          ? template.kind == LevelKind.hard
          : p == 0
          ? template.kind == LevelKind.boss
          : template.kind == LevelKind.normal && !template.breather)
        template,
  ];
  SeededRng((id * 2654435 + 97) & 0x7FFFFFFF).shuffle(pool);
  return pool;
}

class Generated {
  Generated(this.level, this.misses, this.trials, this.rates);

  final LevelSpec level;

  /// Per language: 0 when the level is on target.
  final Map<String, double> misses;
  final int trials;
  final Map<String, double> rates;
}

/// Generates the ten levels that start at [first] (a number ending in 1).
List<Generated> generateDecade(int first, Map<String, Player> players) {
  final made = <Generated>[];
  final used = <Template>[];
  for (var id = first; id < first + 10; id++) {
    final d = difficultyStep(id);
    final previous = used.isEmpty ? null : used.last;
    final twoObstacles =
        used.length >= 2 &&
        used.last.hasObstacleGoal &&
        used[used.length - 2].hasObstacleGoal;
    final bossNext = id % 10 == 9;
    var pool = [
      for (final template in poolFor(id))
        if (template != previous || template.breather) template,
    ];
    // No more than two obstacle levels in a row; the boss always is one.
    final calm = [
      for (final template in pool)
        if (!template.hasObstacleGoal) template,
    ];
    if (calm.isNotEmpty &&
        (twoObstacles || (bossNext && (previous?.hasObstacleGoal ?? false)))) {
      pool = calm;
    }

    Generated? best;
    Template? bestTemplate;
    for (final template in pool) {
      final target = Target.forKind(template.kind, breather: template.breather);
      var level = template.at(id, d);
      final misses = <String, double>{};
      final rates = <String, double>{};
      final stars = <String, StarThresholds>{};
      var trials = 0;
      for (final code in languageCodes) {
        final Tuned tuned;
        try {
          tuned = tuneLevel(
            level,
            players[code]!,
            target,
            structure: false,
            // The numbers are shared: the first language settles them.
            assist: code == languageCodes.first,
            layouts: code == languageCodes.first ? 4 : 12,
          );
        } on StateError {
          misses[code] = double.infinity;
          break;
        }
        level = tuned.level;
        misses[code] = tuned.miss;
        rates[code] = tuned.result.passRate;
        stars[code] = tuned.result.stars;
        trials += tuned.trials;
        if (code == languageCodes.first && tuned.miss > 0) break;
      }
      final candidate = Generated(
        level.copyWith(stars: stars),
        misses,
        trials,
        rates,
      );
      if (best == null || _total(candidate) < _total(best)) {
        best = candidate;
        bestTemplate = template;
      }
      if (misses.length == languageCodes.length &&
          misses[languageCodes.first] == 0) {
        best = candidate;
        bestTemplate = template;
        break;
      }
    }
    made.add(best!);
    used.add(bestTemplate!);
  }
  return made;
}

double _total(Generated generated) =>
    generated.misses.length < languageCodes.length
    ? double.infinity
    : generated.misses.values.fold(0, (sum, miss) => sum + miss);

Future<void> main(List<String> arguments) async {
  final from = arguments.isNotEmpty ? int.parse(arguments[0]) : 61;
  final to = arguments.length > 1
      ? int.parse(arguments[1])
      : GameConfig.lastAuthoredLevel;
  final decades = [for (var first = from; first <= to; first += 10) first];
  final workers = Platform.numberOfProcessors.clamp(1, 8);
  final watch = Stopwatch()..start();
  final results = await Future.wait([
    for (var worker = 0; worker < workers; worker++)
      Isolate.run(() {
        final players = {
          for (final code in languageCodes)
            code: Player(Language.byCode(code)!),
        };
        final lines = <String>[];
        for (var i = worker; i < decades.length; i += workers) {
          for (final made in generateDecade(decades[i], players)) {
            // Written as soon as it is known, so a long run can be watched.
            writeLevel(made.level);
            final line =
                '${made.level.id} ${made.level.template!.padRight(13)} '
                'assist ${made.level.assist.toStringAsFixed(2)} '
                '${[for (final code in languageCodes) '$code ${made.rates[code]?.toStringAsFixed(0) ?? '-'}%${(made.misses[code] ?? 1) > 0 ? ' OFF' : ''}'].join('  ')} '
                '(${made.trials} runs)';
            stdout.writeln(line);
            lines.add(line);
          }
        }
        return lines;
      }),
  ]);
  writeIndex();
  final lines = [for (final chunk in results) ...chunk]..sort();
  final off = lines.where((line) => line.contains('OFF')).length;
  print(
    '${lines.length} levels in ${watch.elapsed.inMinutes} min; '
    '$off off target in some language',
  );
  File('build/levels-generated.txt')
    ..createSync(recursive: true)
    ..writeAsStringSync('${lines.join('\n')}\n');
}
