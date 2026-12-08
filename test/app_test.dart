import 'package:flame/components.dart' show Vector2;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris/app/dictionary_repository.dart';
import 'package:wordris/app/feedback/game_feedback.dart';
import 'package:wordris/app/feedback/haptics.dart';
import 'package:wordris/app/feedback/key_value_store.dart';
import 'package:wordris/app/feedback/settings.dart';
import 'package:wordris/app/feedback/sound.dart';
import 'package:wordris/app/game/prototype_game.dart';
import 'package:wordris/app/game/realtime_view.dart';
import 'package:wordris/app/game/tap_select_view.dart';
import 'package:wordris/app/game/turn_based_view.dart';
import 'package:wordris/app/game_mode.dart';
import 'package:wordris/app/launch_options.dart';
import 'package:wordris/app/platform/safe_area.dart';
import 'package:wordris/app/score_display.dart';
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

class _RecordingSound implements SoundPlayer {
  final List<SoundCue> cues = [];
  int unlocks = 0;

  Iterable<SoundKind> get kinds => cues.map((cue) => cue.kind);

  @override
  void unlock() => unlocks++;

  @override
  void play(SoundCue cue) => cues.add(cue);
}

class _RecordingHaptics implements Haptics {
  _RecordingHaptics({this.isAvailable = true});

  final List<HapticStrength> pulses = [];

  @override
  final bool isAvailable;

  @override
  void pulse(HapticStrength strength) => pulses.add(strength);
}

/// A feedback layer that records what it was asked to play.
class _Recorder {
  _Recorder({bool canVibrate = true, Map<String, String>? stored})
    : haptics = _RecordingHaptics(isAvailable: canVibrate),
      store = MemoryKeyValueStore(stored) {
    settings = AppSettings(store);
    feedback = GameFeedback(settings: settings, sound: sound, haptics: haptics);
  }

  final _RecordingSound sound = _RecordingSound();
  final _RecordingHaptics haptics;
  final MemoryKeyValueStore store;
  late final AppSettings settings;
  late final GameFeedback feedback;
}

/// iPhone 14 in Safari with the toolbars showing.
const _phone = Size(390, 664);

/// The viewports the game has to fit: iPhone SE (1st generation), iPhone SE
/// (3rd generation), iPhone 14 and iPhone 14 Pro Max, as Safari leaves them
/// with its toolbars showing.
const _phoneViewports = [
  Size(320, 454),
  Size(375, 553),
  Size(390, 664),
  Size(430, 740),
];

void _useScreen(WidgetTester tester, [Size size = _phone]) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpFor(WidgetTester tester, int milliseconds) async {
  const frame = 50;
  for (var elapsed = 0; elapsed < milliseconds; elapsed += frame) {
    await tester.pump(const Duration(milliseconds: frame));
  }
}

const _tutorialWords = ['KEDİ', 'ÇAY'];

Future<T> _openGame<T extends PrototypeGame>(
  WidgetTester tester,
  GameMode mode, {
  Dictionary? dictionary,
  int seed = 7,
  bool tutorial = false,
  Size size = _phone,
  _Recorder? recorder,
}) async {
  _useScreen(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildWordrisTheme(),
      home: GameScreen(
        mode: mode,
        language: Language.turkish,
        dictionary: dictionary ?? Dictionary(const []),
        feedback: (recorder ?? _Recorder()).feedback,
        seed: seed,
        tutorial: tutorial,
      ),
    ),
  );
  await _pumpFor(tester, 300);
  return _currentGame<T>(tester);
}

T _currentGame<T extends PrototypeGame>(WidgetTester tester) {
  final state = tester.state<GameScreenState>(find.byType(GameScreen));
  expect(state.game.isLoaded, isTrue);
  return state.game as T;
}

Offset _onScreen(WidgetTester tester, PrototypeGame game, Vector2 inBoard) {
  final inCanvas = game.board.position + inBoard;
  return tester.getTopLeft(find.byKey(const ValueKey('board-area'))) +
      Offset(inCanvas.x, inCanvas.y);
}

/// Where [cell] of the board is on screen.
Offset _cellOnScreen(WidgetTester tester, PrototypeGame game, Cell cell) =>
    _onScreen(tester, game, game.board.centerOf(cell));

/// Where tray slot [slot] of the main mode is on screen.
Offset _slotOnScreen(WidgetTester tester, TurnBasedView game, int slot) =>
    _onScreen(tester, game, game.slotCenter(slot));

String _textOf(WidgetTester tester, String key) {
  final text = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(Text),
    matchRoot: true,
  );
  return tester.widget<Text>(text.last).data!;
}

Future<void> _pumpApp(
  WidgetTester tester,
  _Recorder recorder, {
  DictionaryRepository? dictionaries,
  LaunchOptions launchOptions = const LaunchOptions(),
  Size size = _phone,
}) async {
  _useScreen(tester, size);
  await tester.pumpWidget(
    WordrisApp(
      dictionaries: dictionaries ?? _FixedDictionaries(Dictionary(const [])),
      launchOptions: launchOptions,
      feedback: recorder.feedback,
    ),
  );
}

void main() {
  group('home screen', () {
    testWidgets('leads with the main mode and offers the endless and bonus '
        'modes beside it', (tester) async {
      final dictionaries = _FixedDictionaries(Dictionary(const []));
      await _pumpApp(
        tester,
        _Recorder(stored: {'tutorial': 'seen'}),
        dictionaries: dictionaries,
      );

      expect(find.text('Oyna'), findsOneWidget);
      expect(find.text('Sonsuz mod'), findsOneWidget);
      expect(find.text('Bonus'), findsOneWidget);
      // The main entry is the biggest button on the screen.
      final play = tester.getSize(find.byKey(const ValueKey('play-main')));
      for (final side in ['play-endless', 'play-bonus']) {
        final size = tester.getSize(find.byKey(ValueKey(side)));
        expect(play.width, greaterThan(size.width * 1.8));
        expect(size.height, greaterThanOrEqualTo(44));
      }

      const entries = {
        'play-main': GameMode.main,
        'play-endless': GameMode.endless,
        'play-bonus': GameMode.bonus,
      };
      for (final MapEntry(key: key, value: mode) in entries.entries) {
        await tester.tap(find.byKey(ValueKey(key)));
        await _pumpFor(tester, 600);
        final screen = tester.widget<GameScreen>(find.byType(GameScreen));
        expect(screen.mode, mode);
        expect(screen.tutorial, isFalse);
        await tester.tap(find.byTooltip('Ana ekrana dön'));
        await _pumpFor(tester, 600);
        expect(find.byType(GameScreen), findsNothing);
      }
      expect(dictionaries.requested, everyElement(Language.turkish));
    });

    testWidgets('plays with the chosen word language', (tester) async {
      final dictionaries = _FixedDictionaries(Dictionary(const []));
      await _pumpApp(tester, _Recorder(), dictionaries: dictionaries);

      await tester.tap(find.text('English'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('play-endless')));
      await _pumpFor(tester, 600);

      expect(dictionaries.requested, [Language.english]);
      expect(
        tester.widget<GameScreen>(find.byType(GameScreen)).language,
        Language.english,
      );
    });

    testWidgets('a link can open a mode directly, also by its old name', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        _Recorder(),
        launchOptions: LaunchOptions.fromUri(
          Uri.parse('https://example.org/wordris/?mod=dokun&dil=en&tohum=42'),
        ),
      );
      await _pumpFor(tester, 600);

      final screen = tester.widget<GameScreen>(find.byType(GameScreen));
      expect(screen.mode, GameMode.bonus);
      expect(screen.language, Language.english);
      expect(screen.seed, 42);
    });

    testWidgets('the first game of the main mode is the tutorial; after it '
        'the main mode opens straight into a game', (tester) async {
      final recorder = _Recorder();
      await _pumpApp(
        tester,
        recorder,
        dictionaries: _FixedDictionaries(Dictionary(_tutorialWords)),
      );

      await tester.tap(find.byKey(const ValueKey('play-main')));
      await _pumpFor(tester, 600);
      expect(find.byKey(const ValueKey('tutorial-card')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('tutorial-skip')));
      await _pumpFor(tester, 300);
      expect(find.byKey(const ValueKey('tutorial-card')), findsNothing);
      expect(recorder.settings.tutorialSeen, isTrue);
      expect(recorder.store.read('tutorial'), 'seen');

      await tester.tap(find.byTooltip('Ana ekrana dön'));
      await _pumpFor(tester, 600);
      await tester.tap(find.byKey(const ValueKey('play-main')));
      await _pumpFor(tester, 600);
      expect(find.byKey(const ValueKey('tutorial-card')), findsNothing);
      expect(_currentGame<TurnBasedView>(tester).tutorial, isNull);

      // It stays available on request.
      await tester.tap(find.byTooltip('Ana ekrana dön'));
      await _pumpFor(tester, 600);
      await tester.ensureVisible(find.byKey(const ValueKey('how-to-play')));
      await tester.tap(find.byKey(const ValueKey('how-to-play')));
      await _pumpFor(tester, 600);
      expect(find.byKey(const ValueKey('tutorial-card')), findsOneWidget);
    });

    testWidgets('the sound switch is remembered and silences the game', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpApp(tester, recorder);
      expect(recorder.settings.soundOn, isTrue);

      await tester.tap(find.byKey(const ValueKey('toggle-sound')));
      await tester.pump();
      expect(recorder.settings.soundOn, isFalse);
      expect(recorder.store.read('sound'), 'off');
      expect(AppSettings(recorder.store).soundOn, isFalse);

      recorder.feedback.play(SoundKind.word);
      expect(recorder.sound.cues, isEmpty);

      await tester.tap(find.byKey(const ValueKey('toggle-sound')));
      await tester.pump();
      recorder.feedback.play(SoundKind.word);
      expect(recorder.sound.kinds, [SoundKind.word]);
    });

    testWidgets('the vibration switch works where the device can vibrate', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpApp(tester, recorder);

      recorder.feedback.buzz(HapticStrength.light);
      expect(recorder.haptics.pulses, [HapticStrength.light]);

      await tester.tap(find.byKey(const ValueKey('toggle-haptics')));
      await tester.pump();
      expect(recorder.settings.hapticsOn, isFalse);
      recorder.feedback.buzz(HapticStrength.heavy);
      expect(recorder.haptics.pulses, [HapticStrength.light]);
    });

    testWidgets('says so where the browser cannot vibrate', (tester) async {
      final recorder = _Recorder(canVibrate: false);
      await _pumpApp(tester, recorder);

      expect(find.text('Bu tarayıcı titreşimi desteklemiyor.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('toggle-haptics')));
      await tester.pump();
      expect(recorder.settings.hapticsOn, isTrue);
    });

    testWidgets('a touch anywhere lets the browser start the sound', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpApp(tester, recorder);

      await tester.tapAt(const Offset(5, 300));
      expect(recorder.sound.unlocks, 1);
    });
  });

  group('launch options', () {
    test('ignore values they do not know', () {
      final options = LaunchOptions.fromUri(
        Uri.parse('https://example.org/?mod=yok&dil=xx&tohum=abc&ogretici=x'),
      );
      expect(options.mode, isNull);
      expect(options.language, isNull);
      expect(options.seed, isNull);
      expect(options.tutorial, isNull);
    });

    test('name the modes and can switch the tutorial on or off', () {
      LaunchOptions parse(String query) =>
          LaunchOptions.fromUri(Uri.parse('https://example.org/?$query'));

      expect(parse('mod=ana').mode, GameMode.main);
      expect(parse('mod=sonsuz').mode, GameMode.endless);
      expect(parse('mod=bonus').mode, GameMode.bonus);
      expect(parse('mod=sira').mode, GameMode.main);
      expect(parse('mod=gercek').mode, GameMode.endless);
      expect(parse('ogretici=0').tutorial, isFalse);
      expect(parse('ogretici=1').tutorial, isTrue);
    });
  });

  group('tutorial', () {
    testWidgets('only the pointed-out letter and column respond', (
      tester,
    ) async {
      final game = await _openGame<TurnBasedView>(
        tester,
        GameMode.main,
        dictionary: Dictionary(_tutorialWords),
        tutorial: true,
      );
      final rules = game.game;
      final tiles = rules.board.tileCount;
      expect(game.guidePhase, GuidePhase.pickLetter);
      expect(find.textContaining('İ harfine dokun'), findsOneWidget);

      // The right column, but with the wrong letter still selected.
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(3, 5)));
      await _pumpFor(tester, 300);
      expect(rules.board.tileCount, tiles);

      // A letter the step is not about.
      await tester.tapAt(_slotOnScreen(tester, game, 2));
      await tester.pump();
      expect(game.selectedSlot, 0);
      expect(game.guidePhase, GuidePhase.pickLetter);

      await tester.tapAt(_slotOnScreen(tester, game, 1));
      await tester.pump();
      expect(game.selectedSlot, 1);
      expect(game.guidePhase, GuidePhase.pickColumn);
      expect(find.textContaining('parlayan sütuna dokun'), findsOneWidget);

      // A column the step is not about.
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(4, 5)));
      await _pumpFor(tester, 300);
      expect(rules.board.tileCount, tiles);
      expect(game.guidePhase, GuidePhase.pickColumn);
    });

    testWidgets('teaches both reading directions by doing, then starts a '
        'normal game', (tester) async {
      final recorder = _Recorder();
      final game = await _openGame<TurnBasedView>(
        tester,
        GameMode.main,
        dictionary: Dictionary(_tutorialWords),
        tutorial: true,
        recorder: recorder,
      );
      final rules = game.game;

      await tester.tapAt(_slotOnScreen(tester, game, 1));
      await tester.pump();
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(3, 5)));
      await _pumpFor(tester, 1200);

      expect(rules.words, ['KEDİ']);
      expect(game.guidePhase, GuidePhase.lesson);
      expect(
        find.text('Kelimeler soldan sağa okunur. En az 3 harf.'),
        findsOneWidget,
      );
      expect(find.text('Devam'), findsOneWidget);
      // Nothing can be played while the lesson is on screen.
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(0, 6)));
      await _pumpFor(tester, 300);
      expect(rules.moves, 1);

      await tester.tap(find.byKey(const ValueKey('tutorial-continue')));
      await tester.pump();
      expect(game.guideIndex, 1);
      expect(game.guidePhase, GuidePhase.pickLetter);

      // The second word is dragged into place.
      final from = _slotOnScreen(tester, game, 2);
      final to = _cellOnScreen(tester, game, const Cell(5, 5));
      final gesture = await tester.startGesture(from);
      for (var step = 1; step <= 6; step++) {
        await gesture.moveTo(Offset.lerp(from, to, step / 6)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await _pumpFor(tester, 1200);

      expect(rules.words, ['KEDİ', 'ÇAY']);
      expect(
        find.text('Yukarıdan aşağıya da okunur. En üstteki ilk harftir.'),
        findsOneWidget,
      );
      expect(recorder.settings.tutorialSeen, isFalse);

      await tester.tap(find.text('Oyuna başla'));
      await _pumpFor(tester, 300);

      final next = _currentGame<TurnBasedView>(tester);
      expect(next, isNot(same(game)));
      expect(next.tutorial, isNull);
      expect(next.session.board.tileCount, 0);
      expect(next.session.seed, 7);
      expect(find.byKey(const ValueKey('tutorial-card')), findsNothing);
      expect(recorder.settings.tutorialSeen, isTrue);
    });

    testWidgets('can be asked for again from the rules', (tester) async {
      await _openGame<TurnBasedView>(tester, GameMode.main);

      await tester.tap(find.byKey(const ValueKey('show-rules')));
      await _pumpFor(tester, 500);
      await tester.tap(find.byKey(const ValueKey('replay-tutorial')));
      await _pumpFor(tester, 500);

      expect(find.byKey(const ValueKey('tutorial-card')), findsOneWidget);
      expect(_currentGame<TurnBasedView>(tester).tutorial, isNotNull);
    });
  });

  group('a word that counts', () {
    testWidgets('is heard, felt and scored on screen at ten times the rule '
        'score', (tester) async {
      final recorder = _Recorder();
      final game = await _openGame<TurnBasedView>(
        tester,
        GameMode.main,
        dictionary: Dictionary(_tutorialWords),
        tutorial: true,
        recorder: recorder,
      );
      final rules = game.game;
      expect(_textOf(tester, 'score'), '0');

      await tester.tapAt(_slotOnScreen(tester, game, 1));
      await tester.pump();
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(3, 5)));
      await _pumpFor(tester, 1200);

      expect(game.busy, isFalse);
      expect(game.lastWord, 'KEDİ');
      expect(game.displayedScore, rules.score);
      expect(rules.score, greaterThan(0));
      expect(_textOf(tester, 'score'), '${rules.score * 10}');
      expect(shownPoints(rules.score), rules.score * 10);
      expect(_textOf(tester, 'word-count'), '1');
      // No tile component is left behind where the word was.
      expect(
        game.board.tiles.length,
        rules.board.tileCount + rules.tray.length,
      );

      expect(
        recorder.sound.kinds,
        containsAllInOrder([
          SoundKind.select,
          SoundKind.land,
          SoundKind.word,
          SoundKind.burst,
        ]),
      );
      expect(
        recorder.sound.cues.firstWhere((cue) => cue.kind == SoundKind.word),
        isA<SoundCue>().having((cue) => cue.letters, 'letters', 4),
      );
      expect(
        recorder.haptics.pulses,
        containsAllInOrder([HapticStrength.light, HapticStrength.medium]),
      );
    });

    testWidgets('twice in a row makes a streak', (tester) async {
      final recorder = _Recorder();
      final game = await _openGame<TurnBasedView>(
        tester,
        GameMode.main,
        dictionary: Dictionary(_tutorialWords),
        tutorial: true,
        recorder: recorder,
      );
      expect(_textOf(tester, 'streak'), '-');

      await tester.tapAt(_slotOnScreen(tester, game, 1));
      await tester.pump();
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(3, 5)));
      await _pumpFor(tester, 1200);
      await tester.tap(find.byKey(const ValueKey('tutorial-continue')));
      await tester.pump();
      await tester.tapAt(_slotOnScreen(tester, game, 2));
      await tester.pump();
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(5, 5)));
      await _pumpFor(tester, 1200);

      expect(game.game.streak, 2);
      expect(_textOf(tester, 'streak'), 'x2');
      expect(recorder.sound.kinds, contains(SoundKind.streak));
      expect(recorder.haptics.pulses, contains(HapticStrength.heavy));
    });

    testWidgets('makes no sound when sound is switched off', (tester) async {
      final recorder = _Recorder(stored: {'sound': 'off', 'haptics': 'off'});
      final game = await _openGame<TurnBasedView>(
        tester,
        GameMode.main,
        dictionary: Dictionary(_tutorialWords),
        tutorial: true,
        recorder: recorder,
      );

      await tester.tapAt(_slotOnScreen(tester, game, 1));
      await tester.pump();
      await tester.tapAt(_cellOnScreen(tester, game, const Cell(3, 5)));
      await _pumpFor(tester, 1200);

      expect(game.game.words, ['KEDİ']);
      expect(recorder.sound.cues, isEmpty);
      expect(recorder.sound.unlocks, 0);
      expect(recorder.haptics.pulses, isEmpty);
    });
  });

  group('main mode', () {
    testWidgets('states the reading directions and the shortest word', (
      tester,
    ) async {
      await _openGame<TurnBasedView>(tester, GameMode.main);

      final strip = find.byKey(const ValueKey('rules-strip'));
      for (final text in ['soldan sağa', 'yukarıdan aşağıya', 'en az 3 harf']) {
        expect(
          find.descendant(of: strip, matching: find.text(text)),
          findsOneWidget,
        );
      }
      expect(find.byKey(const ValueKey('first-move-hint')), findsOneWidget);
    });

    testWidgets('the rules sheet pauses the game while it is open', (
      tester,
    ) async {
      final game = await _openGame<TurnBasedView>(tester, GameMode.main);

      await tester.tap(find.byKey(const ValueKey('show-rules')));
      await _pumpFor(tester, 500);
      expect(find.byKey(const ValueKey('rules-sheet')), findsOneWidget);
      expect(game.paused, isTrue);

      await tester.tap(find.byKey(const ValueKey('close-rules')));
      await _pumpFor(tester, 500);
      expect(find.byKey(const ValueKey('rules-sheet')), findsNothing);
      expect(game.paused, isFalse);
    });

    testWidgets('a tap on a column drops the selected tray letter there', (
      tester,
    ) async {
      final game = await _openGame<TurnBasedView>(tester, GameMode.main);
      final rules = game.game;
      final first = rules.tray[0];

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(2, 3)));
      await _pumpFor(tester, 600);

      expect(rules.board.at(2, 7), first);
      expect(rules.board.tileCount, 1);
      expect(rules.tray, isNot(contains(first)));
      expect(game.hasInteracted, isTrue);
      expect(game.busy, isFalse);
    });

    testWidgets('a move plays out in under half a second', (tester) async {
      final game = await _openGame<TurnBasedView>(tester, GameMode.main);

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(2, 3)));
      await _pumpFor(tester, 400);

      expect(game.busy, isFalse);
    });

    testWidgets('a tray letter can be chosen by tapping it', (tester) async {
      final game = await _openGame<TurnBasedView>(tester, GameMode.main);
      final rules = game.game;
      final third = rules.tray[2];

      await tester.tapAt(_slotOnScreen(tester, game, 2));
      await tester.pump();
      expect(game.selectedSlot, 2);
      expect(rules.board.tileCount, 0);

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(5, 0)));
      await _pumpFor(tester, 600);
      expect(rules.board.at(5, 7), third);
    });

    testWidgets('a dragged letter falls into the column it is drawn over, '
        'above the finger', (tester) async {
      final game = await _openGame<TurnBasedView>(tester, GameMode.main);
      final rules = game.game;
      final second = rules.tray[1];
      final from = _slotOnScreen(tester, game, 1);
      // The finger rests just below the grid; the letter is drawn above it,
      // over the bottom row.
      final to =
          _cellOnScreen(tester, game, const Cell(0, 7)) +
          Offset(0, game.board.cell * 0.7);

      final gesture = await tester.startGesture(from);
      for (var step = 1; step <= 5; step++) {
        await gesture.moveTo(Offset.lerp(from, to, step / 5)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.board.highlightColumn, 0);
      await gesture.up();
      await _pumpFor(tester, 600);

      expect(rules.board.at(0, 7), second);
    });

    testWidgets('a letter let go below the grid returns to the tray', (
      tester,
    ) async {
      final game = await _openGame<TurnBasedView>(tester, GameMode.main);
      final rules = game.game;
      final from = _slotOnScreen(tester, game, 1);

      final gesture = await tester.startGesture(from);
      await gesture.moveTo(from + Offset(-game.board.cell, 4));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await _pumpFor(tester, 400);

      expect(rules.board.tileCount, 0);
      expect(rules.moves, 0);
    });
  });

  group('endless mode', () {
    testWidgets('the letter falls on its own, slowly at first', (tester) async {
      final game = await _openGame<RealtimeView>(tester, GameMode.endless);
      final rules = game.game;
      final startRow = rules.piece!.row;
      expect(rules.fallIntervalMs, 650);
      expect(_textOf(tester, 'speed'), '1');

      await _pumpFor(tester, rules.fallIntervalMs * 2 + 100);

      expect(rules.piece!.row, greaterThan(startRow));
    });

    testWidgets('the buttons steer and drop the letter', (tester) async {
      final game = await _openGame<RealtimeView>(tester, GameMode.endless);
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

    testWidgets('a tap on a column drops the letter there', (tester) async {
      final recorder = _Recorder();
      final game = await _openGame<RealtimeView>(
        tester,
        GameMode.endless,
        recorder: recorder,
      );
      final rules = game.game;
      final tile = rules.piece!.tile;

      await tester.tapAt(_cellOnScreen(tester, game, const Cell(0, 5)));
      await _pumpFor(tester, 600);

      expect(rules.board.at(0, 7), tile);
      expect(recorder.sound.kinds, contains(SoundKind.land));
    });

    testWidgets('a finger held on the board steers; lifting it drops', (
      tester,
    ) async {
      final game = await _openGame<RealtimeView>(tester, GameMode.endless);
      final rules = game.game;
      final tile = rules.piece!.tile;

      final gesture = await tester.startGesture(
        _cellOnScreen(tester, game, const Cell(0, 5)),
      );
      await tester.pump();
      expect(rules.piece!.col, 0);
      expect(rules.board.tileCount, 0);

      await gesture.moveTo(_cellOnScreen(tester, game, const Cell(4, 6)));
      await tester.pump();
      expect(rules.piece!.col, 4);
      expect(game.board.highlightColumn, 4);
      expect(rules.board.tileCount, 0);

      await gesture.up();
      await _pumpFor(tester, 600);
      expect(rules.board.at(4, 7), tile);
    });

    testWidgets('sliding off the board before lifting does not drop', (
      tester,
    ) async {
      final game = await _openGame<RealtimeView>(tester, GameMode.endless);
      final rules = game.game;
      final tile = rules.piece!.tile;

      final gesture = await tester.startGesture(
        _cellOnScreen(tester, game, const Cell(1, 5)),
      );
      await tester.pump();
      await gesture.moveTo(
        _cellOnScreen(tester, game, const Cell(1, 7)) +
            Offset(0, game.board.cell * 1.5),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(rules.piece!.tile, tile);
      expect(rules.piece!.col, 1);
      expect(rules.board.tileCount, 0);
    });

    testWidgets('the arrow keys steer and drop the letter', (tester) async {
      final game = await _openGame<RealtimeView>(tester, GameMode.endless);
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
      final recorder = _Recorder();
      final game = await _openGame<RealtimeView>(
        tester,
        GameMode.endless,
        recorder: recorder,
      );

      for (var drop = 0; drop < 40 && !game.finished; drop++) {
        game.dropNow();
        await _pumpFor(tester, 500);
      }

      expect(game.game.isOver, isTrue);
      expect(find.byKey(const ValueKey('game-over')), findsOneWidget);
      expect(find.text('Oyun bitti'), findsOneWidget);
      expect(_textOf(tester, 'final-score'), '${game.game.score * 10}');
      expect(recorder.sound.kinds.last, SoundKind.gameOver);

      await tester.tap(find.byKey(const ValueKey('play-again')));
      await _pumpFor(tester, 300);

      final next = _currentGame<RealtimeView>(tester);
      expect(next, isNot(same(game)));
      expect(next.session.isOver, isFalse);
      expect(next.session.board.tileCount, 0);
      expect(find.byKey(const ValueKey('game-over')), findsNothing);
    });
  });

  group('bonus mode', () {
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

    testWidgets('says how words are picked', (tester) async {
      await _openGame<TapSelectView>(tester, GameMode.bonus);

      final strip = find.byKey(const ValueKey('rules-strip'));
      for (final text in [
        'komşu harfler, her yöne',
        'en az 3 harf',
        'Gönder ile onayla',
      ]) {
        expect(
          find.descendant(of: strip, matching: find.text(text)),
          findsOneWidget,
        );
      }
    });

    testWidgets('tapping touching letters spells a word; Gönder clears it and '
        'the waiting letters fall in', (tester) async {
      final word = bottomRowWord();
      final recorder = _Recorder();
      final game = await _openGame<TapSelectView>(
        tester,
        GameMode.bonus,
        dictionary: Dictionary([word]),
        recorder: recorder,
      );
      final rules = game.game;
      final before = rules.board.tileCount;
      final rain = rules.incoming.length;

      for (var col = 0; col < 3; col++) {
        await tester.tapAt(_cellOnScreen(tester, game, Cell(col, 7)));
        await tester.pump();
      }
      expect(rules.currentWord, word);
      expect(
        _textOf(tester, 'current-word'),
        '$word  +${rules.currentWordScore * 10}',
      );
      expect(
        recorder.sound.cues.map((cue) => cue.toString()),
        containsAllInOrder(['select(1,0)', 'select(2,0)', 'select(3,0)']),
      );

      await tester.tap(find.byKey(const ValueKey('submit-word')));
      await _pumpFor(tester, 2000);

      expect(rules.words, [word]);
      expect(rules.board.tileCount, before - 3 + rain);
      expect(rules.selection, isEmpty);
      expect(game.displayedScore, rules.score);
      expect(_textOf(tester, 'score'), '${rules.score * 10}');
      expect(game.busy, isFalse);
      expect(recorder.sound.kinds, contains(SoundKind.burst));
    });

    testWidgets('sliding over letters and lifting the finger submits the '
        'word', (tester) async {
      final word = bottomRowWord();
      final game = await _openGame<TapSelectView>(
        tester,
        GameMode.bonus,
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

    testWidgets('a word that is not in the dictionary stays on the board and '
        'is refused out loud', (tester) async {
      final recorder = _Recorder();
      final game = await _openGame<TapSelectView>(
        tester,
        GameMode.bonus,
        recorder: recorder,
      );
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
      expect(recorder.sound.kinds.last, SoundKind.reject);
    });

    testWidgets('Temizle drops the selection, Pas lets the letters fall', (
      tester,
    ) async {
      final game = await _openGame<TapSelectView>(tester, GameMode.bonus);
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

  group('on a phone', () {
    for (final size in _phoneViewports) {
      final name = '${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('the home screen fits $name', (tester) async {
        await _pumpApp(tester, _Recorder(canVibrate: false), size: size);
        await tester.pump();

        expect(tester.takeException(), isNull);
        final play = tester.getRect(find.byKey(const ValueKey('play-main')));
        expect(play.left, greaterThanOrEqualTo(0));
        expect(play.right, lessThanOrEqualTo(size.width));
        for (final key in ['play-endless', 'play-bonus', 'toggle-sound']) {
          final target = tester.getSize(find.byKey(ValueKey(key)));
          expect(target.height, greaterThanOrEqualTo(44), reason: key);
          expect(target.width, greaterThanOrEqualTo(44), reason: key);
        }
      });

      for (final mode in GameMode.values) {
        testWidgets('${mode.title} fits $name', (tester) async {
          final game = await _openGame<PrototypeGame>(tester, mode, size: size);

          expect(tester.takeException(), isNull);
          final area = tester.getRect(find.byKey(const ValueKey('board-area')));
          expect(area.bottom, lessThanOrEqualTo(size.height));
          // The whole grid, and whatever sits above and below it, is inside
          // the canvas.
          final board = game.board;
          expect(board.position.x, greaterThanOrEqualTo(0));
          expect(
            board.position.x + board.size.x,
            lessThanOrEqualTo(area.width),
          );
          expect(
            board.position.y - game.topCells * board.cell,
            greaterThanOrEqualTo(0),
          );
          expect(
            board.position.y + board.size.y + game.bottomCells * board.cell,
            lessThanOrEqualTo(area.height),
          );
          if (size.height >= 553) {
            expect(board.cell, greaterThanOrEqualTo(44));
          }

          final buttons = switch (mode) {
            GameMode.main => const <String>[],
            GameMode.endless => ['steer-left', 'drop-now', 'steer-right'],
            GameMode.bonus => ['clear-word', 'submit-word', 'pass-turn'],
          };
          for (final key in [...buttons, 'show-rules']) {
            final target = tester.getRect(find.byKey(ValueKey(key)));
            expect(target.height, greaterThanOrEqualTo(44), reason: key);
            expect(target.width, greaterThanOrEqualTo(44), reason: key);
            expect(target.bottom, lessThanOrEqualTo(size.height), reason: key);
          }
        });
      }

      testWidgets('the tutorial fits $name', (tester) async {
        final game = await _openGame<TurnBasedView>(
          tester,
          GameMode.main,
          dictionary: Dictionary(_tutorialWords),
          tutorial: true,
          size: size,
        );
        expect(tester.takeException(), isNull);

        await tester.tapAt(_slotOnScreen(tester, game, 1));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.tapAt(_cellOnScreen(tester, game, const Cell(3, 5)));
        await _pumpFor(tester, 1200);
        expect(tester.takeException(), isNull);

        // The card leaves the letters on the board and the tray in view.
        final card = tester.getRect(
          find.byKey(const ValueKey('tutorial-card')),
        );
        expect(
          card.bottom,
          lessThan(_cellOnScreen(tester, game, const Cell(0, 6)).dy),
        );
        for (final key in ['tutorial-skip', 'tutorial-continue']) {
          final target = tester.getSize(find.byKey(ValueKey(key)));
          expect(target.height, greaterThanOrEqualTo(44), reason: key);
          expect(target.width, greaterThanOrEqualTo(44), reason: key);
        }
      });
    }

    testWidgets('the tray letters are at least 44 points apart and in reach', (
      tester,
    ) async {
      final game = await _openGame<TurnBasedView>(
        tester,
        GameMode.main,
        size: const Size(320, 454),
      );

      final first = _slotOnScreen(tester, game, 0);
      final second = _slotOnScreen(tester, game, 1);
      expect(second.dx - first.dx, greaterThanOrEqualTo(44));
      // A touch 22 points off a letter's centre still picks it.
      await tester.tapAt(_slotOnScreen(tester, game, 2) + const Offset(22, 0));
      await tester.pump();
      expect(game.selectedSlot, 2);
    });

    testWidgets('the screens keep clear of the notch and the home bar', (
      tester,
    ) async {
      const size = Size(390, 844);
      const notch = 47.0;
      const homeBar = 34.0;
      final insets = ValueNotifier(EdgeInsets.zero);
      _useScreen(tester, size);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildWordrisTheme(),
          builder: (context, child) =>
              SafeAreaInsetsScope(insets: insets, child: child!),
          home: GameScreen(
            mode: GameMode.endless,
            language: Language.turkish,
            dictionary: Dictionary(const []),
            feedback: _Recorder().feedback,
            seed: 7,
          ),
        ),
      );
      await _pumpFor(tester, 300);
      final back = find.byTooltip('Ana ekrana dön');
      final drop = find.byKey(const ValueKey('drop-now'));
      expect(tester.getRect(back).top, lessThan(notch));

      insets.value = const EdgeInsets.only(top: notch, bottom: homeBar);
      await _pumpFor(tester, 300);

      expect(tester.takeException(), isNull);
      expect(tester.getRect(back).top, greaterThanOrEqualTo(notch));
      expect(
        tester.getRect(drop).bottom,
        lessThanOrEqualTo(size.height - homeBar),
      );
    });
  });
}
