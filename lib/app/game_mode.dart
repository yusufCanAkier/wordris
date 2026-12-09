/// The three ways to play. They are not equals: the main mode is the game,
/// the other two are side entries.
enum GameMode {
  /// Turn based; becomes the map levels.
  main(code: 'ana', oldCode: 'sira', title: 'Ana mod'),

  /// Letters fall in real time and speed up.
  endless(code: 'sonsuz', oldCode: 'gercek', title: 'Sonsuz mod'),

  /// Words are picked by hand from a filled board.
  bonus(code: 'bonus', oldCode: 'dokun', title: 'Bonus');

  const GameMode({
    required this.code,
    required this.oldCode,
    required this.title,
  });

  /// Value of the `mod` URL parameter that opens this mode directly.
  final String code;

  /// The value links to the first prototype used; still accepted.
  final String oldCode;
  final String title;

  static GameMode? byCode(String? code) {
    for (final mode in values) {
      if (mode.code == code || mode.oldCode == code) return mode;
    }
    return null;
  }
}
