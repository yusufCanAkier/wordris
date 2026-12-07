/// A board coordinate. Row 0 is the top row; rows grow downwards, so gravity
/// moves tiles towards higher row indices.
class Cell {
  const Cell(this.col, this.row);

  final int col;
  final int row;

  /// True when [other] touches this cell, diagonals included.
  bool isAdjacentTo(Cell other) {
    final dc = (col - other.col).abs();
    final dr = (row - other.row).abs();
    return (dc <= 1 && dr <= 1) && (dc + dr > 0);
  }

  @override
  bool operator ==(Object other) =>
      other is Cell && other.col == col && other.row == row;

  @override
  int get hashCode => col * 31 + row;

  @override
  String toString() => '($col,$row)';
}
