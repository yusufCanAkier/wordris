/// Wordris game core: board, gravity, word detection, chains, scoring,
/// deterministic letter dealing, the game modes, and the levels: their
/// goals, obstacles, starting boards and the progress through them.
///
/// Pure Dart on purpose: no Flutter imports, so the rules can be unit tested,
/// simulated in bulk and ported independently of the presentation layer.
library;

export 'src/board.dart';
export 'src/ad_pacing.dart';
export 'src/advisor.dart';
export 'src/cell.dart';
export 'src/config.dart';
export 'src/days.dart' show calendarDay;
export 'src/dictionary.dart';
export 'src/duel_rival.dart';
export 'src/events.dart';
export 'src/jokers.dart';
export 'src/language.dart';
export 'src/letter_generator.dart';
export 'src/level.dart';
export 'src/level_builder.dart';
export 'src/mixer.dart';
export 'src/modes/bonus_game.dart';
export 'src/modes/duel_game.dart';
export 'src/modes/game_session.dart';
export 'src/modes/level_game.dart';
export 'src/modes/realtime_game.dart';
export 'src/modes/tap_select_game.dart';
export 'src/modes/turn_based_game.dart';
export 'src/path_word_finder.dart';
export 'src/progress.dart';
export 'src/resolver.dart';
export 'src/rng.dart';
export 'src/rules.dart';
export 'src/save.dart';
export 'src/scoring.dart';
export 'src/tile.dart';
export 'src/word_finder.dart';
