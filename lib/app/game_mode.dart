/// The places a link can open directly.
enum GameMode {
  /// The map levels: the game itself.
  main(code: 'ana', oldCode: 'sira'),

  /// Letters fall in real time and speed up.
  endless(code: 'sonsuz', oldCode: 'gercek'),

  /// A bonus round: words are picked by hand from a full board.
  bonus(code: 'bonus', oldCode: 'dokun'),

  /// The map.
  map(code: 'harita', oldCode: 'harita'),

  /// A duel: two sides share a board and a tray.
  duel(code: 'kapisma', oldCode: 'kapisma');

  const GameMode({required this.code, required this.oldCode});

  /// Value of the `mod` URL parameter that opens this mode directly.
  final String code;

  /// The value links to the first prototype used; still accepted.
  final String oldCode;

  static GameMode? byCode(String? code) {
    for (final mode in values) {
      if (mode.code == code || mode.oldCode == code) return mode;
    }
    return null;
  }
}
