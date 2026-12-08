// ignore_for_file: avoid_print

import 'package:wordris_core/wordris_core.dart';

import '../levels/level_files.dart';

// What-if runs: one level with some of its numbers changed.
//
//   dart run tool/sim/try.dart 55 assist=0,0.1 goal=14,18 prefill=6,7

Future<void> main(List<String> arguments) async {
  final base = readLevel(int.parse(arguments.first));
  var games = 200;
  var codes = ['tr'];
  final axes = <String, List<num>>{};
  for (final argument in arguments.skip(1)) {
    final [name, values] = argument.split('=');
    if (name == 'games') {
      games = int.parse(values);
    } else if (name == 'lang') {
      codes = values.split(',');
    } else {
      axes[name] = [for (final v in values.split(',')) num.parse(v)];
    }
  }
  var variants = [base];
  final labels = <LevelSpec, String>{base: ''};
  for (final MapEntry(key: name, value: values) in axes.entries) {
    variants = [
      for (final level in variants)
        for (final value in values)
          () {
            final changed = change(level, name, value);
            labels[changed] = '${labels[level]} $name=$value';
            return changed;
          }(),
    ];
  }
  // Distinct ids keep the results apart; the board seed follows the id, so
  // the variants are numbered far away from real levels.
  for (final code in codes) {
    final results = await Future.wait([
      for (final level in variants) simulateAll([level], [code], games: games),
    ]);
    for (var i = 0; i < variants.length; i++) {
      final r = results[i].single;
      print(
        '$code${labels[variants[i]]}: ${r.passRate.toStringAsFixed(0)}% '
        'p35 ${r.p35} p50 ${r.p50} p75 ${r.p75} p90 ${r.p90}',
      );
    }
  }
}

LevelSpec change(LevelSpec level, String name, num value) => switch (name) {
  'assist' => level.copyWith(assist: value.toDouble()),
  'prefill' => level.copyWith(prefillRows: value.toInt()),
  'goal' => level.copyWith(goals: withGoalSize(level.goals, value.toInt())),
  'obstacles' => level.copyWith(
    obstacles: [
      ObstacleGroup(
        level.obstacles.first.type,
        value.toInt(),
        level.obstacles.first.pattern,
      ),
      ...level.obstacles.skip(1),
    ],
  ),
  _ => throw ArgumentError(name),
};

/// The goals with the first countable one set to [size].
List<Goal> withGoalSize(List<Goal> goals, int size) {
  var done = false;
  return [
    for (final goal in goals)
      if (done || goal is ObstaclesGoal)
        goal
      else
        () {
          done = true;
          return switch (goal) {
            ScoreGoal() => ScoreGoal(size),
            WordsGoal() => WordsGoal(size),
            LongWordsGoal() => LongWordsGoal(size, goal.minLen),
            ObstaclesGoal() => goal,
          };
        }(),
  ];
}
