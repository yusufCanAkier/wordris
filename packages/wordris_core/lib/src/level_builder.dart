import 'board.dart';
import 'cell.dart';
import 'dictionary.dart';
import 'language.dart';
import 'letter_generator.dart';
import 'level.dart';
import 'rng.dart';
import 'tile.dart';
import 'word_finder.dart';

const _mask = 0xFFFFFFFF;

int _languageNumber(String code) {
  var number = 0;
  for (final unit in code.codeUnits) {
    number = (number * 31 + unit) & 0xFFFF;
  }
  return number;
}

/// Seed of a level's starting board: the same level in the same language
/// always starts with the same board. [layout] picks another board for the
/// same level (see `LevelSpec.layout`).
int levelSeed(int levelId, String languageCode, [int layout = 0]) => SeededRng(
  (levelId * 7919 +
          _languageNumber(languageCode) * 104729 +
          layout * 15485863) &
      _mask,
).nextUint32();

/// Seed of the letters dealt in one attempt at a level: "restart" keeps the
/// board and changes the letters.
int attemptSeed(int levelId, String languageCode, int attempt) => SeededRng(
  (levelSeed(levelId, languageCode) ^ ((attempt * 2654435) & _mask)) & _mask,
).nextUint32();

/// [k] columns spread evenly over a board [width] wide, left to right;
/// columns that coincide count once.
List<int> evenColumns(int k, int width) {
  final columns = <int>{};
  for (var i = 0; i < k; i++) {
    final column = ((i + 0.5) * width / k).floor();
    columns.add(column > width - 1 ? width - 1 : column);
  }
  return columns.toList()..sort();
}

/// Thrown when a level's starting board cannot be built as specified.
class LevelLayoutException implements Exception {
  const LevelLayoutException(this.message);

  final String message;

  @override
  String toString() => 'LevelLayoutException: $message';
}

class _Slot {
  _Slot(this.letter, this.kind, {this.fixed = false});

  String letter;
  TileKind kind;

  /// Hand-drawn; never redrawn.
  final bool fixed;
}

/// Builds the board a level starts with:
///
/// 1. the bottom `prefillRows` rows are filled with random letters (or the
///    script's hand-drawn layout is placed),
/// 2. the obstacle groups are placed in order, each by its pattern,
/// 3. letters are redrawn until no word is ready to clear.
///
/// Deterministic for a given [seed] (default: [levelSeed]).
Board buildLevelBoard(
  LevelSpec level,
  Language language,
  Dictionary dictionary, {
  LevelScript? script,
  int? seed,
}) {
  final firstSeed =
      seed ??
      levelSeed(level.id, language.code, level.layoutFor(language.code));
  for (var retry = 0; retry < 20; retry++) {
    final board = _LevelBoardBuilder(
      level,
      language,
      dictionary,
      script,
      SeededRng((firstSeed + retry) & _mask),
    ).build();
    if (board != null) return board;
  }
  throw LevelLayoutException(
    'level ${level.id} (${language.code}): no board without a ready word',
  );
}

class _LevelBoardBuilder {
  _LevelBoardBuilder(
    this.level,
    this.language,
    this.dictionary,
    this.script,
    this.rng,
  ) : counts = LetterGenerator.countsFromDictionary(language, dictionary),
      columns = [for (var col = 0; col < level.width; col++) <_Slot>[]];

  static const repairRounds = 300;

  final LevelSpec level;
  final Language language;
  final Dictionary dictionary;
  final LevelScript? script;
  final SeededRng rng;
  final Map<String, int> counts;

  /// Each column bottom-up.
  final List<List<_Slot>> columns;

  String _letter([List<String>? pool]) =>
      LetterGenerator.weightedLetter(rng, counts, pool ?? language.alphabet);

  _Slot _obstacle(TileKind kind) => switch (kind) {
    TileKind.stone => _Slot('', kind),
    TileKind.lock => _Slot(_letter(language.lockPool), kind),
    _ => _Slot(_letter(), kind),
  };

  Board? build() {
    _fill();
    for (final group in level.obstacles) {
      _place(group);
    }
    for (final column in columns) {
      if (column.length > level.height) {
        throw LevelLayoutException(
          'level ${level.id}: a column is taller than the board',
        );
      }
    }
    final finder = WordFinder(dictionary, minLength: level.minWordLength);
    for (var round = 0; round < repairRounds; round++) {
      final board = _toBoard();
      final ready = finder.findAll(board);
      if (ready.isEmpty) return board;
      for (final word in ready) {
        _redrawOneOf(word.cells);
      }
    }
    return null;
  }

  void _fill() {
    final layout = script?.layout ?? const <String>[];
    if (layout.isEmpty) {
      for (final column in columns) {
        for (var row = 0; row < level.prefillRows; row++) {
          column.add(_Slot(_letter(), TileKind.letter));
        }
      }
      return;
    }
    // Bottom row first, so every column grows upwards.
    for (final row in layout.reversed) {
      final cells = row.split('');
      if (cells.length != level.width) {
        throw LevelLayoutException(
          'level ${level.id}: layout row "$row" has the wrong width',
        );
      }
      for (var col = 0; col < cells.length; col++) {
        final mark = cells[col];
        if (mark == '.' || mark == ' ') continue;
        columns[col].add(
          mark == '?'
              ? _Slot(_letter(), TileKind.letter)
              : _Slot(mark, TileKind.letter, fixed: true),
        );
      }
    }
    // A gap under a letter would mean the drawing was not settled.
    for (var col = 0; col < level.width; col++) {
      var height = 0;
      for (final row in layout) {
        final mark = row.split('')[col];
        if (mark != '.' && mark != ' ') height++;
      }
      final top = layout.indexWhere((row) {
        final mark = row.split('')[col];
        return mark != '.' && mark != ' ';
      });
      if (top >= 0 && layout.length - top != height) {
        throw LevelLayoutException(
          'level ${level.id}: layout leaves a letter hanging in column $col',
        );
      }
    }
  }

  void _place(ObstacleGroup group) {
    final width = level.width;
    switch (group.pattern) {
      case ObstaclePattern.base:
        var placed = 0;
        var row = 0;
        while (placed < group.count) {
          final wanted = group.count - placed;
          for (final col in evenColumns(
            wanted < width ? wanted : width,
            width,
          )) {
            _setOrAdd(col, row, group.type);
            placed++;
          }
          row++;
        }
      case ObstaclePattern.top:
        var placed = 0;
        while (placed < group.count) {
          final wanted = group.count - placed;
          for (final col in evenColumns(
            wanted < width ? wanted : width,
            width,
          )) {
            columns[col].add(_obstacle(group.type));
            placed++;
          }
        }
      case ObstaclePattern.buried:
        final candidates = [
          for (var col = 0; col < width; col++)
            for (var row = 0; row < columns[col].length; row++)
              if (columns[col][row].kind == TileKind.letter &&
                  !columns[col][row].fixed)
                (col, row),
        ];
        rng.shuffle(candidates);
        final chosen = <(int, int)>[];
        for (final (col, row) in candidates) {
          if (chosen.length >= group.count) break;
          final apart = chosen.every(
            (other) => (col - other.$1).abs() + (row - other.$2).abs() > 1,
          );
          if (apart) chosen.add((col, row));
        }
        if (chosen.length < group.count) {
          throw LevelLayoutException(
            'level ${level.id}: only ${chosen.length} of ${group.count} '
            'buried obstacles fit',
          );
        }
        for (final (col, row) in chosen) {
          columns[col][row] = _obstacle(group.type);
        }
      case ObstaclePattern.column:
        var left = group.count;
        for (final col in evenColumns((group.count + 2) ~/ 3, width)) {
          final inColumn = left < 3 ? left : 3;
          left -= inColumn;
          for (var row = 0; row < inColumn; row++) {
            _setOrAdd(col, row, group.type);
          }
        }
        if (left > 0) {
          throw LevelLayoutException(
            'level ${level.id}: ${group.count} obstacles do not fit in columns',
          );
        }
    }
  }

  void _setOrAdd(int col, int row, TileKind kind) {
    final column = columns[col];
    if (column.length > row) {
      column[row] = _obstacle(kind);
    } else {
      column.add(_obstacle(kind));
    }
  }

  Board _toBoard() {
    final board = Board(level.width, level.height);
    var id = 1;
    for (var col = 0; col < level.width; col++) {
      for (var index = 0; index < columns[col].length; index++) {
        final slot = columns[col][index];
        board.setTile(
          Cell(col, level.height - 1 - index),
          slot.kind == TileKind.stone
              ? Tile.stone(id++)
              : Tile(id++, slot.letter, slot.kind),
        );
      }
    }
    return board;
  }

  /// Redraws one letter of a ready word: a free letter if it has one, a
  /// locked one otherwise.
  void _redrawOneOf(List<Cell> cells) {
    final slots = [
      for (final cell in cells) columns[cell.col][level.height - 1 - cell.row],
    ];
    var redrawable = [
      for (final slot in slots)
        if (slot.kind == TileKind.letter && !slot.fixed) slot,
    ];
    if (redrawable.isEmpty) {
      redrawable = [
        for (final slot in slots)
          if (slot.kind == TileKind.lock) slot,
      ];
    }
    if (redrawable.isEmpty) {
      throw LevelLayoutException(
        'level ${level.id}: the hand-drawn layout starts with a word',
      );
    }
    final slot = redrawable[rng.nextInt(redrawable.length)];
    slot.letter = _letter(
      slot.kind == TileKind.lock ? language.lockPool : null,
    );
  }
}

/// What is wrong with [board] as the start of [level]; empty when it is
/// fine.
List<String> checkLevelBoard(LevelSpec level, Board board) {
  final problems = <String>[];
  if (board.obstacleCount != level.obstacleCount) {
    problems.add(
      '${board.obstacleCount} obstacles on the board, '
      '${level.obstacleCount} asked for',
    );
  }
  var roomy = false;
  for (var col = 0; col < board.width; col++) {
    if (board.height - board.columnHeight(col) >= 2) roomy = true;
  }
  if (!roomy) problems.add('no column has two empty cells');
  return problems;
}
