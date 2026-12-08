import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:wordris_core/wordris_core.dart';

import 'level_files.dart';

// Brings a level to the pass rate it is meant to have, by changing its
// numbers the way a designer would: the letter assist first, then the size
// of the goal, the number of obstacles and the rows filled at the start.

/// What a level should measure with the casual bot.
class Target {
  const Target(this.low, this.high, this.maxMedianMoves);

  /// Pass rate band in percent.
  final double low;
  final double high;
  final int maxMedianMoves;

  /// The band for a generated level of [kind] (game design 4.11);
  /// [breather] marks the easy level after a hard one.
  factory Target.forKind(LevelKind kind, {bool breather = false}) =>
      switch (kind) {
        LevelKind.boss => const Target(45, 60, 90),
        LevelKind.hard => const Target(55, 72, 70),
        _ => breather ? const Target(95, 100, 70) : const Target(78, 95, 70),
      };

  /// The band around the pass rate the design gives a hand-made level.
  factory Target.around(LevelKind kind, double rate) {
    final cap = kind == LevelKind.boss ? 90 : 70;
    if (kind == LevelKind.hard || kind == LevelKind.boss) {
      return Target(rate - 4, rate + 4, cap);
    }
    if (rate >= 99) return Target(97, 100, cap);
    if (rate >= 90) return Target(rate - 6 < 78 ? 78 : rate - 6, 100, cap);
    return Target(rate - 5, rate + 5, cap);
  }

  /// 0 when [result] is on target; grows with the distance from it.
  double miss(LevelResult result) {
    var miss = 0.0;
    if (result.passRate < low) miss += low - result.passRate;
    if (result.passRate > high) miss += result.passRate - high;
    if (result.p50 > maxMedianMoves) {
      miss += (result.p50 - maxMedianMoves) * 0.5;
    }
    return miss;
  }

  /// -1: has to get easier (or shorter), 1: has to get harder, 0: fine.
  int direction(LevelResult result) {
    if (result.p50 > maxMedianMoves || result.passRate < low) return -1;
    if (result.passRate > high) return 1;
    return 0;
  }
}

const assistStep = 0.05;
const maxAssistSteps = 12;

class Tuned {
  Tuned(this.level, this.result, this.miss, this.trials);

  final LevelSpec level;
  final LevelResult result;
  final double miss;
  final int trials;
}

/// Finds numbers for [original] that meet [target] in the player's
/// language. Returns the closest it found when nothing does.
///
/// [structure] false keeps the goal, the obstacles and the prefill and only
/// moves the assist.
Tuned tuneLevel(
  LevelSpec original,
  Player player,
  Target target, {
  int games = 200,
  bool structure = true,
  bool assist = true,
  int layouts = 4,
  int maxSteps = 8,
}) {
  var trials = 0;
  if (original.script != null) layouts = 0;
  LevelSpec? best;
  LevelResult? bestResult;
  var bestMiss = double.infinity;

  LevelResult? measure(LevelSpec level) {
    trials++;
    final LevelResult result;
    try {
      result = player.play(level, games: games);
    } on LevelLayoutException {
      return null;
    }
    final miss = target.miss(result);
    if (miss < bestMiss) {
      best = level;
      bestResult = result;
      bestMiss = miss;
    }
    return result;
  }

  /// Moves the assist of [level] towards the target; returns the level it
  /// stopped at and how that one measured.
  (LevelSpec, LevelResult)? settleAssist(LevelSpec level) {
    var result = measure(level);
    if (result == null) return null;
    if (!assist) return (level, result);
    var low = 0;
    var high = maxAssistSteps;
    var at = (level.assist / assistStep).round().clamp(low, high);
    var current = level;
    while (true) {
      final direction = target.direction(result!);
      if (direction == 0) break;
      if (direction > 0) {
        high = at - 1;
      } else {
        low = at + 1;
      }
      if (low > high) break;
      at = (low + high) ~/ 2;
      current = level.copyWith(assist: _round(at * assistStep));
      result = measure(current);
    }
    return (current, result);
  }

  if (measure(original) == null) {
    throw StateError('level ${original.id} cannot be laid out');
  }
  // Another board for the same numbers is the smallest change there is.
  final code = player.language.code;
  for (var layout = 0; layout <= layouts && bestMiss > 0; layout++) {
    if (layout == original.layoutFor(code)) continue;
    measure(_withLayout(original, code, layout));
  }
  if (bestMiss == 0) return Tuned(best!, bestResult!, bestMiss, trials);

  var state = settleAssist(best!);
  if (structure) {
    final seen = <String>{};
    for (var step = 0; step < maxSteps && bestMiss > 0; step++) {
      final direction = target.direction(state!.$2);
      if (direction == 0) break;
      final next = direction > 0
          ? harder(state.$1, original)
          : easier(state.$1, original);
      if (next == null || !seen.add(jsonEncode(next.toJson()))) break;
      state = settleAssist(next) ?? state;
    }
  }
  return Tuned(best!, bestResult!, bestMiss, trials);
}

LevelSpec _withLayout(LevelSpec level, String code, int layout) =>
    level.copyWith(
      layout: {
        for (final MapEntry(:key, :value) in level.layout.entries)
          if (key != code) key: value,
        if (layout != 0) code: layout,
      },
    );

double _round(double value) => (value * 100).round() / 100;

/// [level] with one number made harder, within reach of [original]; null
/// when there is nothing left to raise.
LevelSpec? harder(LevelSpec level, LevelSpec original) =>
    _resizeGoal(level, original, 1) ??
    _resizeObstacles(level, original, 1) ??
    _resizePrefill(level, original, 1);

LevelSpec? easier(LevelSpec level, LevelSpec original) =>
    _resizeGoal(level, original, -1) ??
    _resizeObstacles(level, original, -1) ??
    _resizePrefill(level, original, -1);

LevelSpec? _resizeGoal(LevelSpec level, LevelSpec original, int direction) {
  for (var index = 0; index < level.goals.length; index++) {
    final goal = level.goals[index];
    final Goal? resized = switch ((goal, original.goals[index])) {
      (ScoreGoal(:final points), ScoreGoal(points: final first)) => _within(
        points + 10 * direction,
        (first * 0.5).ceil(),
        (first * 1.5).floor(),
        ScoreGoal.new,
      ),
      (WordsGoal(:final count), WordsGoal(count: final first)) => _within(
        count + direction,
        first <= 4 ? 2 : (first * 0.5).ceil(),
        (first * 1.5).floor(),
        WordsGoal.new,
      ),
      (
        LongWordsGoal(:final count, :final minLen),
        LongWordsGoal(count: final first),
      ) =>
        _within(
          count + direction,
          1,
          first + 2,
          (count) => LongWordsGoal(count, minLen),
        ),
      _ => null,
    };
    if (resized != null) {
      return level.copyWith(goals: [...level.goals]..[index] = resized);
    }
  }
  return null;
}

Goal? _within(int value, int low, int high, Goal Function(int) build) =>
    value < low || value > high ? null : build(value);

LevelSpec? _resizeObstacles(
  LevelSpec level,
  LevelSpec original,
  int direction,
) {
  if (!level.hasObstacleGoal) return null;
  // The largest group gives way first, the smallest grows first.
  final order = [for (var i = 0; i < level.obstacles.length; i++) i]
    ..sort(
      (a, b) =>
          direction *
          level.obstacles[a].count.compareTo(level.obstacles[b].count),
    );
  for (final index in order) {
    final group = level.obstacles[index];
    final first = original.obstacles[index].count;
    final count = group.count + direction;
    if (count < (first - 3 < 2 ? (first < 2 ? first : 2) : first - 3)) continue;
    if (count > first + 2 || count > level.width) continue;
    return level.copyWith(
      obstacles: [...level.obstacles]
        ..[index] = ObstacleGroup(group.type, count, group.pattern),
    );
  }
  return null;
}

LevelSpec? _resizePrefill(LevelSpec level, LevelSpec original, int direction) {
  final rows = level.prefillRows + direction;
  if (rows < 0 || rows < original.prefillRows - 2) return null;
  if (rows > original.prefillRows + 1 || rows > level.height - 1) return null;
  if (original.prefillRows == 0) return null;
  return level.copyWith(prefillRows: rows);
}

/// Tunes [levels] in parallel, each towards its own target, in
/// [languageCode]. Results come back in the order of [levels].
Future<List<Tuned>> tuneAll(
  List<LevelSpec> levels,
  List<Target> targets,
  String languageCode, {
  int games = 200,
  bool structure = true,
  bool assist = true,
  int layouts = 4,
}) async {
  final workers = Platform.numberOfProcessors.clamp(1, 8);
  final jobs = [
    for (var index = 0; index < levels.length; index++)
      (
        index,
        jsonEncode(levels[index].toJson()),
        targets[index].low,
        targets[index].high,
        targets[index].maxMedianMoves,
      ),
  ];
  final chunks = [
    for (var worker = 0; worker < workers; worker++)
      [
        for (var index = worker; index < jobs.length; index += workers)
          jobs[index],
      ],
  ];
  final results = await Future.wait([
    for (final chunk in chunks)
      if (chunk.isNotEmpty)
        Isolate.run(() {
          final player = Player(Language.byCode(languageCode)!);
          return [
            for (final (index, json, low, high, cap) in chunk)
              (
                index,
                tuneLevel(
                  LevelSpec.fromJson(jsonDecode(json) as Map<String, Object?>),
                  player,
                  Target(low, high, cap),
                  games: games,
                  structure: structure,
                  assist: assist,
                  layouts: layouts,
                ),
              ),
          ];
        }),
  ]);
  final ordered = [for (final chunk in results) ...chunk]
    ..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, tuned) in ordered) tuned];
}
