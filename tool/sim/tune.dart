// ignore_for_file: avoid_print

import 'package:wordris_core/wordris_core.dart';

import '../levels/level_files.dart';
import '../levels/tuning.dart';

// Brings the 60 hand-made levels to the pass rates of the game design
// (section 4.10, column "Bot": the casual bot, Turkish, first attempt).
//
//   dart run tool/sim/tune.dart            show what would change
//   dart run tool/sim/tune.dart --write    change the level files
//   dart run tool/sim/tune.dart --lang en  another language: the numbers of
//                                          a level are shared, so only its
//                                          board is chosen
//
// Run tool/sim/sim.dart --write afterwards for the star thresholds.

const designPassRates = <int>[
  100, 100, 100, 100, 100, 100, 100, 100, 100, 94, //
  100, 100, 99, 100, 80, 92, 100, 98, 97, 72, //
  100, 100, 93, 93, 72, 100, 94, 96, 99, 65, //
  100, 94, 100, 92, 70, 100, 92, 97, 85, 56, //
  100, 92, 82, 94, 62, 100, 78, 94, 78, 51, //
  100, 80, 94, 78, 52, 90, 87, 86, 88, 48, //
];

Future<void> main(List<String> arguments) async {
  final only = arguments.map(int.tryParse).nonNulls;
  final ids = only.isEmpty
      ? [for (var id = 1; id <= designPassRates.length; id++) id]
      : only.toList();
  final levels = [for (final id in ids) readLevel(id)];
  final targets = [
    for (final level in levels)
      Target.around(level.kind, designPassRates[level.id - 1].toDouble()),
  ];
  final at = arguments.indexOf('--lang');
  final code = at >= 0 ? arguments[at + 1] : 'tr';
  final shared = code == 'tr';
  final tuned = await tuneAll(
    levels,
    targets,
    code,
    structure: shared,
    assist: shared,
    layouts: shared ? 4 : 16,
  );
  for (var index = 0; index < levels.length; index++) {
    final before = levels[index];
    final after = tuned[index];
    final changes = describeChanges(before, after.level);
    final result = after.result;
    print(
      '${'${before.id}'.padLeft(3)} ${before.kind.name.padRight(8)} '
      'target ${designPassRates[before.id - 1]}% -> '
      '${result.passRate.toStringAsFixed(0)}% median ${result.p50} '
      '${after.miss > 0 ? 'OFF TARGET ' : ''}'
      '(${after.trials} runs) ${changes.join(', ')}',
    );
    if (arguments.contains('--write') && changes.isNotEmpty) {
      writeLevel(after.level);
    }
  }
}

List<String> describeChanges(LevelSpec before, LevelSpec after) => [
  for (final code in {...before.layout.keys, ...after.layout.keys})
    if (before.layoutFor(code) != after.layoutFor(code))
      'layout($code) ${before.layoutFor(code)} -> ${after.layoutFor(code)}',
  if (before.assist != after.assist)
    'assist ${before.assist} -> ${after.assist}',
  if (before.prefillRows != after.prefillRows)
    'prefill ${before.prefillRows} -> ${after.prefillRows}',
  for (var i = 0; i < before.goals.length; i++)
    if (_size(before.goals[i]) != _size(after.goals[i]))
      'goal ${_size(before.goals[i])} -> ${_size(after.goals[i])}',
  for (var i = 0; i < before.obstacles.length; i++)
    if (before.obstacles[i].count != after.obstacles[i].count)
      '${before.obstacles[i].type.name} ${before.obstacles[i].count} -> '
          '${after.obstacles[i].count}',
];

int? _size(Goal goal) => switch (goal) {
  ScoreGoal(:final points) => points,
  WordsGoal(:final count) => count,
  LongWordsGoal(:final count) => count,
  ObstaclesGoal() => null,
};
