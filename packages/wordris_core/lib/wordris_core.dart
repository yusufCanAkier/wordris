/// Wordris game core: board, gravity, word detection, chains, scoring,
/// deterministic letter dealing and the three game modes.
///
/// Pure Dart on purpose: no Flutter imports, so the rules can be unit tested,
/// simulated in bulk and ported independently of the presentation layer.
library;

export 'src/board.dart';
export 'src/cell.dart';
export 'src/dictionary.dart';
export 'src/events.dart';
export 'src/language.dart';
export 'src/letter_generator.dart';
export 'src/modes/game_session.dart';
export 'src/modes/realtime_game.dart';
export 'src/modes/tap_select_game.dart';
export 'src/modes/turn_based_game.dart';
export 'src/path_word_finder.dart';
export 'src/resolver.dart';
export 'src/rng.dart';
export 'src/rules.dart';
export 'src/scoring.dart';
export 'src/tile.dart';
export 'src/word_finder.dart';
