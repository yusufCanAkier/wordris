import 'cell.dart';
import 'tile.dart';

/// A tile that changed position, e.g. because of gravity.
class TileMove {
  const TileMove(this.tile, this.from, this.to);

  final Tile tile;
  final Cell from;
  final Cell to;

  @override
  String toString() => '$tile $from->$to';
}

/// The letter grid. Mutable; game modes own one board each.
class Board {
  Board(this.width, this.height)
    : assert(width > 0 && height > 0),
      _cells = List<Tile?>.filled(width * height, null);

  /// Builds a board from text rows (first string is the top row). `.` and
  /// space are empty cells, `#` is a stone, `*` a wild letter. Tile ids are assigned in reading
  /// order starting at [firstId].
  ///
  /// [kinds] marks obstacles: rows of the same shape where `*` is ice, `2`
  /// double ice and `@` a lock; any other character leaves the tile as it
  /// is.
  factory Board.fromRows(
    List<String> rows, {
    int firstId = 1,
    List<String>? kinds,
  }) {
    if (rows.isEmpty) {
      throw ArgumentError('rows must not be empty');
    }
    final width = rows.first.runes.length;
    final board = Board(width, rows.length);
    var id = firstId;
    for (var row = 0; row < rows.length; row++) {
      final letters = rows[row].runes.toList();
      if (letters.length != width) {
        throw ArgumentError('row $row has ${letters.length} cells, not $width');
      }
      for (var col = 0; col < width; col++) {
        final letter = String.fromCharCode(letters[col]);
        if (letter == '.' || letter == ' ') continue;
        if (letter == stoneMark) {
          board.setTile(Cell(col, row), Tile.stone(id++));
          continue;
        }
        if (letter == Tile.wildMark) {
          board.setTile(Cell(col, row), Tile.wild(id++));
          continue;
        }
        final kind = switch (kinds?[row].split('')[col]) {
          '*' => TileKind.ice,
          '2' => TileKind.ice2,
          '@' => TileKind.lock,
          _ => TileKind.letter,
        };
        board.setTile(Cell(col, row), Tile(id++, letter, kind));
      }
    }
    return board;
  }

  /// How a stone is written in text rows.
  static const stoneMark = '#';

  final int width;
  final int height;
  final List<Tile?> _cells;

  bool contains(Cell cell) =>
      cell.col >= 0 && cell.col < width && cell.row >= 0 && cell.row < height;

  Tile? tileAt(Cell cell) => _cells[_index(cell)];

  Tile? at(int col, int row) => tileAt(Cell(col, row));

  bool isEmptyAt(Cell cell) => tileAt(cell) == null;

  /// The letter at ([col], [row]) when it can be part of a word; null for an
  /// empty cell, a stone, ice, and anything outside the board.
  String? letterAt(int col, int row) {
    if (col < 0 || col >= width || row < 0 || row >= height) return null;
    final tile = _cells[row * width + col];
    return tile != null && tile.isReadable ? tile.letter : null;
  }

  void setTile(Cell cell, Tile? tile) => _cells[_index(cell)] = tile;

  Tile? removeTile(Cell cell) {
    final tile = tileAt(cell);
    setTile(cell, null);
    return tile;
  }

  int get tileCount => _cells.where((t) => t != null).length;

  int get emptyCount => _cells.length - tileCount;

  /// Obstacles left on the board, by kind.
  Map<TileKind, int> get obstacleCounts {
    final counts = <TileKind, int>{};
    for (final tile in _cells) {
      if (tile == null || !tile.isObstacle) continue;
      counts[tile.kind] = (counts[tile.kind] ?? 0) + 1;
    }
    return counts;
  }

  int get obstacleCount =>
      _cells.where((t) => t != null && t.isObstacle).length;

  bool get isFull => !_cells.contains(null);

  bool get isEmpty => _cells.every((t) => t == null);

  /// Number of tiles in [col].
  int columnHeight(int col) {
    var count = 0;
    for (var row = 0; row < height; row++) {
      if (at(col, row) != null) count++;
    }
    return count;
  }

  /// The row a tile entering [col] from the top comes to rest in, or null when
  /// the top cell of the column is already taken.
  int? landingRow(int col) => landingRowFrom(col, -1);

  /// Like [landingRow], but for a tile that is currently at [fromRow] and
  /// keeps falling. Pass -1 for a tile that is still above the board.
  int? landingRowFrom(int col, int fromRow) {
    var row = fromRow;
    while (row + 1 < height && at(col, row + 1) == null) {
      row++;
    }
    return row < 0 ? null : row;
  }

  /// Lets every tile fall straight down until it rests on the floor or on
  /// another tile. Returns the tiles that moved, bottom-most first per column.
  List<TileMove> applyGravity() {
    final moves = <TileMove>[];
    for (var col = 0; col < width; col++) {
      var writeRow = height - 1;
      for (var row = height - 1; row >= 0; row--) {
        final tile = at(col, row);
        if (tile == null) continue;
        if (row != writeRow) {
          setTile(Cell(col, row), null);
          setTile(Cell(col, writeRow), tile);
          moves.add(TileMove(tile, Cell(col, row), Cell(col, writeRow)));
        }
        writeRow--;
      }
    }
    return moves;
  }

  /// True when no tile has an empty cell directly below it.
  bool get isSettled {
    for (var col = 0; col < width; col++) {
      var seenEmpty = false;
      for (var row = height - 1; row >= 0; row--) {
        if (at(col, row) == null) {
          seenEmpty = true;
        } else if (seenEmpty) {
          return false;
        }
      }
    }
    return true;
  }

  Iterable<Cell> get occupiedCells sync* {
    for (var row = 0; row < height; row++) {
      for (var col = 0; col < width; col++) {
        if (at(col, row) != null) yield Cell(col, row);
      }
    }
  }

  Board copy() {
    final other = Board(width, height);
    for (var i = 0; i < _cells.length; i++) {
      other._cells[i] = _cells[i];
    }
    return other;
  }

  /// Text rows, top row first, `.` for empty cells and `#` for stones.
  /// Inverse of [Board.fromRows] apart from tile ids and obstacle kinds.
  List<String> toRows() => [
    for (var row = 0; row < height; row++)
      [
        for (var col = 0; col < width; col++)
          switch (at(col, row)) {
            null => '.',
            Tile(kind: TileKind.stone) => stoneMark,
            final tile => tile.letter,
          },
      ].join(),
  ];

  @override
  String toString() => toRows().join('\n');

  int _index(Cell cell) {
    if (!contains(cell)) {
      throw RangeError('cell $cell is outside a ${width}x$height board');
    }
    return cell.row * width + cell.col;
  }
}
