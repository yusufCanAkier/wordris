// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:wordris_core/wordris_core.dart';

import 'level_files.dart';
import 'mixer_script.dart' show looksOrdinary;

// Draws the board of the level that teaches the wild letter (script "wild")
// and writes it into assets/levels/scripts.<lang>.json:
//
//   layout  the rows the level is dealt, and on top of them two letters
//           side by side that are one letter short of a word,
//   moves   dropping the wild letter next to them, which makes that word
//           and no other.
//
//   dart run tool/levels/wild_script.dart            tr and en
//   dart run tool/levels/wild_script.dart --dry      print only
//
// The two letters are picked by hand below; a speaker of the language
// reviews the result.

/// The level the script belongs to.
const levelId = 17;

/// Per language: the two letters on top of the board, and the tray.
const plans = {
  'tr': (pair: 'KU', tray: ['E', 'T', 'N']),
  'en': (pair: 'CA', tray: ['E', 'S', 'L']),
};

/// The column the wild letter is dropped in: right after the pair.
const wildColumn = 2;

void main(List<String> arguments) {
  final dry = arguments.contains('--dry');
  final level = readLevel(levelId);
  for (final MapEntry(key: code, value: plan) in plans.entries) {
    final language = Language.byCode(code)!;
    final dictionary = readDictionary(language);
    final script = draw(level, language, dictionary, plan.pair, plan.tray);
    print('$code layout ${script.layout.join(' / ')}');
    print('$code word   ${script.moves.single.word}');
    if (dry) continue;
    final file = File('$levelsDirectory/scripts.$code.json');
    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    json[level.script!] = script.toJson();
    file.writeAsStringSync('${encode(json)}\n');
  }
}

LevelScript draw(
  LevelSpec level,
  Language language,
  Dictionary dictionary,
  String pair,
  List<String> tray,
) {
  final finder = WordFinder(dictionary, minLength: level.minWordLength);
  final counts = LetterGenerator.countsFromDictionary(language, dictionary);
  final pool = [
    for (final letter in language.alphabet)
      if (counts[letter]! >= 5) letter,
  ];
  final rng = SeededRng(levelSeed(level.id, language.code));
  final top = pair.padRight(level.width, '.');

  for (var attempt = 0; attempt < 100000; attempt++) {
    final rows = [
      for (var row = 0; row < level.prefillRows; row++)
        [
          for (var col = 0; col < level.width; col++)
            LetterGenerator.weightedLetter(rng, counts, pool),
        ].join(),
    ];
    if (!looksOrdinary(rows.join().split(''), language)) continue;
    final layout = [top, ...rows];
    final board = Board.fromRows([
      for (var row = layout.length; row < level.height; row++)
        '.' * level.width,
      ...layout,
    ]);
    if (finder.findClearable(board).isNotEmpty) continue;

    final script = LevelScript(layout: layout, tray: tray);
    final game = LevelGame(
      level: level,
      language: language,
      dictionary: dictionary,
      script: script,
    );
    // The lesson is about the wild letter: no letter of the tray makes a
    // word before it, so that nothing else is pointed out.
    var crowded = false;
    for (var slot = 0; slot < game.tray.length; slot++) {
      if (MoveAdvisor.completions(game, slot).values.any((w) => w.isNotEmpty)) {
        crowded = true;
      }
    }
    if (crowded) continue;
    game.offerWild();
    final words = MoveAdvisor.completions(game, game.tray.length - 1);
    final made = words[wildColumn] ?? const [];
    if (made.length != 1 || !made.single.startsWith(pair)) continue;
    // The word is cleared and nothing falls into another one.
    final events = game.drop(game.tray.length - 1, wildColumn);
    final cleared = events.whereType<WordsCleared>().toList();
    if (cleared.length != 1 || cleared.single.words.length != 1) continue;
    return LevelScript(
      layout: layout,
      tray: tray,
      moves: [
        ScriptedMove(
          letter: Tile.wildMark,
          column: wildColumn,
          word: made.single,
        ),
      ],
    );
  }
  throw StateError('no board found for ${language.code}');
}
