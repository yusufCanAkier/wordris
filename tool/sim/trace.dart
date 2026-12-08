// ignore_for_file: avoid_print
import 'package:wordris_core/sim.dart';
import 'package:wordris_core/wordris_core.dart';

import '../levels/level_files.dart';

void main(List<String> args) {
  final level = readLevel(int.parse(args[0]));
  final language = Language.byCode(args.length > 1 ? args[1] : 'tr')!;
  final player = Player(language);
  final game = LevelGame(
    level: level,
    language: language,
    dictionary: player.dictionary,
    attempt: 1,
  );
  print(game.board.toRows().join('\n'));
  print(game.board.obstacleCounts);
  final bot = LevelBot(player.fragments, moveCap: 1);
  final rng = SeededRng(5);
  var cap = 1;
  while (!game.isOver && game.moves < 200) {
    final before = game.obstaclesLeft;
    final words = game.words.length;
    LevelBot(player.fragments, moveCap: cap++).play(game, rng);
    if (game.words.length != words || game.moves % 20 == 0) {
      print(
        'move ${game.moves}: words ${game.words.skip(words).toList()} '
        'obstacles $before -> ${game.obstaclesLeft} ${game.board.obstacleCounts} empty ${game.board.emptyCount}',
      );
    }
    if (game.moves % 20 == 0) print(game.board.toRows().join('\n'));
  }
  print('won ${game.isWon} moves ${game.moves}');
  bot.hashCode;
}
