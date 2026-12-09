import 'package:test/test.dart';
import 'package:wordris_core/wordris_core.dart';

final english = Language.english;
final turkish = Language.turkish;

final words = Dictionary(const [
  'CAT', 'CATS', 'DOG', 'SUN', 'ART', 'TEA', 'EAT', 'ATE', 'RAT', 'TAR', //
  'EAR', 'ERA', 'ARE', 'SEA', 'SET', 'TEN', 'NET', 'ONE', 'TOE', 'OAT',
  'RAN', 'TAN', 'ANT', 'NOT', 'TON', 'SIT', 'ITS', 'TIE', 'LIE', 'OIL',
  'LOT', 'LET', 'RED', 'END', 'DEN', 'AND', 'SAD', 'ADS', 'ROD', 'NOD',
  'STAR', 'RATS', 'TEAR', 'RATE', 'EARN', 'NEAR', 'SEAT', 'EAST', 'NOTE',
  'TONE', 'LINE', 'TILE', 'LOST', 'SLOT', 'REST', 'NEST', 'SENT', 'TENS',
  'STONE', 'NOTES', 'LATER', 'ALERT', 'TRAIN', 'LEARN', 'SNARE', 'EARNS',
]);

LevelSpec spec({
  int id = 20,
  int width = 6,
  int height = 8,
  int prefillRows = 3,
  List<ObstacleGroup> obstacles = const [],
  List<Goal> goals = const [WordsGoal(5)],
  double assist = 0,
  int minWordLength = 3,
  Map<String, StarThresholds> stars = const {},
  Map<String, int> layout = const {},
}) => LevelSpec(
  id: id,
  kind: LevelKind.normal,
  width: width,
  height: height,
  prefillRows: prefillRows,
  obstacles: obstacles,
  goals: goals,
  assist: assist,
  minWordLength: minWordLength,
  stars: stars,
  layout: layout,
);

/// A level game on a hand-drawn board that deals [tray] first. The level
/// takes the size of the drawing.
LevelGame play(
  LevelSpec level,
  List<String> rows, {
  List<String>? kinds,
  List<String> tray = const [],
  Language? language,
  Dictionary? dictionary,
  double assistBonus = 0,
  int attempt = 1,
}) => LevelGame(
  level: LevelSpec(
    id: level.id,
    kind: level.kind,
    width: rows.first.length,
    height: rows.length,
    goals: level.goals,
    obstacles: level.obstacles,
    assist: level.assist,
    minWordLength: level.minWordLength,
    stars: level.stars,
  ),
  language: language ?? english,
  dictionary: dictionary ?? words,
  script: LevelScript(tray: tray),
  startingBoard: Board.fromRows(rows, kinds: kinds),
  assistBonus: assistBonus,
  attempt: attempt,
);

Map<TileKind, int> kindsOn(Board board) {
  final counts = <TileKind, int>{};
  for (final cell in board.occupiedCells) {
    final kind = board.tileAt(cell)!.kind;
    counts[kind] = (counts[kind] ?? 0) + 1;
  }
  return counts;
}

void main() {
  final finder = WordFinder(words);

  group('obstacles', () {
    test('a stone splits the row it stands in', () {
      final board = Board.fromRows(['CA#T', 'CAT#']);
      final found = finder.findAll(board);
      expect(found.map((word) => word.word), ['CAT']);
      expect(found.single.cells.first, const Cell(0, 1));
    });

    test('a stone splits the column it stands in', () {
      final board = Board.fromRows(['C', 'A', '#', 'T']);
      expect(finder.findAll(board), isEmpty);
    });

    test('an iced letter cannot be read', () {
      for (final mark in ['*', '2']) {
        final board = Board.fromRows(['CAT'], kinds: ['.$mark.']);
        expect(finder.findAll(board), isEmpty, reason: mark);
      }
    });

    test('a locked letter reads like any other and goes with its word', () {
      final board = Board.fromRows(['....', 'CATX'], kinds: ['....', '.@..']);
      final result = resolveBoard(board, finder, english);

      expect(result.words, ['CAT']);
      expect(result.obstaclesCleared, 1);
      expect(result.obstacleHits, 1);
      expect(board.toRows(), ['....', '...X']);
      expect(board.obstacleCount, 0);
    });

    test('a word clearing next to a stone destroys it', () {
      final board = Board.fromRows(['....', 'CAT#']);
      final result = resolveBoard(board, finder, english);

      final hit = result.events.whereType<ObstaclesHit>().single.hits.single;
      expect(hit.cell, const Cell(3, 1));
      expect(hit.before.kind, TileKind.stone);
      expect(hit.after, isNull);
      expect(hit.cleared, isTrue);
      expect(result.obstaclesCleared, 1);
      expect(board.isEmpty, isTrue);
    });

    test('a word clearing next to ice frees the letter, which stays', () {
      final board = Board.fromRows(['....', 'CATX'], kinds: ['....', '...*']);
      final iced = board.at(3, 1)!;
      final result = resolveBoard(board, finder, english);

      final hit = result.events.whereType<ObstaclesHit>().single.hits.single;
      expect(hit.after, Tile(iced.id, 'X'));
      expect(hit.cleared, isTrue);
      expect(board.at(3, 1), Tile(iced.id, 'X'));
      expect(result.obstaclesCleared, 1);
    });

    test('double ice takes two words', () {
      final board = Board.fromRows(['....', 'CATX'], kinds: ['....', '...2']);
      final iced = board.at(3, 1)!;
      final first = resolveBoard(board, finder, english);

      expect(board.at(3, 1), Tile(iced.id, 'X', TileKind.ice));
      expect(first.obstacleHits, 1);
      expect(first.obstaclesCleared, 0);
      expect(
        first.events.whereType<ObstaclesHit>().single.hits.single.cleared,
        isFalse,
      );

      for (final (index, letter) in ['C', 'A', 'T'].indexed) {
        board.setTile(Cell(index, 1), Tile(100 + index, letter));
      }
      final second = resolveBoard(board, finder, english);
      expect(board.at(3, 1), Tile(iced.id, 'X'));
      expect(second.obstaclesCleared, 1);
    });

    test('an obstacle is damaged once per step, however many cleared '
        'letters touch it', () {
      // CAT along the top and ART down the middle clear together; the
      // double ice touches the C above it and the R beside it.
      final board = Board.fromRows(
        ['CAT', 'XR.', '.T.'],
        kinds: ['...', '2..', '...'],
      );
      final result = resolveBoard(board, finder, english);

      expect(result.words, unorderedEquals(['CAT', 'ART']));
      expect(result.chains, 1);
      expect(result.obstacleHits, 1);
      expect(kindsOn(board), {TileKind.ice: 1});
    });

    test('a letter freed from ice can complete a word in the next step', () {
      final board = Board.fromRows(['.CAT', 'SUN.'], kinds: ['....', '.*..']);
      final result = resolveBoard(board, finder, english);

      expect(result.words, ['CAT', 'SUN']);
      expect(result.chains, 2);
      // CAT 5 x1, SUN 3 x2.
      expect(result.score, 5 + 3 * 2);
      expect(board.isEmpty, isTrue);
    });

    test('obstacles fall like letters', () {
      final board = Board.fromRows(
        ['#...', 'Q...', 'X...', 'CAT.'],
        kinds: ['....', '*...', '....', '....'],
      );
      resolveBoard(board, finder, english);

      expect(board.toRows(), ['....', '#...', 'Q...', 'X...']);
      expect(board.at(0, 1)!.kind, TileKind.stone);
      expect(board.at(0, 2)!.kind, TileKind.ice);
    });

    test('only the neighbours of cleared letters are damaged', () {
      final board = Board.fromRows(['#....', '#CAT#', '.#.#.']);
      resolveBoard(board, finder, english);
      // The two beside the word and the two under its ends go; the one in
      // the corner above touches no cleared letter, stays and falls.
      expect(board.obstacleCount, 1);
      expect(board.at(0, 2)!.kind, TileKind.stone);
    });
  });

  group('goals', () {
    test('a words goal counts every cleared word', () {
      final game = play(
        spec(goals: const [WordsGoal(2)]),
        ['......', 'CA.SU.'],
        tray: ['T', 'N', 'X'],
        dictionary: Dictionary(const ['CAT', 'SUN']),
      );

      game.drop(0, 2);
      expect(game.progress.single.current, 1);
      expect(game.isWon, isFalse);
      expect(game.isOver, isFalse);

      final events = game.drop(game.tray.indexWhere((t) => t.letter == 'N'), 5);
      expect(events.whereType<GoalsCompleted>(), hasLength(1));
      expect(events.whereType<GameEnded>(), isEmpty);
      expect(game.isWon, isTrue);
      expect(game.isOver, isTrue);
      expect(game.isLost, isFalse);
      expect(game.goalFraction, 1);
    });

    test('a score goal counts raw points', () {
      // CAT is worth 5.
      final short = play(
        spec(goals: const [ScoreGoal(5)]),
        ['......', 'CA....'],
        tray: ['T'],
        language: turkish,
        dictionary: Dictionary(const ['CAT']),
      );
      short.drop(0, 2);
      expect(short.isWon, isTrue);

      final more = play(
        spec(goals: const [ScoreGoal(60)]),
        ['......', 'CA....'],
        tray: ['T'],
      );
      more.drop(0, 2);
      expect(more.isWon, isFalse);
      expect(more.progress.single.current, 5);
      expect(more.progress.single.fraction, closeTo(5 / 56, 1e-9));
    });

    test('a score goal is scaled per language', () {
      expect(const ScoreGoal(100).pointsFor('tr'), 100);
      expect(const ScoreGoal(100).pointsFor('en'), 93);
      expect(const ScoreGoal(60).pointsFor('en'), 56);
    });

    test('a long-word goal counts only words that are long enough', () {
      final game = play(
        spec(goals: const [LongWordsGoal(1, 4)]),
        ['.......', 'CA.STA.'],
        tray: ['T', 'R'],
        dictionary: Dictionary(const ['CAT', 'STAR']),
      );

      game.drop(0, 2);
      expect(game.words, ['CAT']);
      expect(game.isWon, isFalse);
      expect(game.progress.single.current, 0);
      expect(game.shortWordsWhileLongWanted, 1);

      game.drop(game.tray.indexWhere((t) => t.letter == 'R'), 6);
      expect(game.words, ['CAT', 'STAR']);
      expect(game.progress.single.current, 1);
      expect(game.isWon, isTrue);
    });

    test('a long word completes a long-word goal', () {
      final game = play(
        spec(goals: const [LongWordsGoal(1, 4)]),
        ['......', 'STA...'],
        tray: ['R'],
      );
      game.drop(0, 3);
      expect(game.words, ['STAR']);
      expect(game.isWon, isTrue);
    });

    test('an obstacle goal is met when the board holds none', () {
      final game = play(
        spec(
          goals: const [ObstaclesGoal()],
          obstacles: const [
            ObstacleGroup(TileKind.stone, 2, ObstaclePattern.base),
          ],
        ),
        ['......', 'CA.#X#'],
        tray: ['T', 'Q'],
      );
      expect(game.progress.single.target, 2);

      game.drop(0, 2);
      expect(game.progress.single.current, 1);
      expect(game.obstaclesLeft, 1);
      expect(game.isWon, isFalse);
    });

    test('locks, ice and stones all count for an obstacle goal', () {
      final game = play(
        spec(goals: const [ObstaclesGoal()]),
        ['......', 'CA.#..', 'XXXQXX'],
        kinds: ['......', '.@....', '...*..'],
        tray: ['T'],
      );
      expect(game.progress.single.target, 3);

      // CAT takes its lock with it, breaks the stone beside the T; the
      // ice is not next to a cleared letter.
      game.drop(0, 2);
      expect(game.progress.single.current, 2);
      expect(game.isWon, isFalse);
    });

    test('a level with two goals needs both', () {
      final game = play(
        spec(goals: const [WordsGoal(1), ObstaclesGoal()]),
        ['......', 'CA....', 'XXDO.#'],
        tray: ['T', 'G'],
      );

      game.drop(0, 2);
      expect(game.progress.map((goal) => goal.done), [true, false]);
      expect(game.isWon, isFalse);
      expect(game.goalFraction, 0.5);

      // DOG clears beside the stone.
      game.drop(game.tray.indexWhere((t) => t.letter == 'G'), 4);
      expect(game.isWon, isTrue);
    });

    test('a level that asks for four letters does not clear three', () {
      final game = play(
        spec(minWordLength: 4, goals: const [WordsGoal(1)]),
        ['......', 'CA....'],
        tray: ['T', 'S'],
      );

      game.drop(0, 2);
      expect(game.words, isEmpty);
      expect(game.board.toRows().last, 'CAT...');

      game.drop(game.tray.indexWhere((t) => t.letter == 'S'), 3);
      expect(game.words, ['CATS']);
      expect(game.isWon, isTrue);
    });
  });

  group('evenColumns', () {
    test('spreads columns as the design lists them', () {
      expect(evenColumns(2, 6), [1, 4]);
      expect(evenColumns(3, 6), [1, 3, 5]);
      expect(evenColumns(4, 6), [0, 2, 3, 5]);
      expect(evenColumns(1, 6), [3]);
      expect(evenColumns(6, 6), [0, 1, 2, 3, 4, 5]);
      expect(evenColumns(1, 5), [2]);
      expect(evenColumns(2, 5), [1, 3]);
      expect(evenColumns(3, 7), [1, 3, 5]);
    });
  });

  group('level board', () {
    Board build(LevelSpec level, [Language? language]) =>
        buildLevelBoard(level, language ?? english, words);

    test('fills the bottom rows and has no word ready to clear', () {
      for (var id = 1; id <= 40; id++) {
        final board = build(spec(id: id, prefillRows: 4));
        expect(board.tileCount, 24, reason: 'level $id');
        expect(board.isSettled, isTrue);
        expect(board.at(0, 3), isNull);
        expect(board.at(0, 4), isNotNull);
        expect(finder.findAll(board), isEmpty, reason: 'level $id');
      }
    });

    test('the same level in the same language starts the same', () {
      final level = spec(
        obstacles: const [
          ObstacleGroup(TileKind.stone, 3, ObstaclePattern.base),
          ObstacleGroup(TileKind.ice, 2, ObstaclePattern.buried),
        ],
      );
      expect(build(level).toRows(), build(level).toRows());
      expect(build(level).toRows(), isNot(build(spec(id: 21)).toRows()));
      expect(
        buildLevelBoard(level, turkish, words).toRows(),
        isNot(build(level).toRows()),
      );
    });

    test('the board is the same on every platform', () {
      // Worked out once on the Dart VM; the browser has to agree.
      expect(levelSeed(20, 'en'), levelSeed(20, 'en'));
      expect(levelSeed(1, 'tr'), isNot(levelSeed(1, 'en')));
      expect(levelSeed(20, 'tr'), 2168387164);
      expect(levelSeed(20, 'en', 3), 3407937586);
      expect(attemptSeed(20, 'tr', 2), 1718019728);
      expect(build(spec()).toRows(), [
        '......',
        '......',
        '......',
        '......',
        '......',
        'HONUDE',
        'AOEFAE',
        'DMNEIT',
      ]);
    });

    test('a layout number picks another board for the same level', () {
      final boards = {
        for (var layout = 0; layout < 6; layout++)
          build(spec(layout: {'en': layout})).toRows().join('/'),
      };
      expect(boards, hasLength(6));
      // A number given for another language changes nothing.
      expect(
        build(spec(layout: const {'tr': 4})).toRows(),
        build(spec()).toRows(),
      );
    });

    test('base obstacles sit on the floor, evenly spread', () {
      final board = build(
        spec(
          obstacles: const [
            ObstacleGroup(TileKind.stone, 3, ObstaclePattern.base),
          ],
        ),
      );
      for (final col in [1, 3, 5]) {
        expect(board.at(col, 7)!.kind, TileKind.stone);
      }
      expect(board.obstacleCount, 3);
      expect(board.tileCount, 18);
    });

    test('more base obstacles than columns start a second row', () {
      final board = build(
        spec(
          obstacles: const [
            ObstacleGroup(TileKind.stone, 8, ObstaclePattern.base),
          ],
        ),
      );
      for (var col = 0; col < 6; col++) {
        expect(board.at(col, 7)!.kind, TileKind.stone);
      }
      expect(board.at(1, 6)!.kind, TileKind.stone);
      expect(board.at(4, 6)!.kind, TileKind.stone);
      expect(board.obstacleCount, 8);
    });

    test('top obstacles sit on top of the letters', () {
      final board = build(
        spec(
          prefillRows: 2,
          obstacles: const [
            ObstacleGroup(TileKind.ice, 2, ObstaclePattern.top),
          ],
        ),
      );
      for (final col in [1, 4]) {
        expect(board.columnHeight(col), 3);
        expect(board.at(col, 5)!.kind, TileKind.ice);
      }
      expect(board.tileCount, 14);
    });

    test('column obstacles stand three high', () {
      final board = build(
        spec(
          obstacles: const [
            ObstacleGroup(TileKind.stone, 6, ObstaclePattern.column),
          ],
        ),
      );
      for (final col in [1, 4]) {
        for (final row in [5, 6, 7]) {
          expect(board.at(col, row)!.kind, TileKind.stone);
        }
      }
      expect(board.obstacleCount, 6);
    });

    test('buried obstacles replace letters and never touch each other', () {
      for (var id = 1; id <= 60; id++) {
        final level = spec(
          id: id,
          prefillRows: 4,
          obstacles: const [
            ObstacleGroup(TileKind.ice, 3, ObstaclePattern.buried),
            ObstacleGroup(TileKind.lock, 3, ObstaclePattern.buried),
          ],
        );
        final board = build(level);
        expect(board.tileCount, 24);
        expect(kindsOn(board)[TileKind.ice], 3);
        expect(kindsOn(board)[TileKind.lock], 3);
        expect(checkLevelBoard(level, board), isEmpty);

        // Within a group no two are neighbours.
        for (final kind in [TileKind.ice, TileKind.lock]) {
          final cells = [
            for (final cell in board.occupiedCells)
              if (board.tileAt(cell)!.kind == kind) cell,
          ];
          for (final a in cells) {
            for (final b in cells) {
              if (a == b) continue;
              expect(
                (a.col - b.col).abs() + (a.row - b.row).abs(),
                greaterThan(1),
                reason: 'level $id, ${kind.name}',
              );
            }
          }
        }
      }
    });

    test('locks carry common letters only', () {
      for (final language in [english, turkish]) {
        for (var id = 1; id <= 30; id++) {
          final board = buildLevelBoard(
            spec(
              id: id,
              obstacles: const [
                ObstacleGroup(TileKind.lock, 4, ObstaclePattern.buried),
              ],
            ),
            language,
            words,
          );
          for (final cell in board.occupiedCells) {
            final tile = board.tileAt(cell)!;
            if (tile.kind == TileKind.lock) {
              expect(language.lockPool, contains(tile.letter));
            }
          }
        }
      }
    });

    test('a hand-drawn layout is placed as drawn', () {
      final board = buildLevelBoard(
        spec(width: 5, height: 6, prefillRows: 1),
        english,
        words,
        script: const LevelScript(layout: ['...X.', 'CA.T?']),
      );
      expect(board.toRows().sublist(0, 4), everyElement('.....'));
      expect(board.toRows()[4], '...X.');
      expect(board.toRows()[5], startsWith('CA.T'));
      expect(board.at(4, 5), isNotNull);
    });

    test('a layout that leaves a letter hanging is refused', () {
      expect(
        () => buildLevelBoard(
          spec(width: 5, height: 6),
          english,
          words,
          script: const LevelScript(layout: ['X....', '.ABCD']),
        ),
        throwsA(isA<LevelLayoutException>()),
      );
    });

    test('a layout that starts with a word is refused', () {
      expect(
        () => buildLevelBoard(
          spec(width: 5, height: 6),
          english,
          words,
          script: const LevelScript(layout: ['CAT..']),
        ),
        throwsA(isA<LevelLayoutException>()),
      );
    });

    test('a board that leaves no room is reported', () {
      final level = spec(width: 3, height: 3);
      expect(checkLevelBoard(level, Board.fromRows(['.X.', 'XXX', 'XXX'])), [
        'no column has two empty cells',
      ]);
      expect(checkLevelBoard(level, Board.fromRows(['...', '...', 'X#X'])), [
        '1 obstacles on the board, 0 asked for',
      ]);
    });
  });

  group('level file', () {
    test('survives a round trip through JSON', () {
      final level = LevelSpec(
        id: 47,
        kind: LevelKind.boss,
        width: 6,
        height: 8,
        prefillRows: 4,
        obstacles: const [
          ObstacleGroup(TileKind.ice2, 3, ObstaclePattern.buried),
          ObstacleGroup(TileKind.stone, 2, ObstaclePattern.top),
        ],
        goals: const [ObstaclesGoal(), LongWordsGoal(3, 4)],
        assist: 0.25,
        minWordLength: 4,
        guide: GuideLevel.idle,
        stars: const {
          'tr': StarThresholds(three: 30, two: 44),
          'en': StarThresholds(three: 28, two: 41),
        },
        layout: const {'tr': 2, 'en': 7},
        template: 'Z-engel',
      );
      final copy = LevelSpec.fromJson(level.toJson());

      expect(copy.toJson(), level.toJson());
      expect(copy.kind, LevelKind.boss);
      expect(copy.obstacleCount, 5);
      expect(copy.hasObstacleGoal, isTrue);
      expect(copy.longWordLength, 4);
      expect(copy.starsFor('tr'), const StarThresholds(three: 30, two: 44));
      expect(copy.layoutFor('en'), 7);
      expect(copy.layoutFor('de'), 0);
    });

    test('refuses a level without a goal, or with three', () {
      Map<String, Object?> withGoals(int count) => {
        ...spec().toJson(),
        'goals': [for (var i = 0; i < count; i++) const WordsGoal(3).toJson()],
      };
      expect(() => LevelSpec.fromJson(withGoals(0)), throwsFormatException);
      expect(() => LevelSpec.fromJson(withGoals(3)), throwsFormatException);
      expect(LevelSpec.fromJson(withGoals(2)).goals, hasLength(2));
    });
  });

  group('stars', () {
    const thresholds = StarThresholds(three: 10, two: 15);

    test('follow the move count', () {
      expect(thresholds.starsFor(8), 3);
      expect(thresholds.starsFor(10), 3);
      expect(thresholds.starsFor(11), 2);
      expect(thresholds.starsFor(15), 2);
      expect(thresholds.starsFor(16), 1);
      expect(thresholds.starsFor(400), 1);
    });

    test('an attempt that used continue earns two at most', () {
      expect(thresholds.starsFor(8, continued: true), 2);
      expect(thresholds.starsFor(12, continued: true), 2);
      expect(thresholds.starsFor(16, continued: true), 1);
    });

    test('a game reports the stars won and the stars still in reach', () {
      final game = play(
        spec(
          goals: const [WordsGoal(1)],
          stars: const {'en': StarThresholds(three: 2, two: 3)},
        ),
        ['......', 'CA....'],
        tray: ['X', 'Q', 'Z', 'T'],
      );
      expect(game.stars, isNull);
      expect(game.starsInReach, 3);

      game.drop(0, 5);
      expect(game.starsInReach, 3);
      game.drop(game.tray.indexWhere((t) => t.letter == 'Q'), 5);
      expect(game.starsInReach, 2);
      game.drop(game.tray.indexWhere((t) => t.letter == 'T'), 2);
      expect(game.isWon, isTrue);
      expect(game.moves, 3);
      expect(game.stars, 2);
    });

    test('a level without thresholds for the language gives one star', () {
      final game = play(
        spec(goals: const [WordsGoal(1)]),
        ['......', 'CA....'],
        tray: ['T'],
      );
      game.drop(0, 2);
      expect(game.stars, 1);
    });
  });

  group('losing a level', () {
    // Two columns, three high: five letters in, one cell free.
    LevelGame nearlyFull({int id = 20, List<String> tray = const ['Q']}) =>
        play(spec(id: id, width: 2, height: 3, goals: const [WordsGoal(9)]), [
          'X.',
          'XX',
          'XX',
        ], tray: tray);

    test('a full board without the goal loses the level', () {
      final game = nearlyFull();
      final events = game.drop(0, 1);

      expect((events.last as GameEnded).reason, GameOverReason.boardFull);
      expect(game.isLost, isTrue);
      expect(game.isWon, isFalse);
      expect(game.stars, isNull);
      expect(game.canContinue, isTrue);
    });

    test('continue makes room, deals afresh and keeps the count', () {
      final game = nearlyFull();
      game.drop(0, 1);
      final events = game.continueAfterLoss();

      expect(game.isOver, isFalse);
      expect(game.continued, isTrue);
      expect(game.moves, 1);
      expect(events.whereType<TilesRemoved>().single.removed, hasLength(4));
      expect(events.whereType<TrayDealt>(), hasLength(1));
      expect(game.board.tileCount, 2);
      expect(game.board.isSettled, isTrue);
      expect(game.tray, hasLength(game.rules.traySize));
    });

    group('continue deals a letter that helps', () {
      // No word on the board and no vowel. Once the continue has taken two
      // letters off each column, an A on the first one reads AŞK downwards.
      LevelGame lost(int attempt, List<String> tray) {
        final game = play(
          spec(goals: const [WordsGoal(1)]),
          ['.....', 'BCDFG', 'ŞDFGB', 'KFGBC', 'CGBCD', 'BBCDF'],
          tray: tray,
          language: turkish,
          dictionary: Dictionary(const ['AŞK']),
          attempt: attempt,
        );
        for (var column = 0; column < 5; column++) {
          game.drop(0, column);
        }
        expect(game.isLost, isTrue);
        return game;
      }

      List<String> letters(LevelGame game) => [
        for (final tile in game.tray) tile.letter,
      ];

      test('after a run of vowels, when only a vowel helps', () {
        // The board holds consonants only, so the letters dealt on the way
        // to the loss are vowels: the vowel band asks for a consonant next.
        for (var attempt = 1; attempt <= 12; attempt++) {
          final game = lost(attempt, ['B', 'C', 'D']);
          game.continueAfterLoss();

          expect(letters(game), contains('A'), reason: 'attempt $attempt');
          expect(game.generator.helpfulLetters(game.board, game.finder), ['A']);
        }
      });

      test('whatever the old tray held', () {
        // The A waits in the tray through the loss; it is dealt out with
        // the rest and must not count as "already in the hand".
        for (var attempt = 1; attempt <= 12; attempt++) {
          final game = lost(attempt, ['B', 'A', 'D', 'F', 'G', 'B', 'C', 'D']);
          expect(letters(game)[1], 'A');
          game.continueAfterLoss();

          expect(letters(game), contains('A'), reason: 'attempt $attempt');
          // One helpful letter is enough: the rest of the tray is ordinary.
          expect(letters(game).where((letter) => letter == 'A'), hasLength(1));
        }
      });
    });

    test('continue works once per attempt', () {
      final game = nearlyFull();
      game.drop(0, 1);
      game.continueAfterLoss();
      for (var move = 0; move < 4; move++) {
        game.drop(0, game.canDrop(0) ? 0 : 1);
      }

      expect(game.isLost, isTrue);
      expect(game.canContinue, isFalse);
      expect(game.continueAfterLoss(), isEmpty);
      expect(game.isLost, isTrue);
    });

    test('continue leaves obstacles where they are', () {
      final game = play(
        spec(width: 2, height: 3, goals: const [WordsGoal(9)]),
        ['#.', 'XX', 'XX'],
        tray: ['Q'],
      );
      game.drop(0, 1);
      game.continueAfterLoss();
      expect(game.board.obstacleCount, 1);
    });

    test('nothing to continue while the game is on or won', () {
      final game = nearlyFull();
      expect(game.canContinue, isFalse);
      expect(game.continueAfterLoss(), isEmpty);
    });

    test('the first three levels cannot be lost', () {
      for (var id = 1; id <= 3; id++) {
        final game = nearlyFull(id: id);
        expect(game.unlosable, isTrue);
        final events = game.drop(0, 1);

        expect(events.whereType<GameEnded>(), isEmpty, reason: 'level $id');
        expect(events.whereType<TilesRemoved>().single.removed, hasLength(2));
        expect(game.isOver, isFalse);
        expect(game.board.tileCount, 4);
      }
      expect(nearlyFull(id: 4).unlosable, isFalse);
    });

    test('a restart keeps the board and deals other letters', () {
      LevelGame attempt(int number) => LevelGame(
        level: spec(),
        language: english,
        dictionary: words,
        attempt: number,
      );
      final first = attempt(1);
      final again = attempt(1);
      final second = attempt(2);

      expect(second.board.toRows(), first.board.toRows());
      List<String> dealt(LevelGame game) {
        final letters = <String>[];
        for (var move = 0; move < 12 && !game.isOver; move++) {
          letters.addAll(game.tray.map((tile) => tile.letter));
          game.drop(0, move % 6);
        }
        return letters;
      }

      final firstLetters = dealt(first);
      expect(dealt(again), firstLetters);
      expect(dealt(second), isNot(firstLetters));
    });
  });

  group('help with the goal', () {
    test('grows after repeated losses, up to a limit', () {
      expect(GameConfig.ddaFor(0), 0);
      expect(GameConfig.ddaFor(1), 0);
      expect(GameConfig.ddaFor(2), closeTo(0.05, 1e-9));
      expect(GameConfig.ddaFor(3), closeTo(0.10, 1e-9));
      expect(GameConfig.ddaFor(4), closeTo(0.15, 1e-9));
      expect(GameConfig.ddaFor(12), closeTo(0.15, 1e-9));
    });

    test('the level, the language and the losses add up', () {
      LevelGame game(Language language, double assist, double bonus) => play(
        spec(assist: assist),
        ['......', 'CA....'],
        language: language,
        assistBonus: bonus,
      );
      expect(game(turkish, 0.25, 0).rules.assistChance, closeTo(0.25, 1e-9));
      expect(game(turkish, 0.25, 0.1).rules.assistChance, closeTo(0.35, 1e-9));
      expect(game(english, 0.25, 0).rules.assistChance, closeTo(0.15, 1e-9));
      expect(game(english, 0.05, 0).rules.assistChance, 0);
      expect(game(turkish, 0.95, 0.15).rules.assistChance, 1);
    });

    test('with full assist a letter that hits an obstacle comes first', () {
      // T completes CAT beside the stone; N completes SUN far from it.
      for (var attempt = 1; attempt <= 20; attempt++) {
        final game = play(
          spec(assist: 1, goals: const [ObstaclesGoal()]),
          ['.......', 'CA.#.SU'],
          dictionary: Dictionary(const ['CAT', 'SUN']),
          attempt: attempt,
        );
        expect(
          game.tray.map((tile) => tile.letter),
          contains('T'),
          reason: 'attempt $attempt',
        );
      }
    });

    test('with full assist a letter for a long word comes first', () {
      for (var attempt = 1; attempt <= 20; attempt++) {
        final game = play(
          spec(assist: 1, goals: const [LongWordsGoal(2, 4)]),
          ['.......', 'CA.STA.'],
          dictionary: Dictionary(const ['CAT', 'STAR']),
          attempt: attempt,
        );
        expect(
          game.tray.map((tile) => tile.letter),
          contains('R'),
          reason: 'attempt $attempt',
        );
      }
    });
  });

  group('advice', () {
    test('lists the columns where a tray letter completes a word', () {
      final game = play(
        spec(goals: const [WordsGoal(5)]),
        ['......', 'CA.RA.'],
        tray: ['T', 'Q'],
      );
      final slot = game.tray.indexWhere((tile) => tile.letter == 'T');
      expect(MoveAdvisor.completions(game, slot), {
        2: ['CAT'],
        5: ['RAT'],
      });
      final other = game.tray.indexWhere((tile) => tile.letter == 'Q');
      expect(MoveAdvisor.completions(game, other), isEmpty);
    });

    test('suggests a move that scores when there is one', () {
      final game = play(
        spec(goals: const [WordsGoal(5)]),
        ['......', 'STA...'],
        tray: ['Q', 'R'],
      );
      final move = MoveAdvisor.bestMove(game)!;
      expect(game.tray[move.slot].letter, 'R');
      expect(move.col, 3);
      expect(move.words, ['STAR']);
      expect(move.scores, isTrue);
    });
  });

  group('endless mode', () {
    // Any three letters are a word, so every third drop clears one.
    final everything = Dictionary([
      for (final a in english.alphabet)
        for (final b in english.alphabet)
          for (final c in english.alphabet) '$a$b$c',
    ]);

    RealtimeGame newGame([Dictionary? dictionary]) => RealtimeGame(
      language: english,
      dictionary: dictionary ?? everything,
      seed: 5,
    );

    void clearWord(RealtimeGame game) {
      final before = game.words.length;
      for (var col = 0; game.words.length == before; col++) {
        game.moveTowards(col % 3);
        game.hardDrop();
      }
    }

    test('speeds up stage by stage as the design table says', () {
      const table = {
        1: 650,
        2: 625,
        3: 600,
        4: 575,
        5: 550,
        6: 525,
        7: 500,
        8: 475,
        9: 450,
        10: 425,
        11: 400,
        12: 375,
        13: 350,
        14: 350,
        20: 350,
      };
      final game = newGame();
      for (var stage = 1; stage <= 20; stage++) {
        expect(game.stage, stage);
        expect(game.wordsToNextStage, 5);
        if (table[stage] case final expected?) {
          expect(game.stageFallIntervalMs, expected, reason: 'stage $stage');
        }
        for (var word = 0; word < 5; word++) {
          expect(game.wordsToNextStage, 5 - word);
          clearWord(game);
        }
      }
    });

    test('pays more and helps less stage by stage', () {
      final game = newGame();
      for (var stage = 1; stage <= 14; stage++) {
        expect(
          game.scoreMultiplier,
          closeTo(stage <= 11 ? 1 + 0.1 * (stage - 1) : 2.0, 1e-9),
          reason: 'stage $stage',
        );
        expect(
          game.assistChance,
          closeTo(stage <= 11 ? 0.30 - 0.02 * (stage - 1) : 0.10, 1e-9),
          reason: 'stage $stage',
        );
        for (var word = 0; word < 5; word++) {
          clearWord(game);
        }
      }
    });

    test('a word is worth its stage multiplier', () {
      final game = newGame();
      for (var word = 0; word < 5; word++) {
        clearWord(game);
      }
      expect(game.stage, 2);
      final before = game.score;
      clearWord(game);
      final word = game.words.last;
      expect(
        game.score - before,
        (Scoring.wordScore(word, english) * 1.1).round(),
      );
    });

    test('the fall slows down while the stack is near the top', () {
      final game = newGame(Dictionary(const []));
      expect(game.inDanger, isFalse);
      expect(game.fallIntervalMs, 650);

      // Five letters in the middle column: three cells left, no danger.
      for (var i = 0; i < 5; i++) {
        game.hardDrop();
      }
      expect(game.board.columnHeight(3), 5);
      expect(game.inDanger, isFalse);
      expect(game.fallIntervalMs, 650);

      // The sixth leaves two cells: the fall takes a quarter longer.
      game.hardDrop();
      expect(game.inDanger, isTrue);
      expect(game.stageFallIntervalMs, 650);
      expect(game.fallIntervalMs, 813);
    });

    test('the slowdown ends when the stack comes down again', () {
      final game = newGame(Dictionary(const []));
      for (var i = 0; i < 8; i++) {
        game.hardDrop();
      }
      expect(game.isOver, isTrue);
      expect(game.canContinue, isTrue);

      final events = game.continueAfterLoss();
      expect(events.whereType<TilesRemoved>(), hasLength(1));
      expect(game.isOver, isFalse);
      expect(game.piece, isNotNull);
      expect(game.board.columnHeight(3), 6);
      expect(game.inDanger, isTrue);

      // Once only.
      for (var i = 0; i < 3 && !game.isOver; i++) {
        game.hardDrop();
      }
      expect(game.isOver, isTrue);
      expect(game.canContinue, isFalse);
      expect(game.continueAfterLoss(), isEmpty);
    });

    test('the slowdown applies at the fastest stage too', () {
      final game = newGame();
      for (var word = 0; word < 60; word++) {
        clearWord(game);
      }
      expect(game.stageFallIntervalMs, 350);
      // Stack one column without making words: columns 4 and up are free
      // of the three-letter rows.
      final quiet = RealtimeGame(
        language: english,
        dictionary: Dictionary(const []),
        seed: 5,
        rules: const GameRules(startFallMs: 350),
      );
      for (var i = 0; i < 6; i++) {
        quiet.hardDrop();
      }
      expect(quiet.fallIntervalMs, 438);
    });
  });

  group('bonus round', () {
    BonusGame round(int number, [Language? language]) => BonusGame(
      number: number,
      language: language ?? english,
      dictionary: words,
    );

    test('starts with a full board and no letters on their way', () {
      final game = round(1);
      expect(game.board.isFull, isTrue);
      expect(game.incoming, isEmpty);
      expect(game.number, 1);
    });

    test('is the same round every time, and another per number', () {
      expect(round(1).board.toRows(), round(1).board.toRows());
      expect(round(2).board.toRows(), isNot(round(1).board.toRows()));
      expect(bonusSeed(1, 'tr'), isNot(bonusSeed(1, 'en')));
      expect(bonusSeed(3, 'tr'), 634112074);
    });

    test('still starts when no board is rich enough in words', () {
      final game = BonusGame(
        number: 1,
        language: english,
        dictionary: Dictionary(const ['CAT']),
      );
      expect(game.board.isFull, isTrue);
      expect(game.isOver, isFalse);
    });

    test('a cleared word brings no new letters', () {
      final game = round(1);
      final path = PathWordFinder(words).findWords(game.board).values.first;
      for (final cell in path) {
        expect(game.tap(cell), isTrue);
      }
      final events = game.submit();

      expect(events.whereType<WordsCleared>(), hasLength(1));
      expect(game.board.tileCount, 48 - path.length);
      expect(game.incoming, isEmpty);
      expect(game.words, hasLength(1));
    });

    test('cannot be passed, and ends when the player stops', () {
      final game = round(1);
      expect(game.pass(), isEmpty);
      expect(game.isOver, isFalse);

      final events = game.stop();
      expect((events.single as GameEnded).reason, GameOverReason.stopped);
      expect(game.isOver, isTrue);
      expect(game.stop(), isEmpty);
    });

    test('ends by itself when no word is left', () {
      final game = round(1);
      final paths = PathWordFinder(words);
      var ended = false;
      for (var turn = 0; turn < 60 && !ended; turn++) {
        final path = paths.findWords(game.board, limit: 1).values.first;
        for (final cell in path) {
          game.tap(cell);
        }
        var events = game.submit();
        // The round offers a mix first; this player turns it down.
        if (events.last is WordsRanOut) {
          expect(game.isOver, isFalse);
          events = game.endOutOfWords();
        }
        ended = events.whereType<GameEnded>().isNotEmpty;
        if (ended) {
          expect(
            events.whereType<GameEnded>().single.reason,
            GameOverReason.noWordsLeft,
          );
        }
      }
      expect(ended, isTrue);
      expect(game.isOver, isTrue);
      expect(paths.hasWord(game.board), isFalse);
    });

    test('the score decides the tier, per language', () {
      expect(BonusGame.tierFor(0, 'tr'), BonusTier.none);
      expect(BonusGame.tierFor(64, 'tr'), BonusTier.none);
      expect(BonusGame.tierFor(65, 'tr'), BonusTier.bronze);
      expect(BonusGame.tierFor(119, 'tr'), BonusTier.bronze);
      expect(BonusGame.tierFor(120, 'tr'), BonusTier.silver);
      expect(BonusGame.tierFor(159, 'tr'), BonusTier.silver);
      expect(BonusGame.tierFor(160, 'tr'), BonusTier.gold);
      expect(BonusGame.tierFor(104, 'en'), BonusTier.bronze);
      expect(BonusGame.tierFor(105, 'en'), BonusTier.silver);
      expect(BonusGame.tierFor(174, 'en'), BonusTier.silver);
      expect(BonusGame.tierFor(175, 'en'), BonusTier.gold);
      expect(round(1).tier, BonusTier.none);
      expect(round(1, turkish).thresholds, [65, 120, 160]);
    });
  });

  group('progress', () {
    LevelOutcome pass(
      ProgressStore store,
      int id, {
      int stars = 2,
      int moves = 20,
      int score = 50,
      bool continued = false,
    }) {
      store.startAttempt(id);
      return store.completeLevel(
        id,
        stars: stars,
        moves: moves,
        score: score,
        continued: continued,
      );
    }

    test('starts with level 1 open and nothing else', () {
      final store = MemoryProgressStore();
      expect(store.nextLevel, 1);
      expect(store.completedLevels, 0);
      expect(store.totalStars, 0);
      expect(store.isLevelOpen(1), isTrue);
      expect(store.isLevelOpen(2), isFalse);
      expect(store.isLevelOpen(0), isFalse);
      expect(store.isBonusOpen(1), isFalse);
      expect(store.endlessUnlocked, isFalse);
      expect(store.level(1), isNull);
    });

    test('passing a level opens the next one', () {
      final store = MemoryProgressStore();
      final outcome = pass(store, 1, stars: 3, moves: 4);

      expect(outcome.openedLevel, 2);
      expect(outcome.improved, isTrue);
      expect(outcome.openedBonus, isNull);
      expect(outcome.openedEndless, isFalse);
      expect(store.isLevelOpen(2), isTrue);
      expect(store.isLevelOpen(3), isFalse);
      expect(store.level(1)!.stars, 3);
      expect(store.level(1)!.firstTry, isTrue);
      expect(store.totalStars, 3);
    });

    test('a replay keeps the best of each number and opens nothing new', () {
      final store = MemoryProgressStore();
      pass(store, 1, stars: 2, moves: 9, score: 40);
      final worse = pass(store, 1, stars: 1, moves: 14, score: 70);

      expect(worse.improved, isFalse);
      expect(worse.openedLevel, isNull);
      expect(store.level(1)!.stars, 2);
      expect(store.level(1)!.bestMoves, 9);
      expect(store.level(1)!.bestScore, 70);
      expect(store.nextLevel, 2);

      final better = pass(store, 1, stars: 3, moves: 5, score: 30);
      expect(better.improved, isTrue);
      expect(store.level(1)!.stars, 3);
      expect(store.totalStars, 3);
    });

    test('a bonus round opens after every fifth level', () {
      final store = MemoryProgressStore();
      for (var id = 1; id <= 20; id++) {
        final outcome = pass(store, id);
        expect(outcome.openedBonus, id % 5 == 0 ? id ~/ 5 : null);
        expect(store.isBonusOpen(1), id >= 5);
        expect(store.isBonusOpen(2), id >= 10);
        expect(store.isBonusOpen(4), id >= 20);
      }
      expect(store.isBonusOpen(5), isFalse);
      expect(store.isBonusOpen(0), isFalse);
      expect(bonusAfterLevel(5), 1);
      expect(bonusAfterLevel(6), isNull);
      expect(bonusAfterLevel(60), 12);
      expect(levelBeforeBonus(3), 15);
    });

    test('the endless mode opens when level 10 is passed', () {
      final store = MemoryProgressStore();
      for (var id = 1; id <= 9; id++) {
        expect(pass(store, id).openedEndless, isFalse);
        expect(store.endlessUnlocked, isFalse);
      }
      expect(pass(store, 10).openedEndless, isTrue);
      expect(store.endlessUnlocked, isTrue);
      // Only the first time.
      expect(pass(store, 10).openedEndless, isFalse);
    });

    test('a bonus round is booked once', () {
      final store = MemoryProgressStore();
      expect(store.bonus(1), isNull);
      store.recordBonus(1, BonusTier.silver, 97);
      store.recordBonus(1, BonusTier.gold, 180);
      expect(store.bonus(1)!.tier, BonusTier.silver);
      expect(store.bonus(1)!.score, 97);
    });

    test('losses in a row are counted until the level is passed', () {
      final store = MemoryProgressStore();
      expect(store.startAttempt(7), 1);
      store.recordLoss(7);
      expect(store.startAttempt(7), 2);
      store.recordLoss(7);
      expect(store.consecutiveLosses(7), 2);
      expect(store.consecutiveLosses(8), 0);

      expect(store.startAttempt(7), 3);
      store.completeLevel(7, stars: 1, moves: 30, score: 10);
      expect(store.consecutiveLosses(7), 0);
      expect(store.level(7)!.firstTry, isFalse);
    });

    test('a pass that needed continue is not a first-try pass', () {
      final store = MemoryProgressStore();
      pass(store, 1, continued: true);
      expect(store.level(1)!.firstTry, isFalse);
    });

    test('keeps the best endless game per language', () {
      final store = MemoryProgressStore();
      const first = EndlessRecord(score: 120, stage: 3, words: 12);
      expect(store.endlessBest('tr'), isNull);
      expect(store.recordEndless('tr', first), isTrue);
      expect(
        store.recordEndless(
          'tr',
          const EndlessRecord(score: 90, stage: 4, words: 15),
        ),
        isFalse,
      );
      expect(store.endlessBest('tr')!.score, 120);
      expect(store.endlessBest('en'), isNull);
      expect(
        store.recordEndless(
          'tr',
          const EndlessRecord(score: 121, stage: 2, words: 9),
        ),
        isTrue,
      );
    });

    test('ads wait for level 5 and stop at the daily cap', () {
      final store = MemoryProgressStore();
      for (var id = 1; id <= 4; id++) {
        pass(store, id);
      }
      expect(store.adsAllowed, isFalse);
      pass(store, 5);
      expect(store.adsAllowed, isTrue);

      for (var ad = 0; ad < GameConfig.dailyRewardedAds; ad++) {
        expect(store.adsAllowed, isTrue);
        store.countRewardedAd();
      }
      expect(store.rewardedAdsToday, 10);
      expect(store.adsAllowed, isFalse);
    });

    test('a link can open the map up to a level', () {
      final store = MemoryProgressStore()..unlockThrough(12);
      expect(store.nextLevel, 12);
      expect(store.isLevelOpen(12), isTrue);
      expect(store.isLevelOpen(13), isFalse);
      expect(store.endlessUnlocked, isTrue);
      expect(store.isBonusOpen(2), isTrue);
      expect(store.totalStars, 0);

      store.unlockThrough(3);
      expect(store.nextLevel, 12);
    });
  });
}
