/// What a tile is. Everything but [letter] and [wild] is an obstacle a
/// level puts on the board.
enum TileKind {
  /// A plain letter.
  letter,

  /// The wild letter (a joker): it stands for whatever letter makes a word.
  wild,

  /// No letter; splits its row and column. Destroyed when a word clears
  /// next to it.
  stone,

  /// A letter frozen in ice: it splits its row and column until a word
  /// clears next to it, then it is a plain letter.
  ice,

  /// Ice that takes two hits; the first turns it into [ice].
  ice2,

  /// A letter that can be used in words like any other and counts as
  /// cleared once it has been.
  lock,
}

/// A single tile. [id] is unique within a game session and stays with the
/// tile as it moves and as ice breaks, so the presentation layer can animate
/// it.
class Tile {
  const Tile(this.id, this.letter, [this.kind = TileKind.letter]);

  /// A stone; it carries no letter.
  const Tile.stone(this.id) : letter = '', kind = TileKind.stone;

  /// A wild letter; its letter is [wildMark].
  const Tile.wild(this.id) : letter = wildMark, kind = TileKind.wild;

  /// What a wild letter is written as, in tiles and in text rows.
  static const wildMark = '*';

  final int id;

  /// One upper-case letter from the session language's alphabet; empty for a
  /// stone.
  final String letter;

  final TileKind kind;

  bool get isObstacle => kind != TileKind.letter && kind != TileKind.wild;

  bool get isWild => kind == TileKind.wild;

  /// True for the tiles the Mixer moves and the eraser removes: plain
  /// letters and wild letters.
  bool get isFree => kind == TileKind.letter || kind == TileKind.wild;

  /// True when the tile's letter can be part of a word.
  bool get isReadable =>
      kind == TileKind.letter || kind == TileKind.lock || kind == TileKind.wild;

  /// True for tiles a word clearing next to them damages.
  bool get breaksWhenHit =>
      kind == TileKind.stone || kind == TileKind.ice || kind == TileKind.ice2;

  /// The tile after a word cleared next to it: null when it is destroyed.
  /// Tiles that are not damaged that way come back unchanged.
  Tile? hit() => switch (kind) {
    TileKind.stone => null,
    TileKind.ice => Tile(id, letter),
    TileKind.ice2 => Tile(id, letter, TileKind.ice),
    TileKind.letter || TileKind.lock || TileKind.wild => this,
  };

  @override
  bool operator ==(Object other) =>
      other is Tile &&
      other.id == id &&
      other.letter == letter &&
      other.kind == kind;

  @override
  int get hashCode => (id * 31 + letter.hashCode) * 7 + kind.index;

  @override
  String toString() =>
      kind == TileKind.letter ? '$letter#$id' : '$letter#$id(${kind.name})';
}
