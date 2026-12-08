import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris/app/dictionary_repository.dart';
import 'package:wordris/app/game/prototype_game.dart';
import 'package:wordris/app/game/realtime_view.dart';
import 'package:wordris/app/game/tap_select_view.dart';
import 'package:wordris/app/game/turn_based_view.dart';
import 'package:wordris/app/launch_options.dart';
import 'package:wordris/app/mechanic.dart';
import 'package:wordris/app/screens/game_screen.dart';
import 'package:wordris/app/theme.dart';
import 'package:wordris/app/wordris_app.dart';
import 'package:wordris_core/wordris_core.dart';

class _FixedDictionaries extends DictionaryRepository {
  _FixedDictionaries(this.dictionary);

  final Dictionary dictionary;
  final List<Language> requested = [];

  @override
  Future<Dictionary> load(Language language) async {
    requested.add(language);
    return dictionary;
  }
}

const _phone = Size(390, 844);

void _usePhoneScreen(WidgetTester tester) {
  tester.view
    ..physicalSize = _phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpFor(WidgetTester tester, int milliseconds) async {
  const frame = 50;
  for (var elapsed = 0; elapsed < milliseconds; elapsed += frame) {
    await tester.pump(const Duration(milliseconds: frame));
  }
}

Future<T> _openGame<T extends PrototypeGame>(
  WidgetTester tester,
  Mechanic mechanic, {
  Dictionary? dictionary,
  int seed = 7,
}) async {
  _usePhoneScreen(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildWordrisTheme(),
      home: GameScreen(
        mechanic: mechanic,
        language: Language.turkish,
        dictionary: dictionary ?? Dictionary(const []),
        seed: seed,
      ),
    ),
  );
  await _pumpFor(tester, 300);
  final state = tester.state<GameScreenState>(find.byType(GameScreen));
  expect(state.game.isLoaded, isTrue);
  return state.game as T;
}

/// Where [cell] of the board is on screen.
Offset _cellOnScreen(WidgetTester tester, PrototypeGame game, Cell cell) {
  final inCanvas = game.board.position + game.board.centerOf(cell);
  return tester.getTopLeft(find.byKey(const ValueKey('board-area'))) +
      Offset(inCanvas.x, inCanvas.y);
}

void main() {
  group('home screen', () {
    testWidgets('lists the three mechanics and opens the tapped one', (
      tester,
    ) async {
      _usePhoneScreen(tester);
      final dictionaries = _FixedDictionaries(Dictionary(const []));
      await tester.pumpWidget(
        WordrisApp(
          dictionaries: dictionaries,
          launchOptions: const LaunchOptions(),
        ),
      );

      for (final mechanic in Mechanic.values) {
        expect(find.text(mechanic.title), findsOneWidget);
      }

      for (final mechanic in Mechanic.values) {
        await tester.tap(find.byKey(ValueKey('mechanic-${mechanic.code}')));
        await _pumpFor(tester, 600);
        expect(
          tester.widget<GameScreen>(find.byType(GameScreen)).mechanic,
          mechanic,
        );
        await tester.tap(find.byTooltip('Mekanik seçimine dön'));
        await _pumpFor(tester, 600);
        expect(find.byType(GameScreen), findsNothing);
      }
      expect(dictionaries.requested, everyElement(Language.turkish));
    });

    testWidgets('plays with the chosen word language', (tester) async {
      _usePhoneScreen(tester);
      final dictionaries = _FixedDictionaries(Dictionary(const []));
      await tester.pumpWidget(
        WordrisApp(
          dictionaries: dictionaries,
          launchOptions: const LaunchOptions(),
        ),
      );

      await tester.tap(find.text('English'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('mechanic-sira')));
      await _pumpFor(tester, 600);

      expect(dictionaries.requested, [Language.english]);
      expect(
        tester.widget<GameScreen>(find.byType(GameScreen)).language,
        Language.english,
      );
    });

    testWidgets('a link can open a mechanic directly', (tester) async {
      _usePhoneScreen(tester);
      await tester.pumpWidget(
        WordrisApp(
          dictionaries: _FixedDictionaries(Dictionary(const [])),
          launchOptions: LaunchOptions.fromUri(
            Uri.parse('https://example.org/wordris/?mod=dokun&dil=en&tohum=42'),
          ),
        ),
      );
      await _pumpFor(tester, 600);

      final screen = tester.widget<GameScreen>(find.byType(GameScreen));
      expect(screen.mechanic, Mechanic.tapSelect);
      expect(screen.language, Language.english);
      expect(screen.seed, 42);
    });
  });

  test('launch options ignore values they do not know', () {
    final options = LaunchOptions.fromUri(
      Uri.parse('https://example.org/?mod=yok&dil=xx&tohum=abc'),
    );
    expect(options.mechanic, isNull);
    expect(options.language, isNull);
    expect(options.seed, isNull);
  });

  group('turn-based', () {
    testWidgets('a tap on a column drops the selected tray letter there', (
      tester,
    ) async {
      final game = await _openGame<TurnBasedView>(tester, Mechanic.turnBased);
      final rules = game.game;
      final first = rules.tray[0];

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(2, 3)));
      await _pumpFor(tester, 600);

      expect(rules.board.at(2, 7), first);
      expect(rules.board.tileCount, 1);
      expect(rules.tray, isNot(contains(first)));
      expect(game.hasInteracted, isTrue);
    });

    testWidgets('a tray letter can be chosen by tapping it', (tester) async {
      final game = await _openGame<TurnBasedView>(tester, Mechanic.turnBased);
      final rules = game.game;
      final third = rules.tray[2];
      final area = tester.getTopLeft(find.byKey(const ValueKey('board-area')));
      final slot = game.board.position + game.slotCenter(2);

      await tester.tapAt(area + Offset(slot.x, slot.y));
      await tester.pump();
      expect(game.selectedSlot, 2);
      expect(rules.board.tileCount, 0);

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(5, 0)));
      await _pumpFor(tester, 600);
      expect(rules.board.at(5, 7), third);
    });

    testWidgets('a tray letter can be dragged onto a column', (tester) async {
      final game = await _openGame<TurnBasedView>(tester, Mechanic.turnBased);
      final rules = game.game;
      final second = rules.tray[1];
      final area = tester.getTopLeft(find.byKey(const ValueKey('board-area')));
      final slot = game.board.position + game.slotCenter(1);

      final gesture = await tester.startGesture(area + Offset(slot.x, slot.y));
      final target = _cellOnScreen(tester, game, const Cell(0, 4));
      for (var step = 1; step <= 5; step++) {
        await gesture.moveTo(
          Offset.lerp(area + Offset(slot.x, slot.y), target, step / 5)!,
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await _pumpFor(tester, 600);

      expect(rules.board.at(0, 7), second);
    });

    testWidgets('a word that forms is cleared and scored on screen', (
      tester,
    ) async {
      // Build the dictionary from the letters this seed deals, so the first
      // three drops spell a word along the bottom row.
      final probe = TurnBasedGame(
        language: Language.turkish,
        dictionary: Dictionary(const []),
        seed: 7,
      );
      final word = probe.tray.map((tile) => tile.letter).join();
      final game = await _openGame<TurnBasedView>(
        tester,
        Mechanic.turnBased,
        dictionary: Dictionary([word]),
      );
      final area = tester.getTopLeft(find.byKey(const ValueKey('board-area')));

      for (var index = 0; index < 3; index++) {
        final slot = game.board.position + game.slotCenter(index);
        await tester.tapAt(area + Offset(slot.x, slot.y));
        await tester.pump();
        await tester.tapAt(_cellOnScreen(tester, game, Cell(index, 6)));
        await _pumpFor(tester, 500);
      }
      await _pumpFor(tester, 1500);

      expect(game.game.words, [word]);
      expect(game.game.board.tileCount, 0);
      expect(game.busy, isFalse);
      expect(game.displayedScore, game.game.score);
      expect(game.displayedScore, greaterThan(0));
      expect(find.text('${game.game.score}'), findsOneWidget);
      expect(find.textContaining(word), findsOneWidget);
      // No tile component is left behind on the cleared row.
      expect(game.board.tiles.length, game.game.tray.length);
    });
  });

  group('real-time', () {
    testWidgets('the letter falls on its own', (tester) async {
      final game = await _openGame<RealtimeView>(tester, Mechanic.realtime);
      final rules = game.game;
      final startRow = rules.piece!.row;

      await _pumpFor(tester, rules.fallIntervalMs * 2 + 100);

      expect(rules.piece!.row, greaterThan(startRow));
    });

    testWidgets('the buttons steer and drop the letter', (tester) async {
      final game = await _openGame<RealtimeView>(tester, Mechanic.realtime);
      final rules = game.game;
      final tile = rules.piece!.tile;
      final startCol = rules.piece!.col;

      await tester.tap(find.byKey(const ValueKey('steer-left')));
      await tester.pump();
      expect(rules.piece!.col, startCol - 1);

      await tester.tap(find.byKey(const ValueKey('steer-right')));
      await tester.tap(find.byKey(const ValueKey('steer-right')));
      await tester.pump();
      expect(rules.piece!.col, startCol + 1);

      await tester.tap(find.byKey(const ValueKey('drop-now')));
      await _pumpFor(tester, 600);
      expect(rules.board.at(startCol + 1, 7), tile);
      expect(rules.piece!.tile, isNot(tile));
    });

    testWidgets('a tap on a column steers there, a tap on the own column '
        'drops', (tester) async {
      final game = await _openGame<RealtimeView>(tester, Mechanic.realtime);
      final rules = game.game;
      final tile = rules.piece!.tile;

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(0, 5)));
      await tester.pump();
      expect(rules.piece!.col, 0);
      expect(rules.board.tileCount, 0);

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(0, 5)));
      await _pumpFor(tester, 600);
      expect(rules.board.at(0, 7), tile);
    });

    testWidgets('the arrow keys steer and drop the letter', (tester) async {
      final game = await _openGame<RealtimeView>(tester, Mechanic.realtime);
      final rules = game.game;
      final tile = rules.piece!.tile;
      final startCol = rules.piece!.col;

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(rules.piece!.col, startCol - 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _pumpFor(tester, 600);
      expect(rules.board.at(startCol - 1, 7), tile);
    });

    testWidgets('the game ends when letters pile up to the top, and can be '
        'restarted', (tester) async {
      final game = await _openGame<RealtimeView>(tester, Mechanic.realtime);

      for (var drop = 0; drop < 40 && !game.finished; drop++) {
        game.dropNow();
        await _pumpFor(tester, 500);
      }

      expect(game.game.isOver, isTrue);
      expect(find.byKey(const ValueKey('game-over')), findsOneWidget);
      expect(find.text('Oyun bitti'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('play-again')));
      await _pumpFor(tester, 300);

      final state = tester.state<GameScreenState>(find.byType(GameScreen));
      expect(state.game, isNot(same(game)));
      expect(state.game.session.isOver, isFalse);
      expect(state.game.session.board.tileCount, 0);
      expect(find.byKey(const ValueKey('game-over')), findsNothing);
    });
  });

  group('tap-select', () {
    /// The word along the bottom row's first three tiles for seed 7.
    String bottomRowWord() {
      final probe = TapSelectGame(
        language: Language.turkish,
        dictionary: Dictionary(const []),
        seed: 7,
      );
      return [for (var col = 0; col < 3; col++) probe.board.at(col, 7)!.letter]
          .join();
    }

    testWidgets('tapping touching letters spells a word; Gönder clears it and '
        'the waiting letters fall in', (tester) async {
      final word = bottomRowWord();
      final game = await _openGame<TapSelectView>(
        tester,
        Mechanic.tapSelect,
        dictionary: Dictionary([word]),
      );
      final rules = game.game;
      final before = rules.board.tileCount;
      final rain = rules.incoming.length;

      for (var col = 0; col < 3; col++) {
        await tester.tapAt(_cellOnScreen(tester, game, Cell(col, 7)));
        await tester.pump();
      }
      expect(rules.currentWord, word);
      expect(find.textContaining(word), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('submit-word')));
      await _pumpFor(tester, 2000);

      expect(rules.words, [word]);
      expect(rules.board.tileCount, before - 3 + rain);
      expect(rules.selection, isEmpty);
      expect(game.displayedScore, rules.score);
      expect(game.busy, isFalse);
    });

    testWidgets('sliding over letters and lifting the finger submits the '
        'word', (tester) async {
      final word = bottomRowWord();
      final game = await _openGame<TapSelectView>(
        tester,
        Mechanic.tapSelect,
        dictionary: Dictionary([word]),
      );

      final gesture = await tester.startGesture(
        _cellOnScreen(tester, game, const Cell(0, 7)),
      );
      for (var step = 1; step <= 10; step++) {
        await gesture.moveTo(
          Offset.lerp(
            _cellOnScreen(tester, game, const Cell(0, 7)),
            _cellOnScreen(tester, game, const Cell(2, 7)),
            step / 10,
          )!,
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.game.currentWord, word);
      await gesture.up();
      await _pumpFor(tester, 2000);

      expect(game.game.words, [word]);
    });

    testWidgets('a word that is not in the dictionary stays on the board', (
      tester,
    ) async {
      final game = await _openGame<TapSelectView>(tester, Mechanic.tapSelect);
      final rules = game.game;
      final before = rules.board.tileCount;

      for (var col = 0; col < 3; col++) {
        await tester.tapAt(_cellOnScreen(tester, game, Cell(col, 7)));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('submit-word')));
      await _pumpFor(tester, 1500);

      expect(rules.words, isEmpty);
      expect(rules.board.tileCount, before);
      expect(rules.score, 0);
    });

    testWidgets('Temizle drops the selection, Pas lets the letters fall', (
      tester,
    ) async {
      final game = await _openGame<TapSelectView>(tester, Mechanic.tapSelect);
      final rules = game.game;
      final before = rules.board.tileCount;
      final rain = rules.incoming.length;

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(1, 6)));
      await tester.pump();
      expect(rules.selection, [const Cell(1, 6)]);

      await tester.tap(find.byKey(const ValueKey('clear-word')));
      await tester.pump();
      expect(rules.selection, isEmpty);

      await tester.tap(find.byKey(const ValueKey('pass-turn')));
      await _pumpFor(tester, 1500);
      expect(rules.board.tileCount, before + rain);
      expect(rules.incoming.length, rain);
    });
  });
}
