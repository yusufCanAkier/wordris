import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

void main() {
  group('Board', () {
    test('fromRows and toRows round-trip', () {
      final rows = ['....', '.A..', 'KEDİ'];
      final board = Board.fromRows(rows);
      expect(board.width, 4);
      expect(board.height, 3);
      expect(board.toRows(), rows);
      expect(board.at(3, 2)!.letter, 'İ');
      expect(board.tileCount, 5);
    });

    test('fromRows assigns unique ids in reading order', () {
      final board = Board.fromRows(['AB', 'CD'], firstId: 10);
      expect(board.at(0, 0)!.id, 10);
      expect(board.at(1, 0)!.id, 11);
      expect(board.at(0, 1)!.id, 12);
      expect(board.at(1, 1)!.id, 13);
    });

    test('fromRows rejects ragged rows', () {
      expect(() => Board.fromRows(['AB', 'C']), throwsArgumentError);
    });

    test('landingRow is the lowest free cell of a column', () {
      final board = Board.fromRows(['..X', '..X', '.AX']);
      expect(board.landingRow(0), 2);
      expect(board.landingRow(1), 1);
      expect(board.landingRow(2), isNull);
    });

    test('landingRowFrom continues from the current row', () {
      final board = Board.fromRows(['...', '...', '.A.', '.B.']);
      expect(board.landingRowFrom(1, 0), 1);
      expect(board.landingRowFrom(0, 1), 3);
      expect(board.landingRowFrom(0, 3), 3);
    });

    test('applyGravity compacts columns and reports moves', () {
      final board = Board.fromRows(['A.C', '...', 'B..', '...']);
      final a = board.at(0, 0)!;
      final b = board.at(0, 2)!;
      final c = board.at(2, 0)!;

      final moves = board.applyGravity();

      expect(board.toRows(), ['...', '...', 'A..', 'B.C']);
      expect(board.isSettled, isTrue);
      expect(moves.map((m) => m.tile), unorderedEquals([a, b, c]));
      final moveOfA = moves.firstWhere((m) => m.tile == a);
      expect(moveOfA.from, const Cell(0, 0));
      expect(moveOfA.to, const Cell(0, 2));
    });

    test('applyGravity on a settled board moves nothing', () {
      final board = Board.fromRows(['...', 'A..', 'BC.']);
      expect(board.applyGravity(), isEmpty);
    });

    test('isSettled detects floating tiles', () {
      expect(Board.fromRows(['A', '.']).isSettled, isFalse);
      expect(Board.fromRows(['.', 'A']).isSettled, isTrue);
    });

    test('isFull and columnHeight', () {
      final board = Board.fromRows(['A.', 'BC']);
      expect(board.isFull, isFalse);
      expect(board.columnHeight(0), 2);
      expect(board.columnHeight(1), 1);
      board.setTile(const Cell(1, 0), const Tile(99, 'Z'));
      expect(board.isFull, isTrue);
    });

    test('copy is independent', () {
      final board = Board.fromRows(['A.']);
      final copy = board.copy()..setTile(const Cell(1, 0), const Tile(5, 'B'));
      expect(board.toRows(), ['A.']);
      expect(copy.toRows(), ['AB']);
    });

    test('out-of-range access throws', () {
      final board = Board(2, 2);
      expect(() => board.tileAt(const Cell(2, 0)), throwsRangeError);
      expect(board.contains(const Cell(-1, 0)), isFalse);
    });
  });

  group('Cell', () {
    test('adjacency includes diagonals but not the cell itself', () {
      const cell = Cell(2, 2);
      expect(cell.isAdjacentTo(const Cell(3, 3)), isTrue);
      expect(cell.isAdjacentTo(const Cell(2, 1)), isTrue);
      expect(cell.isAdjacentTo(const Cell(2, 2)), isFalse);
      expect(cell.isAdjacentTo(const Cell(4, 2)), isFalse);
    });
  });
}
