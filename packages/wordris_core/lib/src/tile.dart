/// A single letter tile. [id] is unique within a game session and stays with
/// the tile as it moves, so the presentation layer can animate it.
class Tile {
  const Tile(this.id, this.letter);

  final int id;

  /// One upper-case letter from the session language's alphabet.
  final String letter;

  @override
  bool operator ==(Object other) =>
      other is Tile && other.id == id && other.letter == letter;

  @override
  int get hashCode => id * 31 + letter.hashCode;

  @override
  String toString() => '$letter#$id';
}
