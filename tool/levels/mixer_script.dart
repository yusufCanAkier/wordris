// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:wordris_core/wordris_core.dart';

import 'level_files.dart';

// Draws the board of the level that teaches the Mixer (script "mixer") and
// writes it into assets/levels/scripts.<lang>.json:
//
//   layout  a stuck board: no tray letter completes a word anywhere,
//   mixed   the same letters as the first mix leaves them: the first two
//           tray letters complete a word in two columns, and whichever of
//           those moves is made, the other letter still has one.
//
//   dart run tool/levels/mixer_script.dart            tr and en
//   dart run tool/levels/mixer_script.dart --dry      print only
//
// The words are picked by hand below; a speaker of the language reviews
// the result.

/// The level the script belongs to.
const levelId = 4;

/// Per language: the tray, and two words its first two letters complete
/// once the board has been mixed. Both words have three letters; the last
/// two stand on top of a column. The pairs are chosen so that either tray
/// letter makes a word on either column (KUŞ, TUŞ, KAT, TAT).
const plans = {
  'tr': (tray: ['K', 'T', 'N'], words: ['KUŞ', 'TAT']),
  'en': (tray: ['C', 'S', 'D'], words: ['CAT', 'SAP']),
};

/// The columns the two words are completed in.
const wordColumns = [0, 3];

void main(List<String> arguments) {
  final dry = arguments.contains('--dry');
  final level = readLevel(levelId);
  for (final MapEntry(key: code, value: plan) in plans.entries) {
    final language = Language.byCode(code)!;
    final dictionary = readDictionary(language);
    final script = draw(level, language, dictionary, plan.tray, plan.words);
    print('$code layout ${script.layout.join(' / ')}');
    print('$code mixed  ${script.mixed.join(' / ')}');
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
  List<String> tray,
  List<String> words,
) {
  final finder = WordFinder(dictionary, minLength: level.minWordLength);
  final counts = LetterGenerator.countsFromDictionary(language, dictionary);
  // Letters that are common enough, and not the ones the tray brings.
  final pool = [
    for (final letter in language.alphabet)
      if (counts[letter]! >= 5 && !tray.contains(letter)) letter,
  ];
  final rng = SeededRng(levelSeed(level.id, language.code));
  final rows = level.prefillRows;

  int openings(Board board, String letter) {
    var count = 0;
    for (var col = 0; col < board.width; col++) {
      final cell = Cell(col, board.landingRow(col)!);
      board.setTile(cell, Tile(-1, letter));
      if (finder.findThrough(board, cell).isNotEmpty) count++;
      board.setTile(cell, null);
    }
    return count;
  }

  bool leavesSecondMove(Board board) {
    for (final first in [0, 1]) {
      for (var col = 0; col < board.width; col++) {
        final after = board.copy();
        final cell = Cell(col, after.landingRow(col)!);
        after.setTile(cell, Tile(-1, tray[first]));
        if (finder.findThrough(after, cell).isEmpty) continue;
        resolveBoard(after, finder, language);
        if (openings(after, tray[1 - first]) == 0) return false;
      }
    }
    return true;
  }

  Board boardOf(List<String> layout) => Board.fromRows([
    for (var row = rows; row < level.height; row++) '.' * level.width,
    ...layout,
  ]);

  for (var attempt = 0; attempt < 100000; attempt++) {
    // The mixed board: the tails of the two words on top of their columns,
    // anything else around them.
    final cells = [
      for (var row = 0; row < rows; row++)
        [
          for (var col = 0; col < level.width; col++)
            LetterGenerator.weightedLetter(rng, counts, pool),
        ],
    ];
    for (final (index, word) in words.indexed) {
      cells[0][wordColumns[index]] = word.substring(1, 2);
      cells[1][wordColumns[index]] = word.substring(2, 3);
    }
    final mixed = [for (final row in cells) row.join()];
    if (!looksOrdinary(mixed.join().split(''), language)) continue;
    final board = boardOf(mixed);
    if (finder.findClearable(board).isNotEmpty) continue;
    // The planned moves and no others, so that the guidance is not
    // crowded; and a second move after any first one.
    if (openings(board, tray[0]) != 2 ||
        openings(board, tray[1]) != 2 ||
        openings(board, tray[2]) != 0 ||
        !leavesSecondMove(board)) {
      continue;
    }

    // The stuck board: the same letters, most of them elsewhere.
    final letters = mixed.join().split('');
    for (var shuffle = 0; shuffle < 2000; shuffle++) {
      final stuck = List.of(letters);
      rng.shuffle(stuck);
      var moved = 0;
      for (var i = 0; i < letters.length; i++) {
        if (stuck[i] != letters[i]) moved++;
      }
      if (moved * 3 < letters.length * 2) continue;
      final layout = [
        for (var row = 0; row < rows; row++)
          stuck.sublist(row * level.width, (row + 1) * level.width).join(),
      ];
      final before = boardOf(layout);
      if (finder.findClearable(before).isNotEmpty) continue;
      if (tray.any((letter) => openings(before, letter) > 0)) continue;
      return LevelScript(layout: layout, tray: tray, mixed: mixed);
    }
  }
  throw StateError('no board found for ${language.code}');
}

/// A board a level could have dealt: a usual share of vowels, and no
/// letter more than three times.
bool looksOrdinary(List<String> letters, Language language) {
  final vowels = letters.where(language.isVowel).length;
  if (vowels * 5 < letters.length * 2 || vowels * 2 > letters.length) {
    return false;
  }
  final seen = <String, int>{};
  for (final letter in letters) {
    seen[letter] = (seen[letter] ?? 0) + 1;
  }
  return seen.values.every((count) => count <= 3);
}
