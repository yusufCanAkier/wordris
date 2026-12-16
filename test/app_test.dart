import 'dart:io';
import 'dart:ui' show Locale, PictureRecorder, PointerDeviceKind;

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wordris/app/dictionary_repository.dart';
import 'package:wordris/app/feedback/game_feedback.dart';
import 'package:wordris/app/feedback/haptics.dart';
import 'package:wordris/app/feedback/key_value_store.dart';
import 'package:wordris/app/feedback/settings.dart';
import 'package:wordris/app/feedback/sound.dart';
import 'package:wordris/app/game/board_component.dart';
import 'package:wordris/app/game/effects.dart';
import 'package:wordris/app/game/prototype_game.dart';
import 'package:wordris/app/game/realtime_view.dart';
import 'package:wordris/app/game/tile_component.dart';
import 'package:wordris/app/game/turn_based_view.dart';
import 'package:wordris/app/game_mode.dart';
import 'package:wordris/app/l10n/texts.dart';
import 'package:wordris/app/launch_options.dart';
import 'package:wordris/app/platform/safe_area.dart';
import 'package:wordris/app/score_display.dart';
import 'package:wordris/app/screens/bonus_screen.dart';
import 'package:wordris/app/screens/duel_screen.dart';
import 'package:wordris/app/screens/endless_screen.dart';
import 'package:wordris/app/screens/joker_bar.dart';
import 'package:wordris/app/screens/level_screen.dart';
import 'package:wordris/app/screens/map_screen.dart';
import 'package:wordris/app/screens/play_widgets.dart';
import 'package:wordris/app/services/ad_consent.dart';
import 'package:wordris/app/services/analytics.dart';
import 'package:wordris/app/services/app_services.dart';
import 'package:wordris/app/services/interstitial_ads.dart';
import 'package:wordris/app/services/level_repository.dart';
import 'package:wordris/app/services/links.dart';
import 'package:wordris/app/services/rewarded_ads.dart';
import 'package:wordris/app/theme.dart';
import 'package:wordris/app/tutorial.dart';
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

  @override
  Future<Dictionary> loadWide(Language language) => load(language);
}

/// Reads the level files straight from the repository folder.
class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

class _RecordingAnalytics implements Analytics {
  final List<String> events = [];

  @override
  void log(String event, [Map<String, Object?> parameters = const {}]) =>
      events.add(event);
}

class _RecordingSound implements SoundPlayer {
  final List<SoundCue> cues = [];
  int unlocks = 0;

  Iterable<SoundKind> get kinds => cues.map((cue) => cue.kind);

  @override
  void unlock() => unlocks++;

  @override
  void play(SoundCue cue) => cues.add(cue);

  @override
  void restore() {}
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

/// The words the first levels teach with, and a few more to play on with.
const _words = ['KUŞ', 'KAZ', 'KAT', 'KEL', 'ÇAY', 'MASA'];

/// The app's services with recorders and fixed data in place of the real
/// things. The trial ad is over quickly.
AppServices _services({
  _Recorder? recorder,
  Dictionary? dictionary,
  DictionaryRepository? dictionaries,
  MemoryProgressStore? progress,
  bool adsFail = false,
  JokerInventory? jokers,
  DateTime Function()? clock,
  SaveVault? vault,
  Analytics? analytics,
  InterstitialAds? interstitials,
  AdConsent? adConsent,
  LinkOpener? openLink,
  bool endless = false,
}) => AppServices(
  feedback: (recorder ?? _Recorder()).feedback,
  dictionaries:
      dictionaries ?? _FixedDictionaries(dictionary ?? Dictionary(_words)),
  levels: LevelRepository(bundle: _FileBundle()),
  progress: progress,
  ads: FakeRewardedAds(
    fails: adsFail,
    duration: const Duration(milliseconds: 400),
  ),
  analytics: analytics ?? _RecordingAnalytics(),
  interstitials: interstitials,
  adConsent: adConsent,
  openLink: openLink ?? (_) async => true,
  jokers: jokers,
  clock: clock,
  vault: vault,
  endlessEnabled: endless,
);

/// Counts the ads shown between games; one is always loaded.
class _CountingInterstitials implements InterstitialAds {
  int shown = 0;

  @override
  Future<InterstitialResult> showIfReady(BuildContext context) async {
    shown++;
    return InterstitialResult.shown;
  }
}

/// Stands in for what ads have to ask first, and for the way back to it.
class _FakeConsent implements AdConsent {
  _FakeConsent({this.asks = false, this.hasPrivacyOptions = false});

  /// Whether something is still to be asked.
  bool asks;
  final calls = <String>[];

  @override
  bool hasPrivacyOptions;

  @override
  final Listenable changes = Listenable.merge(const []);

  @override
  Future<void> prepare() async => calls.add('prepare');

  @override
  Future<bool> settle(BuildContext context) async {
    calls.add('settle');
    final asked = asks;
    asks = false;
    return asked;
  }

  @override
  Future<void> showPrivacyOptions() async => calls.add('options');
}

SaveVault _vaultIn(KeyValueStore store) =>
    SaveVault(read: store.read, write: store.write);

/// The Turkish word list of the game, for the levels that are played as
/// they ship.
final _turkish = Dictionary.fromLines(
  File('assets/dict/tr.txt').readAsStringSync(),
);

/// Progress with the first [completed] levels done.
MemoryProgressStore _progressAfter(int completed) =>
    MemoryProgressStore()..unlockThrough(completed + 1);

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

/// Every viewport in every language the screens speak: the English texts
/// are longer in places and have to fit as well.
final _phoneScreens = [
  for (final language in UiLanguage.values)
    for (final size in _phoneViewports) (language, size),
];

String _screenName(UiLanguage language, Size size) =>
    '${size.width.toInt()}x${size.height.toInt()}'
    '${language == UiLanguage.turkish ? '' : ' in ${language.name}'}';

/// Makes the device, and with it the screens, speak [language]; every test
/// starts in Turkish (`flutter_test_config.dart`).
void _speak(WidgetTester tester, UiLanguage language) {
  tester.platformDispatcher.localeTestValue = Locale(language.code);
  tester.platformDispatcher.localesTestValue = [Locale(language.code)];
  useUiLanguage(language);
}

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

Future<void> _pumpApp(
  WidgetTester tester, {
  AppServices? services,
  LaunchOptions launchOptions = const LaunchOptions(),
  Size size = _phone,
}) async {
  _useScreen(tester, size);
  final all = services ?? _services();
  // The words, levels and scripted moves of these tests are Turkish
  // whatever the screens speak; a player with no choice of their own would
  // get the words of the screens' language.
  if (texts.language != UiLanguage.turkish) {
    all.feedback.settings.gameLanguage ??= Language.turkish.code;
  }
  await tester.pumpWidget(
    WordrisApp(services: all, launchOptions: launchOptions),
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Size size = _phone,
}) async {
  _useScreen(tester, size);
  await tester.pumpWidget(
    MaterialApp(theme: buildWordrisTheme(), home: screen),
  );
  await _pumpFor(tester, 300);
}

/// A level made for a test: an empty 6 x 8 board and one word to clear,
/// unless told otherwise.
LevelSpec _level({
  int id = 12,
  LevelKind kind = LevelKind.normal,
  int width = 6,
  int height = 8,
  int prefillRows = 0,
  List<ObstacleGroup> obstacles = const [],
  List<Goal> goals = const [WordsGoal(1)],
  int minWordLength = 3,
  GuideLevel guide = GuideLevel.none,
  StarThresholds stars = const StarThresholds(three: 3, two: 5),
  String? script,
}) => LevelSpec(
  id: id,
  kind: kind,
  width: width,
  height: height,
  prefillRows: prefillRows,
  obstacles: obstacles,
  goals: goals,
  assist: 0,
  minWordLength: minWordLength,
  guide: guide,
  stars: {'tr': stars},
  script: script,
);

/// A board with KU and ÇA on the floor; Ş and Y, the first two letters of
/// the tray, complete KUŞ and ÇAY.
const _twoWords = LevelScript(layout: ['KU.ÇA.'], tray: ['Ş', 'Y', 'B']);

/// A board whose letters make no word as they stand, and where a K above
/// a U on a Ş, or above an A on a Z or a T, would: a mix helps the K of the
/// tray.
const _stuck = LevelScript(layout: ['ŞZŞTŞZ', 'UAUAUA'], tray: ['K', 'B', 'B']);

/// An endless game that starts on a stack.
class _StackedEndless extends RealtimeGame {
  _StackedEndless(List<String> rows)
    : super(
        language: Language.turkish,
        dictionary: Dictionary(_words),
        seed: 7,
      ) {
    placeStartingRows(rows);
  }
}

/// A level that is lost after five moves: a 5 x 6 board with one row free
/// and no word to make.
LevelSpec _crowdedLevel({int id = 20}) => _level(
  id: id,
  width: 5,
  height: 6,
  prefillRows: 5,
  goals: const [WordsGoal(3)],
);

Future<LevelScreenState> _openLevel(
  WidgetTester tester,
  LevelSpec level, {
  LevelScript? script,
  AppServices? services,
  Dictionary? dictionary,
  Size size = _phone,
}) async {
  await _pumpScreen(
    tester,
    LevelScreen(
      services: services ?? _services(),
      language: Language.turkish,
      dictionary: dictionary ?? Dictionary(_words),
      level: level,
      script: script,
    ),
    size: size,
  );
  return _levelScreen(tester);
}

LevelScreenState _levelScreen(WidgetTester tester) {
  final state = tester.state<LevelScreenState>(find.byType(LevelScreen));
  expect(state.view.isLoaded, isTrue);
  return state;
}

Future<BonusScreenState> _openBonus(
  WidgetTester tester, {
  AppServices? services,
  Dictionary? dictionary,
  int number = 1,
  Size size = _phone,
}) async {
  await _pumpScreen(
    tester,
    BonusScreen(
      services: services ?? _services(),
      language: Language.turkish,
      dictionary: dictionary ?? Dictionary(const []),
      number: number,
    ),
    size: size,
  );
  final state = tester.state<BonusScreenState>(find.byType(BonusScreen));
  expect(state.view.isLoaded, isTrue);
  return state;
}

Future<EndlessScreenState> _openEndless(
  WidgetTester tester, {
  AppServices? services,
  Dictionary? dictionary,
  bool intro = false,
  Size size = _phone,
}) async {
  final all = services ?? _services();
  if (!intro) all.endlessIntroSeen = true;
  await _pumpScreen(
    tester,
    EndlessScreen(
      services: all,
      language: Language.turkish,
      dictionary: dictionary ?? Dictionary(const []),
      seed: 7,
    ),
    size: size,
  );
  return _endlessScreen(tester);
}

EndlessScreenState _endlessScreen(WidgetTester tester) {
  final state = tester.state<EndlessScreenState>(find.byType(EndlessScreen));
  expect(state.view.isLoaded, isTrue);
  return state;
}

/// A duel made for a test: KU and ÇA on the floor, Ş and Y in the tray
/// to complete KUŞ and ÇAY with, and only B after them.
DuelGame _duel({
  List<String> rows = const ['KU.ÇA.'],
  int turns = 1,
  Dictionary? dictionary,
  DuelSide starts = DuelSide.first,
}) => DuelGame(
  language: Language.turkish,
  dictionary: dictionary ?? Dictionary(_words),
  seed: 5,
  rules: const GameRules(assistChance: 0, crowdedBoardAssist: 0),
  turnsPerSide: turns,
  startingRows: rows,
  openingLetters: const ['Ş', 'Y', 'B', 'B', 'B', 'B', 'B', 'B', 'B', 'B'],
  starts: starts,
);

/// A duel with one word in it: KUŞ, for whoever drops the Ş.
DuelGame _oneWordDuel() => _duel(rows: const ['KU....']);

/// A rival that takes every word it can.
const _sharp = RivalSkill(notice: 1, care: 0);

/// Opens a duel against [rival] (null: two players) on [game].
Future<DuelScreenState> _openDuel(
  WidgetTester tester, {
  int? rival = 1,
  DuelGame? game,
  AppServices? services,
  RivalSkill? skill = _sharp,
  bool intro = false,
  Size size = _phone,
}) async {
  final all = services ?? _services();
  if (!intro) all.markSeen('duel_intro');
  final duel = game ?? _duel();
  await _pumpScreen(
    tester,
    DuelScreen(
      services: all,
      language: Language.turkish,
      dictionary: duel.dictionary,
      rival: rival,
      game: duel,
      skill: skill,
    ),
    size: size,
  );
  return _duelScreen(tester);
}

DuelScreenState _duelScreen(WidgetTester tester) {
  final state = tester.state<DuelScreenState>(find.byType(DuelScreen));
  expect(state.view.isLoaded, isTrue);
  return state;
}

Offset _onScreen(WidgetTester tester, PrototypeGame game, Vector2 inBoard) {
  final inCanvas = game.board.position + inBoard;
  return tester.getTopLeft(find.byKey(const ValueKey('board-area'))) +
      Offset(inCanvas.x, inCanvas.y);
}

/// Where [cell] of the board is on screen.
Offset _cellOnScreen(WidgetTester tester, PrototypeGame game, Cell cell) =>
    _onScreen(tester, game, game.board.centerOf(cell));

/// Where tray slot [slot] of a level is on screen.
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

Finder _key(String key) => find.byKey(ValueKey(key));

/// Picks tray slot [slot] and drops it into [column], then lets the move
/// play out.
Future<void> _move(
  WidgetTester tester,
  TurnBasedView view,
  int slot,
  int column,
) async {
  await tester.tapAt(_slotOnScreen(tester, view, slot));
  await tester.pump();
  // The bottom row: a card may lie over the top of the grid.
  final bottom = view.game.board.height - 1;
  await tester.tapAt(_cellOnScreen(tester, view, Cell(column, bottom)));
  await _pumpFor(tester, 1200);
}

/// Drops letters wherever there is room until the level is over.
Future<void> _fillBoard(WidgetTester tester, TurnBasedView view) async {
  for (var move = 0; move < 60 && !view.finished; move++) {
    for (var column = 0; column < view.game.board.width; column++) {
      if (view.game.canDrop(column)) {
        view.dropSelected(column);
        break;
      }
    }
    await _pumpFor(tester, 600);
  }
  await _pumpFor(tester, 600);
  expect(view.finished, isTrue);
}

/// Checks that the widgets with [keys] are big enough to hit and inside
/// the screen.
void _expectTouchTargets(
  WidgetTester tester,
  Iterable<String> keys,
  Size screen,
) {
  for (final key in keys) {
    final target = tester.getRect(_key(key));
    expect(target.height, greaterThanOrEqualTo(44), reason: key);
    expect(target.width, greaterThanOrEqualTo(44), reason: key);
    expect(target.top, greaterThanOrEqualTo(0), reason: key);
    expect(target.left, greaterThanOrEqualTo(0), reason: key);
    expect(target.right, lessThanOrEqualTo(screen.width), reason: key);
    expect(target.bottom, lessThanOrEqualTo(screen.height), reason: key);
  }
}

/// Checks that the grid, and whatever sits above and below it, is inside
/// the canvas and the canvas inside the screen.
void _expectBoardFits(WidgetTester tester, PrototypeGame game, Size screen) {
  final area = tester.getRect(_key('board-area'));
  expect(area.bottom, lessThanOrEqualTo(screen.height));
  final board = game.board;
  expect(board.position.x, greaterThanOrEqualTo(0));
  expect(board.position.x + board.size.x, lessThanOrEqualTo(area.width));
  expect(
    board.position.y - game.topCells * board.cell,
    greaterThanOrEqualTo(0),
  );
  expect(
    board.position.y + board.size.y + game.bottomCells * board.cell,
    lessThanOrEqualTo(area.height),
  );
  if (screen.height >= 553) {
    expect(board.cell, greaterThanOrEqualTo(44));
  }
}

void main() {
  setUpAll(() async {
    // The fonts the app ships with, so that text is as wide as on a phone;
    // the test font is far wider.
    const fonts = {
      'Nunito': ['SemiBold', 'Bold', 'Black'],
    };
    for (final MapEntry(key: family, value: weights) in fonts.entries) {
      final loader = FontLoader(family);
      for (final weight in weights) {
        loader.addFont(
          File('assets/fonts/$family-$weight.ttf')
              .readAsBytes()
              .then(ByteData.sublistView),
        );
      }
      await loader.load();
    }
  });

  group('home screen', () {
    testWidgets('shows the address of the privacy policy when the browser '
        'does not open', (tester) async {
      await _pumpApp(tester, services: _services(openLink: (_) async => false));
      await tester.pump();

      await tester.ensureVisible(_key('privacy-policy'));
      await tester.tap(_key('privacy-policy'));
      await tester.pump();

      expect(
        find.textContaining('https://lettiko.diagrun.com/privacy/'),
        findsOneWidget,
      );
    });

    testWidgets('leads with the duel, then the next level, then the map', (
      tester,
    ) async {
      await _pumpApp(tester);

      expect(find.text('Lettiko'), findsOneWidget);
      expect(find.text('Kelimeyi rakibinden önce kur'), findsOneWidget);
      expect(find.text('Kapışma'), findsOneWidget);
      expect(find.text('Bölümler'), findsOneWidget);
      expect(_textOf(tester, 'play-level'), 'Bölüm 1');
      expect(find.text('Harita'), findsOneWidget);
      // The duel comes first and is the biggest button on the screen.
      final duel = tester.getRect(_key('play-duel'));
      final play = tester.getRect(_key('play-main'));
      final map = tester.getRect(_key('open-map'));
      expect(duel.bottom, lessThanOrEqualTo(play.top));
      expect(duel.height, greaterThan(play.height));
      expect(play.bottom, lessThanOrEqualTo(map.top));
      expect(map.width, play.width);
      expect(map.height, greaterThanOrEqualTo(44));
    });

    testWidgets('a build without the endless mode does not speak of it', (
      tester,
    ) async {
      await _pumpApp(tester, services: _services(progress: _progressAfter(10)));

      expect(_key('play-endless'), findsNothing);
      expect(find.textContaining('Sonsuz'), findsNothing);
    });

    testWidgets('a build with the endless mode offers it beside the map', (
      tester,
    ) async {
      await _pumpApp(tester, services: _services(endless: true));

      expect(find.text('Sonsuz mod'), findsOneWidget);
      final play = tester.getRect(_key('play-main'));
      for (final side in ['open-map', 'play-endless']) {
        final size = tester.getSize(_key(side));
        expect(play.width, greaterThan(size.width * 1.8));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    });

    testWidgets('Bölümler opens the first level; the way back leads home', (
      tester,
    ) async {
      final dictionaries = _FixedDictionaries(Dictionary(_words));
      await _pumpApp(tester, services: _services(dictionaries: dictionaries));

      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);
      expect(_levelScreen(tester).game.level.id, 1);
      expect(_textOf(tester, 'level-number'), '1');
      expect(dictionaries.requested, [Language.turkish]);

      await tester.tap(_key('leave-game'));
      await _pumpFor(tester, 600);
      expect(find.byType(LevelScreen), findsNothing);
      expect(find.text('Bölümler'), findsOneWidget);
    });

    testWidgets('carries on where the player is', (tester) async {
      final services = _services(progress: _progressAfter(6));
      await _pumpApp(tester, services: services);

      expect(_textOf(tester, 'play-level'), 'Devam: Bölüm 7');
      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);
      expect(_levelScreen(tester).game.level.id, 7);
    });

    testWidgets('the endless mode is locked until level 10 is done', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        services: _services(progress: _progressAfter(9), endless: true),
      );

      expect(find.text('10. bölümü bitirince açılır'), findsOneWidget);
      await tester.tap(_key('play-endless'));
      await _pumpFor(tester, 600);
      expect(find.byType(EndlessScreen), findsNothing);
      expect(
        find.text('Sonsuz mod, 10. bölümü bitirince açılır.'),
        findsOneWidget,
      );
    });

    testWidgets('the endless mode opens once level 10 is done', (tester) async {
      await _pumpApp(
        tester,
        services: _services(progress: _progressAfter(10), endless: true),
      );

      expect(
        find.text('Harfler kendiliğinden gelir, hız artar'),
        findsOneWidget,
      );
      await tester.tap(_key('play-endless'));
      await _pumpFor(tester, 600);
      expect(find.byType(EndlessScreen), findsOneWidget);
    });

    testWidgets('the map opens from its own button', (tester) async {
      await _pumpApp(tester);

      await tester.tap(_key('open-map'));
      await _pumpFor(tester, 600);
      expect(find.byType(MapScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Ana ekrana dön'));
      await _pumpFor(tester, 600);
      expect(find.byType(MapScreen), findsNothing);
    });

    testWidgets('plays with the chosen word language', (tester) async {
      final dictionaries = _FixedDictionaries(Dictionary(const ['SUN']));
      await _pumpApp(tester, services: _services(dictionaries: dictionaries));

      await tester.tap(find.text('English'));
      await tester.pump();
      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);

      expect(dictionaries.requested, [Language.english]);
      expect(_levelScreen(tester).game.language, Language.english);
    });

    testWidgets('"Nasıl oynanır?" opens the first level again', (tester) async {
      await _pumpApp(tester, services: _services(progress: _progressAfter(8)));

      await tester.ensureVisible(_key('how-to-play'));
      await tester.tap(_key('how-to-play'));
      await _pumpFor(tester, 600);
      expect(_levelScreen(tester).game.level.id, 1);
      expect(_key('tutorial-card'), findsOneWidget);
    });

    testWidgets('the sound switch is remembered and silences the game', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpApp(tester, services: _services(recorder: recorder));
      expect(recorder.settings.soundOn, isTrue);

      await tester.tap(_key('toggle-sound'));
      await tester.pump();
      expect(recorder.settings.soundOn, isFalse);
      expect(recorder.store.read('sound'), 'off');
      expect(AppSettings(recorder.store).soundOn, isFalse);

      recorder.feedback.play(SoundKind.word);
      expect(recorder.sound.cues, isEmpty);

      await tester.tap(_key('toggle-sound'));
      await tester.pump();
      recorder.feedback.play(SoundKind.word);
      expect(recorder.sound.kinds, [SoundKind.word]);
    });

    testWidgets('the vibration switch works where the device can vibrate', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpApp(tester, services: _services(recorder: recorder));

      recorder.feedback.buzz(HapticStrength.light);
      expect(recorder.haptics.pulses, [HapticStrength.light]);

      await tester.tap(_key('toggle-haptics'));
      await tester.pump();
      expect(recorder.settings.hapticsOn, isFalse);
      recorder.feedback.buzz(HapticStrength.heavy);
      expect(recorder.haptics.pulses, [HapticStrength.light]);
    });

    testWidgets('says so where the browser cannot vibrate', (tester) async {
      final recorder = _Recorder(canVibrate: false);
      await _pumpApp(tester, services: _services(recorder: recorder));

      expect(find.text('Bu tarayıcı titreşimi desteklemiyor.'), findsOneWidget);
      await tester.tap(_key('toggle-haptics'));
      await tester.pump();
      expect(recorder.settings.hapticsOn, isTrue);
    });

    testWidgets('a touch anywhere lets the browser start the sound', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpApp(tester, services: _services(recorder: recorder));

      await tester.tapAt(const Offset(5, 300));
      expect(recorder.sound.unlocks, 1);
    });
  });

  group('the look of the game', () {
    /// The screen on top has nothing of Material's own on it: no stock
    /// button, no stock icon, no stock dialog.
    void expectOwnParts(String screen) {
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is ButtonStyleButton ||
              widget is IconButton ||
              widget is Icon ||
              widget is InkResponse ||
              widget is Dialog ||
              widget is BottomSheet ||
              widget is SnackBar ||
              widget is ProgressIndicator,
        ),
        findsNothing,
        reason: screen,
      );
    }

    testWidgets('is one theme on every screen', (tester) async {
      await _pumpApp(tester);

      final home = Theme.of(tester.element(_key('play-main')));
      expect(home.scaffoldBackgroundColor, WordrisColors.ground);
      expect(home.textTheme.bodyMedium!.fontFamily, wordrisFont);

      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);
      expect(Theme.of(tester.element(_key('board-area'))), same(home));
      expect(
        _levelScreen(tester).view.children.whereType<TableComponent>(),
        hasLength(1),
      );
    });

    testWidgets('is built from the game\'s own buttons, signs and cards', (
      tester,
    ) async {
      final services = _services()..progress.unlockThrough(7);
      await _pumpApp(tester, services: services);
      expectOwnParts('home');

      await tester.ensureVisible(_key('reset-progress'));
      await tester.tap(_key('reset-progress'));
      await tester.pumpAndSettle();
      expect(_key('confirm-reset'), findsOneWidget);
      expectOwnParts('reset card');
      await tester.tap(_key('confirm-reset-no'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(_key('open-stats'));
      await tester.tap(_key('open-stats'));
      await _pumpFor(tester, 600);
      expectOwnParts('statistics');
      await tester.tap(find.byTooltip('Ana ekrana dön'));
      await _pumpFor(tester, 600);

      await tester.ensureVisible(_key('play-duel'));
      await tester.tap(_key('play-duel'));
      await _pumpFor(tester, 600);
      expect(find.byType(DuelLobbyScreen), findsOneWidget);
      expectOwnParts('rivals');
      await tester.tap(find.byTooltip('Ana ekrana dön'));
      await _pumpFor(tester, 600);

      await tester.tap(_key('open-map'));
      await _pumpFor(tester, 600);
      expectOwnParts('map');
      await tester.tap(_key('map-level-${services.progress.nextLevel}'));
      await tester.pumpAndSettle();
      expect(_key('level-sheet'), findsOneWidget);
      expectOwnParts('level sheet');
      await tester.tap(_key('start-level'));
      await _pumpFor(tester, 800);
      expect(find.byType(LevelScreen), findsOneWidget);
      expectOwnParts('level');

      await tester.tap(_key('show-rules'));
      await tester.pumpAndSettle();
      expect(_key('rules-sheet'), findsOneWidget);
      expectOwnParts('rules');
    });

    testWidgets('a letter is a round disc: the corners of its cell stay '
        'empty', (tester) async {
      const cell = 100.0;
      final recorder = PictureRecorder();
      TileComponent(const Tile(1, 'Ş'), letterScore: 4, cell: cell)
        ..update(0)
        ..render(Canvas(recorder));
      final pixels = await tester.runAsync(() async {
        final image = await recorder.endRecording().toImage(100, 100);
        return (await image.toByteData())!;
      });
      Color at(int x, int y) {
        final i = (y * 100 + x) * 4;
        return Color.fromARGB(
          pixels!.getUint8(i + 3),
          pixels.getUint8(i),
          pixels.getUint8(i + 1),
          pixels.getUint8(i + 2),
        );
      }

      for (final (x, y) in [(3, 3), (96, 3), (3, 96)]) {
        expect(at(x, y).a, 0, reason: '$x, $y');
      }
      // The face above the letter, and the darker rim beneath the face.
      expect(at(50, 10), WordrisColors.disc);
      expect(at(50, 92), WordrisColors.discEdge);
    });

    testWidgets('the word on the card over the board stands out from the '
        'card', (tester) async {
      final banner = WordBanner(
        words: const [('ÖRMEK', WordAxis.vertical)],
        points: 240,
        center: Vector2.zero(),
        cell: 100,
        maxWidth: 600,
      )..update(0);
      final width = banner.size.x.ceil();
      final height = banner.size.y.ceil();
      final recorder = PictureRecorder();
      banner.render(Canvas(recorder));
      final pixels = await tester.runAsync(() async {
        final image = await recorder.endRecording().toImage(width, height);
        return (await image.toByteData())!;
      });
      // Nothing else on the card is nearly white: its ground is dark, the
      // points are green and the arrow is coral.
      var light = 0;
      for (var i = 0; i < width * height * 4; i += 4) {
        final color = Color.fromARGB(
          255,
          pixels!.getUint8(i),
          pixels.getUint8(i + 1),
          pixels.getUint8(i + 2),
        );
        if (color.computeLuminance() > 0.7) light++;
      }
      expect(light, greaterThan(width * height ~/ 50));
    });
  });

  group('launch options', () {
    LaunchOptions parse(String query) =>
        LaunchOptions.fromUri(Uri.parse('https://example.org/wordris/?$query'));

    test('ignore values they do not know', () {
      final options = parse('mod=yok&dil=xx&tohum=abc&bolum=-3&ilerleme=x');
      expect(options.mode, isNull);
      expect(options.language, isNull);
      expect(options.seed, isNull);
      expect(options.level, isNull);
      expect(options.completed, isNull);
      expect(options.adsFail, isFalse);
    });

    test('name the places, also by the names of the first prototype', () {
      expect(parse('mod=ana').mode, GameMode.main);
      expect(parse('mod=sonsuz').mode, GameMode.endless);
      expect(parse('mod=bonus').mode, GameMode.bonus);
      expect(parse('mod=harita').mode, GameMode.map);
      expect(parse('mod=kapisma').mode, GameMode.duel);
      expect(parse('mod=sira').mode, GameMode.main);
      expect(parse('mod=gercek').mode, GameMode.endless);
      expect(parse('mod=dokun').mode, GameMode.bonus);
    });

    test('can turn on the trial ads between games', () {
      expect(parse('bolum=3').trialInterstitials, isFalse);
      expect(parse('gecis=dene').trialInterstitials, isTrue);
      expect(parse('gecis=dene').interstitialsAtOnce, isFalse);
      expect(parse('gecis=hemen').trialInterstitials, isTrue);
      expect(parse('gecis=hemen').interstitialsAtOnce, isTrue);
    });

    test('carry a level, the progress, a bonus number and the ad switch', () {
      final options = parse('bolum=12&ilerleme=23&bonus=2&reklam=yok&dil=en');
      expect(options.level, 12);
      expect(options.completed, 23);
      expect(options.bonus, 2);
      expect(options.adsFail, isTrue);
      expect(options.language, Language.english);
      // The old link to the tutorial leads to the first level.
      expect(parse('ogretici=1').level, 1);
      expect(parse('ogretici=0').level, isNull);
    });

    testWidgets('a link can open a level, and the levels before it', (
      tester,
    ) async {
      final services = _services();
      await _pumpApp(
        tester,
        services: services,
        launchOptions: parse('bolum=12'),
      );
      await _pumpFor(tester, 600);

      expect(_levelScreen(tester).game.level.id, 12);
      expect(services.progress.nextLevel, 12);
      expect(services.progress.endlessUnlocked, isTrue);
    });

    testWidgets('a link can open the map with progress made', (tester) async {
      final services = _services();
      await _pumpApp(
        tester,
        services: services,
        launchOptions: parse('mod=harita&ilerleme=23'),
      );
      await _pumpFor(tester, 600);

      expect(find.byType(MapScreen), findsOneWidget);
      expect(services.progress.nextLevel, 24);
      expect(_key('map-level-24'), findsOneWidget);
      // The levels behind carry sample stars, so the map looks played.
      for (var id = 1; id <= 23; id++) {
        expect(
          services.progress.level(id)!.stars,
          inInclusiveRange(1, 3),
          reason: 'level $id',
        );
      }
      expect(_textOf(tester, 'total-stars'), '${services.progress.totalStars}');
      expect(services.progress.totalStars, greaterThan(23));

      await tester.tap(_key('map-level-23'));
      await _pumpFor(tester, 600);
      expect(find.text('Tekrar oyna'), findsOneWidget);
      expect(find.textContaining('en iyin'), findsNothing);
    });

    testWidgets('a link can open the endless mode with a letter sequence', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        services: _services(endless: true),
        launchOptions: parse('mod=sonsuz&tohum=42'),
      );
      await _pumpFor(tester, 600);

      expect(tester.widget<EndlessScreen>(find.byType(EndlessScreen)).seed, 42);
    });

    testWidgets('a link to the endless mode stays home in a build without it', (
      tester,
    ) async {
      await _pumpApp(tester, launchOptions: parse('mod=sonsuz&tohum=42'));
      await _pumpFor(tester, 600);

      expect(find.byType(EndlessScreen), findsNothing);
      expect(_key('play-duel'), findsOneWidget);
    });

    testWidgets('a link can open a bonus round', (tester) async {
      await _pumpApp(tester, launchOptions: parse('mod=bonus&bonus=2&dil=en'));
      await _pumpFor(tester, 600);

      final screen = tester.widget<BonusScreen>(find.byType(BonusScreen));
      expect(screen.number, 2);
      expect(screen.language, Language.english);
    });

    test('name the rival of a duel, or ask for two players', () {
      expect(parse('mod=kapisma').rival, isNull);
      expect(parse('mod=kapisma').twoPlayers, isFalse);
      expect(parse('mod=kapisma&rakip=3').rival, 3);
      expect(parse('mod=kapisma&rakip=iki').twoPlayers, isTrue);
      expect(parse('mod=kapisma&rakip=iki').rival, isNull);
    });

    testWidgets('a link can open the duel mode', (tester) async {
      await _pumpApp(tester, launchOptions: parse('mod=kapisma'));
      await _pumpFor(tester, 600);

      expect(find.byType(DuelLobbyScreen), findsOneWidget);
      expect(find.byType(DuelScreen), findsNothing);
    });

    testWidgets('a link can open a duel against a rival, and the rivals '
        'before it', (tester) async {
      final services = _services();
      await _pumpApp(
        tester,
        services: services,
        launchOptions: parse('mod=kapisma&rakip=3&tohum=42'),
      );
      await _pumpFor(tester, 600);

      final state = _duelScreen(tester);
      expect(state.rival, 3);
      expect(state.game.seed, 42);
      expect(services.progress.openRival, 3);
    });

    testWidgets('a link can open a duel for two players', (tester) async {
      await _pumpApp(tester, launchOptions: parse('mod=kapisma&rakip=iki'));
      await _pumpFor(tester, 600);

      expect(_duelScreen(tester).rival, isNull);
    });

    testWidgets('the main mode link opens the next level', (tester) async {
      await _pumpApp(tester, launchOptions: parse('mod=ana&ilerleme=3'));
      await _pumpFor(tester, 600);

      expect(_levelScreen(tester).game.level.id, 4);
    });
  });

  group('the first level', () {
    Future<TurnBasedView> open(
      WidgetTester tester, {
      _Recorder? recorder,
    }) async {
      await _pumpApp(tester, services: _services(recorder: recorder));
      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);
      return _levelScreen(tester).view;
    }

    testWidgets('only the pointed-out letter and column respond', (
      tester,
    ) async {
      final view = await open(tester);
      final rules = view.game;
      final tiles = rules.board.tileCount;
      expect(view.guidePhase, GuidePhase.pickLetter);
      expect(find.textContaining('Ş harfine dokun'), findsOneWidget);

      // The right column, but with the wrong letter still selected.
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(2, 4)));
      await _pumpFor(tester, 300);
      expect(rules.board.tileCount, tiles);

      // A letter the step is not about.
      await tester.tapAt(_slotOnScreen(tester, view, 2));
      await tester.pump();
      expect(view.selectedSlot, 0);
      expect(view.guidePhase, GuidePhase.pickLetter);

      await tester.tapAt(_slotOnScreen(tester, view, 1));
      await tester.pump();
      expect(view.selectedSlot, 1);
      expect(view.guidePhase, GuidePhase.pickColumn);
      expect(find.textContaining('parlayan sütuna dokun'), findsOneWidget);

      // A column the step is not about.
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 3)));
      await _pumpFor(tester, 300);
      expect(rules.board.tileCount, tiles);
      expect(view.guidePhase, GuidePhase.pickColumn);
    });

    testWidgets('teaches a word by doing, then lets the player finish the '
        'level', (tester) async {
      final view = await open(tester);
      final rules = view.game;
      expect(_textOf(tester, 'goal-strip'), '0/2');

      await _move(tester, view, 1, 2);
      expect(rules.words, ['KUŞ']);
      expect(view.guidePhase, GuidePhase.lesson);
      expect(
        find.text('Kelimeler soldan sağa okunur. En az 3 harf.'),
        findsOneWidget,
      );
      // Nothing can be played while the lesson is on screen.
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 3)));
      await _pumpFor(tester, 300);
      expect(rules.moves, 1);

      await tester.tap(_key('tutorial-continue'));
      await tester.pump();
      expect(view.guidePhase, isNull);
      expect(view.tutorialDone, isTrue);
      expect(_key('tutorial-card'), findsNothing);
      expect(_textOf(tester, 'goal-strip'), '1/2');
      // The same game goes on.
      expect(_levelScreen(tester).view, same(view));

      // K joins the E and L left on the floor.
      await _move(tester, view, 0, 2);
      expect(rules.words, ['KUŞ', 'KEL']);
      expect(_key('level-won'), findsOneWidget);
    });

    testWidgets('is passed with three stars in two moves and leads to the '
        'second level', (tester) async {
      final services = _services();
      await _pumpApp(tester, services: services);
      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);
      final view = _levelScreen(tester).view;

      await _move(tester, view, 1, 2);
      await tester.tap(_key('tutorial-continue'));
      await tester.pump();
      await _move(tester, view, 0, 2);

      expect(find.text('Bölüm 1 tamam!'), findsOneWidget);
      expect(_key('stars-3'), findsOneWidget);
      expect(services.progress.level(1)!.stars, 3);
      expect(services.progress.level(1)!.firstTry, isTrue);
      expect(services.progress.nextLevel, 2);

      await tester.tap(_key('next-level'));
      await _pumpFor(tester, 600);
      final next = _levelScreen(tester);
      expect(next.game.level.id, 2);
      expect(next.view, isNot(same(view)));
      expect(_key('level-won'), findsNothing);
      expect(_textOf(tester, 'level-number'), '2');
      // The second level teaches the other reading direction.
      expect(find.textContaining('K harfine dokun'), findsOneWidget);

      await tester.tap(_key('leave-game'));
      await _pumpFor(tester, 600);
      expect(_textOf(tester, 'play-level'), 'Devam: Bölüm 2');
    });

    testWidgets('cannot be lost: a full board loses its top row', (
      tester,
    ) async {
      final state = await _openLevel(
        tester,
        _level(id: 2, width: 5, height: 6, prefillRows: 5),
        dictionary: Dictionary(const []),
      );
      final view = state.view;

      for (var column = 0; column < 5; column++) {
        view.dropSelected(column);
        await _pumpFor(tester, 800);
      }

      expect(view.finished, isFalse);
      expect(state.game.isOver, isFalse);
      expect(state.game.board.tileCount, 25);
      expect(_key('level-lost'), findsNothing);
      // The view shows what the rules hold.
      expect(view.board.tiles.length, 25 + state.game.tray.length);
    });
  });

  group('a level', () {
    testWidgets('says what it asks for and what the stars cost', (
      tester,
    ) async {
      final state = await _openLevel(
        tester,
        _level(
          id: 30,
          kind: LevelKind.boss,
          goals: const [ScoreGoal(50), LongWordsGoal(2, 4)],
        ),
      );

      expect(_textOf(tester, 'level-number'), '30');
      expect(find.text('BOSS'), findsOneWidget);
      expect(_textOf(tester, 'move-count'), '0');
      expect(_textOf(tester, 'score'), '0');
      final goals = _key('goal-strip');
      for (final text in ['Puan  ', '0/500', '4+ harfli  ', '0/2']) {
        expect(
          find.descendant(of: goals, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      expect(_textOf(tester, 'star-moves'), '3 yıldız için 3 hamle kaldı');
      expect(find.text('en az 3 harf'), findsOneWidget);
      expect(state.game.progress, hasLength(2));
    });

    testWidgets('counts the moves down, star by star', (tester) async {
      final state = await _openLevel(
        tester,
        _level(goals: const [WordsGoal(9)]),
      );
      final view = state.view;

      for (final expected in [
        '3 yıldız için 2 hamle kaldı',
        '3 yıldız için 1 hamle kaldı',
        '2 yıldız için 2 hamle kaldı',
        '2 yıldız için 1 hamle kaldı',
        'hamle sınırı yok',
      ]) {
        view.dropSelected(state.game.moves % 6);
        await _pumpFor(tester, 600);
        expect(_textOf(tester, 'star-moves'), expected);
      }
      expect(_textOf(tester, 'move-count'), '5');
    });

    testWidgets('says so when words need four letters', (tester) async {
      final state = await _openLevel(
        tester,
        _level(minWordLength: 4),
        script: _twoWords,
      );
      expect(find.text('en az 4 harf'), findsOneWidget);

      // KUŞ has three letters: it stays.
      await _move(tester, state.view, 0, 2);
      expect(state.game.words, isEmpty);
      expect(state.game.board.tileCount, 5);
    });

    testWidgets('a word is heard, felt and scored on screen at ten times '
        'the rule score', (tester) async {
      final recorder = _Recorder();
      final state = await _openLevel(
        tester,
        _level(goals: const [WordsGoal(5)]),
        script: _twoWords,
        services: _services(recorder: recorder),
      );
      final view = state.view;
      final rules = state.game;

      // Another letter first, so that picking the Ş is a choice.
      await tester.tapAt(_slotOnScreen(tester, view, 1));
      await tester.pump();
      await _move(tester, view, 0, 2);

      expect(view.busy, isFalse);
      expect(view.lastWord, 'KUŞ');
      expect(view.displayedScore, rules.score);
      expect(rules.score, greaterThan(0));
      expect(_textOf(tester, 'score'), '${rules.score * 10}');
      expect(shownPoints(rules.score), rules.score * 10);
      expect(_textOf(tester, 'goal-strip'), '1/5');
      // No tile component is left behind where the word was.
      expect(
        view.board.tiles.length,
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
        isA<SoundCue>().having((cue) => cue.letters, 'letters', 3),
      );
      expect(
        recorder.haptics.pulses,
        containsAllInOrder([HapticStrength.light, HapticStrength.medium]),
      );
    });

    testWidgets('two words in a row make a streak', (tester) async {
      final recorder = _Recorder();
      final state = await _openLevel(
        tester,
        _level(goals: const [WordsGoal(5)]),
        script: _twoWords,
        services: _services(recorder: recorder),
      );

      await _move(tester, state.view, 0, 2);
      await _move(tester, state.view, 1, 5);

      expect(state.game.words, ['KUŞ', 'ÇAY']);
      expect(state.game.streak, 2);
      expect(recorder.sound.kinds, contains(SoundKind.streak));
      expect(recorder.haptics.pulses, contains(HapticStrength.heavy));
    });

    testWidgets('makes no sound when sound is switched off', (tester) async {
      final recorder = _Recorder(stored: {'sound': 'off', 'haptics': 'off'});
      final state = await _openLevel(
        tester,
        _level(goals: const [WordsGoal(5)]),
        script: _twoWords,
        services: _services(recorder: recorder),
      );

      await _move(tester, state.view, 0, 2);

      expect(state.game.words, ['KUŞ']);
      expect(recorder.sound.cues, isEmpty);
      expect(recorder.sound.unlocks, 0);
      expect(recorder.haptics.pulses, isEmpty);
    });

    testWidgets('the rules sheet pauses the game while it is open', (
      tester,
    ) async {
      final state = await _openLevel(tester, _level());

      await tester.tap(_key('show-rules'));
      await _pumpFor(tester, 500);
      expect(_key('rules-sheet'), findsOneWidget);
      expect(find.text('Bölüm 12 · kurallar'), findsOneWidget);
      expect(state.view.paused, isTrue);

      await tester.tap(_key('close-rules'));
      await _pumpFor(tester, 500);
      expect(_key('rules-sheet'), findsNothing);
      expect(state.view.paused, isFalse);
    });

    testWidgets('a tap on a column drops the selected tray letter there', (
      tester,
    ) async {
      final state = await _openLevel(tester, _level());
      final rules = state.game;
      final first = rules.tray[0];

      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(2, 3)));
      await _pumpFor(tester, 600);

      expect(rules.board.at(2, 7), first);
      expect(rules.board.tileCount, 1);
      expect(rules.tray, isNot(contains(first)));
      expect(state.view.hasInteracted, isTrue);
      expect(state.view.busy, isFalse);
    });

    testWidgets('a move plays out in under half a second', (tester) async {
      final state = await _openLevel(tester, _level());

      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(2, 3)));
      await _pumpFor(tester, 400);

      expect(state.view.busy, isFalse);
    });

    testWidgets('a tray letter can be chosen by tapping it', (tester) async {
      final state = await _openLevel(tester, _level());
      final rules = state.game;
      final third = rules.tray[2];

      await tester.tapAt(_slotOnScreen(tester, state.view, 2));
      await tester.pump();
      expect(state.view.selectedSlot, 2);
      expect(rules.board.tileCount, 0);

      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(5, 0)));
      await _pumpFor(tester, 600);
      expect(rules.board.at(5, 7), third);
    });

    testWidgets('a dragged letter falls into the column it is drawn over, '
        'above the finger', (tester) async {
      final state = await _openLevel(tester, _level());
      final view = state.view;
      final second = state.game.tray[1];
      final from = _slotOnScreen(tester, view, 1);
      // The finger rests just below the grid; the letter is drawn above it,
      // over the bottom row.
      final to =
          _cellOnScreen(tester, view, const Cell(0, 7)) +
          Offset(0, view.board.cell * 0.7);

      final gesture = await tester.startGesture(from);
      for (var step = 1; step <= 5; step++) {
        await gesture.moveTo(Offset.lerp(from, to, step / 5)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(view.board.highlightColumn, 0);
      await gesture.up();
      await _pumpFor(tester, 600);

      expect(state.game.board.at(0, 7), second);
    });

    testWidgets('a letter let go below the grid returns to the tray', (
      tester,
    ) async {
      final state = await _openLevel(tester, _level());
      final from = _slotOnScreen(tester, state.view, 1);

      final gesture = await tester.startGesture(from);
      await gesture.moveTo(from + Offset(-state.view.board.cell, 4));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await _pumpFor(tester, 400);

      expect(state.game.board.tileCount, 0);
      expect(state.game.moves, 0);
    });

    testWidgets('the restart button starts the level again with other '
        'letters', (tester) async {
      final state = await _openLevel(tester, _level(prefillRows: 2));
      final first = state.view;
      final board = state.game.board.toRows();

      await tester.tapAt(_cellOnScreen(tester, first, const Cell(2, 3)));
      await _pumpFor(tester, 600);
      expect(state.game.moves, 1);

      await tester.tap(_key('restart-level'));
      await _pumpFor(tester, 300);

      expect(state.view, isNot(same(first)));
      expect(state.game.attempt, 2);
      expect(state.game.moves, 0);
      expect(state.game.board.toRows(), board);
      expect(_textOf(tester, 'move-count'), '0');
    });
  });

  group('obstacles', () {
    testWidgets('are drawn as what they are and break on screen', (
      tester,
    ) async {
      // A stone right of where KUŞ clears and an iced letter above the U.
      final game = LevelGame(
        level: _level(goals: const [ObstaclesGoal()]),
        language: Language.turkish,
        dictionary: Dictionary(_words),
        script: const LevelScript(tray: ['Ş', 'B', 'C']),
        startingBoard: Board.fromRows(
          [
            '......',
            '......',
            '......',
            '......',
            '......',
            '......',
            '.Z....',
            'KU.#..',
          ],
          kinds: [
            '......',
            '......',
            '......',
            '......',
            '......',
            '......',
            '.*....',
            '......',
          ],
        ),
      );
      final recorder = _Recorder();
      final view = TurnBasedView(game, feedback: recorder.feedback);
      await _pumpScreen(tester, Scaffold(body: BoardArea(game: view)));

      Iterable<TileKind> kinds() => view.board.tiles.map((tile) => tile.kind);
      expect(kinds().where((kind) => kind == TileKind.stone), hasLength(1));
      expect(kinds().where((kind) => kind == TileKind.ice), hasLength(1));

      await tester.tapAt(_cellOnScreen(tester, view, const Cell(2, 3)));
      await _pumpFor(tester, 1500);

      expect(game.words, ['KUŞ']);
      expect(game.obstaclesLeft, 0);
      expect(game.isWon, isTrue);
      expect(view.won, isTrue);
      expect(view.finished, isTrue);
      // The stone is gone and the ice is off its letter.
      expect(kinds(), everyElement(TileKind.letter));
      expect(view.board.tiles.length, 1 + game.tray.length);
    });

    testWidgets('a level that introduces one explains it first', (
      tester,
    ) async {
      final services = _services(progress: _progressAfter(6));
      await _pumpApp(tester, services: services);
      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);
      final state = _levelScreen(tester);

      expect(state.game.level.id, 7);
      expect(_key('lesson-card'), findsOneWidget);
      expect(find.textContaining('Taş kelimeye girmez'), findsOneWidget);
      expect(
        state.view.board.tiles.where((tile) => tile.kind == TileKind.stone),
        hasLength(state.game.level.obstacleCount),
      );

      await tester.tap(_key('lesson-read'));
      await tester.pump();
      expect(_key('lesson-card'), findsNothing);
    });

    testWidgets('the card that explains a level leaves its letters in view on '
        'a phone held upright', (tester) async {
      for (final id in [3, 7, 12, 13, 22, 33, 38]) {
        await _pumpApp(
          tester,
          launchOptions: LaunchOptions(level: id),
          size: const Size(390, 844),
        );
        await _pumpFor(tester, 600);
        final state = _levelScreen(tester);
        final board = state.game.board;
        expect(state.game.level.id, id);
        expect(_key('lesson-card'), findsOneWidget, reason: 'level $id');

        final card = tester.getRect(
          find
              .ancestor(of: _key('note-text'), matching: find.byType(Container))
              .first,
        );
        // The highest row that holds anything; the floor on an empty board.
        var top = board.height - 1;
        for (var row = 0; row < board.height; row++) {
          for (var column = 0; column < board.width; column++) {
            if (board.tileAt(Cell(column, row)) != null && row < top) {
              top = row;
            }
          }
        }
        final highest = _cellOnScreen(tester, state.view, Cell(0, top));
        expect(
          card.bottom,
          lessThanOrEqualTo(highest.dy - state.view.board.cell / 2),
          reason: 'level $id',
        );
        _expectTouchTargets(tester, ['lesson-read'], const Size(390, 844));

        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('guidance', () {
    const script = LevelScript(layout: ['KU....'], tray: ['Ş', 'B', 'C']);

    testWidgets('the first levels show where the picked letter makes a word', (
      tester,
    ) async {
      final state = await _openLevel(
        tester,
        _level(guide: GuideLevel.full, goals: const [WordsGoal(5)]),
        script: script,
      );
      final view = state.view;

      expect(view.board.hintCells, {const Cell(2, 7): 'KUŞ'});

      await tester.tapAt(_slotOnScreen(tester, view, 1));
      await tester.pump();
      expect(view.board.hintCells, isEmpty);
    });

    testWidgets('the first levels point out a move after six seconds', (
      tester,
    ) async {
      final state = await _openLevel(
        tester,
        _level(guide: GuideLevel.full, goals: const [WordsGoal(5)]),
        script: script,
      );
      final view = state.view;

      await _pumpFor(tester, 5000);
      expect(view.isSuggesting, isFalse);
      await _pumpFor(tester, 1500);
      expect(view.isSuggesting, isTrue);
      expect(view.board.beckonCell, const Cell(2, 7));

      // Any touch takes the pointer away.
      await tester.tapAt(_slotOnScreen(tester, view, 1));
      await tester.pump();
      expect(view.isSuggesting, isFalse);
    });

    testWidgets('later levels wait fifteen seconds and help twice', (
      tester,
    ) async {
      final state = await _openLevel(
        tester,
        _level(guide: GuideLevel.idle, goals: const [WordsGoal(5)]),
        script: script,
      );
      final view = state.view;
      expect(view.board.hintCells, isEmpty);

      await _pumpFor(tester, 14000);
      expect(view.isSuggesting, isFalse);

      for (var time = 0; time < 2; time++) {
        await _pumpFor(tester, 15500);
        expect(view.isSuggesting, isTrue, reason: 'time ${time + 1}');
        await tester.tapAt(_slotOnScreen(tester, view, 1));
        await tester.pump();
        expect(view.isSuggesting, isFalse);
      }
      await _pumpFor(tester, 16000);
      expect(view.isSuggesting, isFalse);
    });

    testWidgets('levels without guidance never point', (tester) async {
      final state = await _openLevel(
        tester,
        _level(goals: const [WordsGoal(5)]),
        script: script,
      );

      await _pumpFor(tester, 16000);
      expect(state.view.isSuggesting, isFalse);
      expect(state.view.board.hintCells, isEmpty);
    });
  });

  group('winning a level', () {
    testWidgets('shows the stars and books the result', (tester) async {
      final recorder = _Recorder();
      final services = _services(
        recorder: recorder,
        progress: _progressAfter(11),
      );
      final state = await _openLevel(
        tester,
        _level(),
        script: _twoWords,
        services: services,
      );

      await _move(tester, state.view, 0, 2);

      expect(_key('level-won'), findsOneWidget);
      expect(find.text('Bölüm 12 tamam!'), findsOneWidget);
      expect(_key('stars-3'), findsOneWidget);
      expect(
        find.text('1 hamle · ${shownPoints(state.game.score)} puan · 1 kelime'),
        findsOneWidget,
      );
      final record = services.progress.level(12)!;
      expect(record.stars, 3);
      expect(record.bestMoves, 1);
      expect(services.progress.nextLevel, 13);
      expect(_key('bonus-unlocked'), findsNothing);
      expect(_key('endless-unlocked'), findsNothing);
      expect(recorder.sound.kinds, isNot(contains(SoundKind.gameOver)));
      expect((services.analytics as _RecordingAnalytics).events, [
        'level_start',
        'level_complete',
      ]);
    });

    testWidgets('the strip shows the stars won, not the ones still in reach', (
      tester,
    ) async {
      // The win comes on the last move that earns three stars.
      final state = await _openLevel(
        tester,
        _level(stars: const StarThresholds(three: 1, two: 5)),
        script: _twoWords,
      );
      StarRow strip() => tester.widget<StarRow>(
        find.descendant(
          of: _key('rules-strip'),
          matching: find.byType(StarRow),
        ),
      );
      expect(strip().filled, 3);
      expect(_textOf(tester, 'star-moves'), '3 yıldız için 1 hamle kaldı');

      await _move(tester, state.view, 0, 2);

      expect(_key('stars-3'), findsOneWidget);
      expect(strip().filled, 3);
      expect(_textOf(tester, 'star-moves'), '1 hamlede bitti');
    });

    testWidgets('fewer stars for more moves', (tester) async {
      final services = _services();
      final state = await _openLevel(
        tester,
        _level(),
        script: _twoWords,
        services: services,
      );
      final view = state.view;

      // Three moves that make nothing, then the word: four moves.
      for (final column in [5, 5, 5]) {
        await _move(tester, view, 2, column);
      }
      await _move(tester, view, 0, 2);

      expect(state.game.moves, 4);
      expect(_key('stars-2'), findsOneWidget);
      expect(services.progress.level(12)!.stars, 2);
    });

    testWidgets('the fifth level opens a bonus round', (tester) async {
      final services = _services(progress: _progressAfter(4));
      final state = await _openLevel(
        tester,
        _level(id: 5),
        script: _twoWords,
        services: services,
      );

      await _move(tester, state.view, 0, 2);

      expect(_key('bonus-unlocked'), findsOneWidget);
      expect(_key('endless-unlocked'), findsNothing);
      expect(services.progress.isBonusOpen(1), isTrue);
    });

    testWidgets('the tenth level opens the endless mode', (tester) async {
      final analytics = _RecordingAnalytics();
      final services = _services(
        progress: _progressAfter(9),
        analytics: analytics,
        endless: true,
      );
      final state = await _openLevel(
        tester,
        _level(id: 10),
        script: _twoWords,
        services: services,
      );

      await _move(tester, state.view, 0, 2);

      expect(_key('endless-unlocked'), findsOneWidget);
      expect(find.text('Sonsuz mod açıldı'), findsOneWidget);
      expect(_key('bonus-unlocked'), findsOneWidget);
      expect(services.progress.endlessUnlocked, isTrue);
      expect(analytics.events, contains('endless_unlocked'));
    });

    testWidgets('a build without the endless mode opens it silently: the '
        'record is kept for the build that brings it back', (tester) async {
      final analytics = _RecordingAnalytics();
      final services = _services(
        progress: _progressAfter(9),
        analytics: analytics,
      );
      final state = await _openLevel(
        tester,
        _level(id: 10),
        script: _twoWords,
        services: services,
      );

      await _move(tester, state.view, 0, 2);

      expect(_key('level-won'), findsOneWidget);
      expect(_key('endless-unlocked'), findsNothing);
      expect(find.textContaining('Sonsuz'), findsNothing);
      expect(_key('bonus-unlocked'), findsOneWidget);
      expect(services.progress.endlessUnlocked, isTrue);
      expect(analytics.events, isNot(contains('endless_unlocked')));
    });

    testWidgets('a replay opens nothing again and keeps the better result', (
      tester,
    ) async {
      final services = _services(progress: _progressAfter(9));
      final state = await _openLevel(
        tester,
        _level(id: 10),
        script: _twoWords,
        services: services,
      );
      await _move(tester, state.view, 0, 2);

      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 300);
      expect(_key('level-won'), findsNothing);
      expect(state.game.attempt, 2);

      for (final column in [5, 5, 5]) {
        await _move(tester, state.view, 2, column);
      }
      await _move(tester, state.view, 0, 2);

      expect(_key('stars-2'), findsOneWidget);
      expect(_key('endless-unlocked'), findsNothing);
      expect(services.progress.level(10)!.stars, 3);
    });

    testWidgets('"Sonraki bölüm" opens the next level in place', (
      tester,
    ) async {
      final services = _services(progress: _progressAfter(11));
      final state = await _openLevel(
        tester,
        _level(),
        script: _twoWords,
        services: services,
      );
      await _move(tester, state.view, 0, 2);

      await tester.tap(_key('next-level'));
      await _pumpFor(tester, 600);

      expect(state.game.level.id, 13);
      expect(_textOf(tester, 'level-number'), '13');
      expect(_key('level-won'), findsNothing);
      expect(state.game.moves, 0);
    });
  });

  group('ads between games', () {
    late DateTime now;
    late _CountingInterstitials interstitials;

    setUp(() {
      now = DateTime(2026, 12, 9, 14);
      interstitials = _CountingInterstitials();
    });

    AppServices services({
      int completed = 11,
      Dictionary? dictionary,
      AdConsent? adConsent,
    }) => _services(
      progress: _progressAfter(completed),
      dictionary: dictionary,
      clock: () => now,
      interstitials: interstitials,
      adConsent: adConsent,
    );

    Future<LevelScreenState> win(
      WidgetTester tester,
      AppServices all, {
      int level = 12,
    }) async {
      final state = await _openLevel(
        tester,
        _level(id: level),
        script: _twoWords,
        services: all,
      );
      await _move(tester, state.view, 0, 2);
      expect(_key('level-won'), findsOneWidget);
      return state;
    }

    testWidgets('come when a won level is left, and are logged', (
      tester,
    ) async {
      final all = services();
      now = now.add(const Duration(minutes: 5));
      final state = await win(tester, all);

      await tester.tap(_key('next-level'));
      await _pumpFor(tester, 600);

      expect(interstitials.shown, 1);
      expect(state.game.level.id, 13);
      expect(
        (all.analytics as _RecordingAnalytics).events,
        contains('interstitial_ad'),
      );
    });

    testWidgets('wait four minutes after the app was opened, and ninety '
        'seconds after another', (tester) async {
      final all = services();
      now = now.add(const Duration(minutes: 3));
      final state = await win(tester, all);

      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 300);
      expect(interstitials.shown, 0);
      expect(state.game.attempt, 2);

      now = now.add(const Duration(minutes: 2));
      await _move(tester, state.view, 0, 2);
      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 300);
      expect(interstitials.shown, 1);

      now = now.add(const Duration(seconds: 60));
      await _move(tester, state.view, 0, 2);
      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 300);
      expect(interstitials.shown, 1);
    });

    testWidgets('do not come in the first levels', (tester) async {
      final all = services(completed: 3);
      now = now.add(const Duration(minutes: 30));
      await win(tester, all, level: 4);
      expect(all.progress.completedLevels, lessThan(GameConfig.adsAfterLevel));

      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 300);

      expect(interstitials.shown, 0);
    });

    testWidgets('do not come after a lost level', (tester) async {
      final all = services(completed: 19, dictionary: Dictionary(const []));
      now = now.add(const Duration(minutes: 30));
      final state = await _openLevel(
        tester,
        _crowdedLevel(),
        services: all,
        dictionary: Dictionary(const []),
      );
      await _fillBoard(tester, state.view);

      await tester.tap(_key('retry-level'));
      await _pumpFor(tester, 300);

      expect(state.game.attempt, 2);
      expect(interstitials.shown, 0);
    });

    testWidgets('are put off by an ad that was watched for a reward', (
      tester,
    ) async {
      final all = services();
      now = now.add(const Duration(minutes: 30));
      final state = await win(tester, all);
      final watched = all.showRewardedAd(
        tester.element(find.byType(LevelScreen)),
        placement: 'joker',
        mode: EventMode.map,
        language: Language.turkish,
      );
      await _pumpFor(tester, 1000);
      expect(await watched, AdResult.rewarded);

      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 300);

      expect(state.game.attempt, 2);
      expect(interstitials.shown, 0);
    });

    testWidgets('give way to what has to be asked before any ad', (
      tester,
    ) async {
      final consent = _FakeConsent(asks: true);
      final all = services(adConsent: consent);
      now = now.add(const Duration(minutes: 30));
      final state = await win(tester, all);

      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 300);

      expect(consent.calls, ['settle']);
      expect(interstitials.shown, 0);
      expect(state.game.attempt, 2);
    });

    testWidgets('come after an endless game', (tester) async {
      final all = services();
      now = now.add(const Duration(minutes: 30));
      final state = await _openEndless(tester, services: all);
      for (var drop = 0; drop < 40 && !state.view.finished; drop++) {
        state.view.dropNow();
        await _pumpFor(tester, 500);
      }
      expect(_key('game-over'), findsOneWidget);

      await tester.tap(_key('play-again'));
      await _pumpFor(tester, 300);

      expect(interstitials.shown, 1);
      expect(state.game.isOver, isFalse);
    });

    testWidgets('the trial card of the browser closes and lets the game on', (
      tester,
    ) async {
      final all = _services(
        progress: _progressAfter(11),
        clock: () => now,
        interstitials: const FakeInterstitialAds(),
      );
      now = now.add(const Duration(minutes: 30));
      final state = await win(tester, all);

      await tester.tap(_key('replay-level'));
      await _pumpFor(tester, 400);
      expect(_key('fake-interstitial'), findsOneWidget);
      expect(state.game.attempt, 1);
      _expectTouchTargets(tester, ['close-interstitial'], _phone);

      await tester.tap(_key('close-interstitial'));
      await _pumpFor(tester, 400);

      expect(_key('fake-interstitial'), findsNothing);
      expect(state.game.attempt, 2);
    });
  });

  group('losing a level', () {
    testWidgets('a full board ends the attempt and offers a way on', (
      tester,
    ) async {
      final recorder = _Recorder();
      final services = _services(
        recorder: recorder,
        dictionary: Dictionary(const []),
      );
      final state = await _openLevel(
        tester,
        _crowdedLevel(),
        services: services,
        dictionary: Dictionary(const []),
      );

      await _fillBoard(tester, state.view);

      expect(state.game.isLost, isTrue);
      expect(_key('level-lost'), findsOneWidget);
      expect(find.text('Tahta doldu'), findsOneWidget);
      expect(find.text('Kelime: 0 / 3'), findsOneWidget);
      expect(recorder.sound.kinds.last, SoundKind.gameOver);
      expect(services.progress.consecutiveLosses(20), 1);
      expect(services.progress.level(20), isNull);
      // The very first continue is free.
      expect(
        find.text('ilk seferlik ücretsiz · üstten yer açılır'),
        findsOneWidget,
      );
    });

    testWidgets('the free continue makes room and the game goes on, once', (
      tester,
    ) async {
      final services = _services();
      final state = await _openLevel(
        tester,
        _crowdedLevel(),
        services: services,
        dictionary: Dictionary(const []),
      );
      final view = state.view;
      await _fillBoard(tester, view);

      await tester.tap(_key('continue-level'));
      await _pumpFor(tester, 1200);

      expect(_key('level-lost'), findsNothing);
      expect(state.view, same(view));
      expect(view.finished, isFalse);
      expect(state.game.isOver, isFalse);
      expect(state.game.continued, isTrue);
      expect(state.game.moves, 5);
      // Two letters gone from the top of each of the five columns.
      expect(state.game.board.tileCount, 20);
      expect(view.board.tiles.length, 20 + state.game.tray.length);
      expect(services.progress.freeContinueUsed, isTrue);
      expect(_key('fake-ad'), findsNothing);

      // The second time the board fills there is no continue left.
      await _fillBoard(tester, view);
      expect(_key('level-lost'), findsOneWidget);
      expect(_key('continue-level'), findsNothing);
      expect(services.progress.consecutiveLosses(20), 1);
    });

    testWidgets('a restart keeps the board and counts the loss', (
      tester,
    ) async {
      final services = _services();
      final state = await _openLevel(
        tester,
        _crowdedLevel(),
        services: services,
        dictionary: Dictionary(const []),
      );
      final board = state.game.board.toRows();
      await _fillBoard(tester, state.view);

      await tester.tap(_key('retry-level'));
      await _pumpFor(tester, 300);

      expect(_key('level-lost'), findsNothing);
      expect(state.game.attempt, 2);
      expect(state.game.moves, 0);
      expect(state.game.board.toRows(), board);
      expect(services.progress.consecutiveLosses(20), 1);
    });

    testWidgets('help grows after two losses in a row', (tester) async {
      final services = _services();
      final state = await _openLevel(
        tester,
        _crowdedLevel(),
        services: services,
        dictionary: Dictionary(const []),
      );
      expect(state.game.rules.assistChance, 0);

      for (var loss = 1; loss <= 2; loss++) {
        await _fillBoard(tester, state.view);
        await tester.tap(_key('retry-level'));
        await _pumpFor(tester, 300);
      }

      expect(services.progress.consecutiveLosses(20), 2);
      expect(state.game.attempt, 3);
      expect(state.game.rules.assistChance, closeTo(0.05, 1e-9));
    });

    testWidgets('later continues cost an ad', (tester) async {
      final progress = _progressAfter(19)..freeContinueUsed = true;
      final services = _services(progress: progress);
      final state = await _openLevel(
        tester,
        _crowdedLevel(),
        services: services,
        dictionary: Dictionary(const []),
      );
      await _fillBoard(tester, state.view);
      expect(find.text('reklam izle · üstten yer açılır'), findsOneWidget);

      await tester.tap(_key('continue-level'));
      await _pumpFor(tester, 200);
      expect(_key('fake-ad'), findsOneWidget);
      expect(find.text('Reklam (deneme)'), findsOneWidget);
      expect(state.game.isOver, isTrue);

      await _pumpFor(tester, 1400);
      expect(_key('fake-ad'), findsNothing);
      expect(_key('level-lost'), findsNothing);
      expect(state.game.isOver, isFalse);
      expect(progress.rewardedAdsToday, 1);
    });

    testWidgets('an ad that fails to load continues nothing', (tester) async {
      final progress = _progressAfter(19)..freeContinueUsed = true;
      final state = await _openLevel(
        tester,
        _crowdedLevel(),
        services: _services(progress: progress, adsFail: true),
        dictionary: Dictionary(const []),
      );
      await _fillBoard(tester, state.view);

      await tester.tap(_key('continue-level'));
      await _pumpFor(tester, 1600);

      expect(find.text('Reklam yüklenemedi. Sonra dene.'), findsOneWidget);
      expect(_key('level-lost'), findsOneWidget);
      expect(state.game.isOver, isTrue);
      expect(progress.rewardedAdsToday, 0);
      // The offer stays.
      expect(_key('continue-level'), findsOneWidget);
    });

    testWidgets('no ad is offered before level 5 is done', (tester) async {
      final progress = _progressAfter(3)..freeContinueUsed = true;
      final state = await _openLevel(
        tester,
        _crowdedLevel(id: 4),
        services: _services(progress: progress),
        dictionary: Dictionary(const []),
      );
      await _fillBoard(tester, state.view);

      expect(_key('level-lost'), findsOneWidget);
      expect(_key('continue-level'), findsNothing);
      expect(_key('retry-level'), findsOneWidget);
    });

    testWidgets('a win after a continue earns two stars at most', (
      tester,
    ) async {
      // Five rows drawn by hand, no word among them. Once the continue has
      // taken two letters off each column, an A on the first one reads AŞK
      // downwards.
      final services = _services();
      final state = await _openLevel(
        tester,
        _level(
          id: 20,
          width: 5,
          height: 6,
          stars: const StarThresholds(three: 10, two: 15),
        ),
        script: const LevelScript(
          layout: ['BCDFG', 'ŞDFGB', 'KFGBC', 'CGBCD', 'BBCDF'],
          tray: ['B', 'C', 'D'],
        ),
        services: services,
        dictionary: Dictionary(const ['AŞK']),
      );
      final view = state.view;
      // The three letters of the tray in turn, as a player would.
      for (var column = 0; column < 5; column++) {
        await _move(tester, view, column % 3, column);
      }
      expect(view.finished, isTrue);
      await tester.tap(_key('continue-level'));
      await _pumpFor(tester, 1200);

      // The new tray is dealt to help: it holds the A.
      final slot = state.game.tray.indexWhere((tile) => tile.letter == 'A');
      expect(slot, isNot(-1));
      await _move(tester, view, slot, 0);

      expect(state.game.words, ['AŞK']);
      expect(state.game.moves, 6);
      expect(_key('level-won'), findsOneWidget);
      expect(_key('stars-2'), findsOneWidget);
      expect(find.text('Devam kullanıldı: en çok 2 yıldız.'), findsOneWidget);
      expect(services.progress.level(20)!.stars, 2);
      expect(services.progress.level(20)!.firstTry, isFalse);
    });
  });

  group('map', () {
    Future<void> openMapScreen(
      WidgetTester tester,
      AppServices services, {
      Size size = _phone,
    }) async {
      await _pumpApp(tester, services: services, size: size);
      await tester.tap(_key('open-map'));
      await _pumpFor(tester, 600);
      expect(find.byType(MapScreen), findsOneWidget);
    }

    testWidgets('starts at level 1 with everything else locked', (
      tester,
    ) async {
      final services = _services();
      await openMapScreen(tester, services);

      expect(_textOf(tester, 'total-stars'), '0');
      final first = _key('map-level-1');
      expect(first, findsOneWidget);
      expect(
        find.descendant(of: first, matching: find.text('Oyna')),
        findsOneWidget,
      );
      for (final locked in ['map-level-2', 'map-level-3', 'map-bonus-1']) {
        expect(
          find.descendant(
            of: _key(locked),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is GameIcon &&
                  (widget.glyph == Glyph.lock || widget.glyph == Glyph.gift),
            ),
          ),
          findsOneWidget,
          reason: locked,
        );
      }

      await tester.tap(_key('map-level-3'));
      await _pumpFor(tester, 300);
      expect(find.text('Önce Bölüm 1 bitmeli.'), findsOneWidget);
      expect(_key('level-sheet'), findsNothing);

      await tester.tap(_key('map-bonus-1'));
      await _pumpFor(tester, 1500);
      expect(find.text('Bölüm 5 bitince açılır.'), findsOneWidget);
      expect(find.byType(BonusScreen), findsNothing);
    });

    testWidgets('an open level says what it asks for before it starts', (
      tester,
    ) async {
      final services = _services();
      await openMapScreen(tester, services);

      await tester.tap(_key('map-level-1'));
      await _pumpFor(tester, 600);
      expect(_key('level-sheet'), findsOneWidget);
      expect(find.text('Bölüm 1'), findsOneWidget);
      expect(find.text('2 kelime kur'), findsOneWidget);
      expect(
        find.text('3 yıldız: 2 hamle · 2 yıldız: 4 hamle'),
        findsOneWidget,
      );

      await tester.tap(_key('start-level'));
      await _pumpFor(tester, 800);
      expect(_levelScreen(tester).game.level.id, 1);
    });

    testWidgets('shows the stars won and opens the next level after a win', (
      tester,
    ) async {
      final services = _services();
      await openMapScreen(tester, services);
      await tester.tap(_key('map-level-1'));
      await _pumpFor(tester, 600);
      await tester.tap(_key('start-level'));
      await _pumpFor(tester, 800);
      final view = _levelScreen(tester).view;

      await _move(tester, view, 1, 2);
      await tester.tap(_key('tutorial-continue'));
      await tester.pump();
      await _move(tester, view, 0, 2);
      await tester.tap(_key('to-map'));
      await _pumpFor(tester, 800);

      expect(find.byType(LevelScreen), findsNothing);
      expect(find.byType(MapScreen), findsOneWidget);
      expect(_textOf(tester, 'total-stars'), '3');
      expect(
        find.descendant(
          of: _key('map-level-1'),
          matching: find.byWidgetPredicate(
            (widget) => widget is GameIcon && widget.glyph == Glyph.star,
          ),
        ),
        findsNWidgets(3),
      );
      expect(
        find.descendant(of: _key('map-level-2'), matching: find.text('Oyna')),
        findsOneWidget,
      );

      // A finished level can be played again.
      await tester.tap(_key('map-level-1'));
      await _pumpFor(tester, 600);
      expect(find.text('Tekrar oyna'), findsOneWidget);
      expect(find.textContaining('en iyin: 2'), findsOneWidget);
    });

    testWidgets('marks hard and boss levels', (tester) async {
      await openMapScreen(tester, _services(progress: _progressAfter(17)));

      expect(
        find.descendant(
          of: _key('map-level-20'),
          matching: find.text('20 · Boss'),
        ),
        findsOneWidget,
      );
      // Level 15 is a hard one and done here: it carries stars, no label.
      await tester.drag(_key('map-path'), const Offset(0, -200));
      await _pumpFor(tester, 300);
      expect(
        find.descendant(
          of: _key('map-level-15'),
          matching: find.byType(StarRow),
        ),
        findsOneWidget,
      );
      await tester.drag(_key('map-path'), const Offset(0, 700));
      await _pumpFor(tester, 300);
      expect(
        find.descendant(
          of: _key('map-level-25'),
          matching: find.text('25 · Zor'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a level opened by a link, without a result, can be replayed', (
      tester,
    ) async {
      await openMapScreen(tester, _services(progress: _progressAfter(6)));

      final stars = tester.widget<StarRow>(
        find.descendant(
          of: _key('map-level-6'),
          matching: find.byType(StarRow),
        ),
      );
      expect(stars.filled, 0);
      await tester.tap(_key('map-level-6'));
      await _pumpFor(tester, 600);
      expect(find.text('Tekrar oyna'), findsOneWidget);
    });

    testWidgets('scrolls with a mouse drag and with the wheel', (tester) async {
      await openMapScreen(tester, _services(progress: _progressAfter(40)));
      final before = tester.getRect(_key('map-level-41')).top;

      await tester.drag(
        _key('map-path'),
        const Offset(0, 150),
        kind: PointerDeviceKind.mouse,
      );
      await _pumpFor(tester, 300);
      final dragged = tester.getRect(_key('map-level-41')).top;
      expect(dragged, greaterThan(before + 100));

      final pointer = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(tester.getCenter(_key('map-path')));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
      await _pumpFor(tester, 300);
      expect(
        tester.getRect(_key('map-level-41')).top,
        greaterThan(dragged + 50),
      );
    });

    testWidgets('scrolls to where the player is', (tester) async {
      await openMapScreen(tester, _services(progress: _progressAfter(40)));

      expect(_key('map-level-41'), findsOneWidget);
      expect(_key('map-level-1'), findsNothing);
      final current = tester.getRect(_key('map-level-41'));
      expect(current.top, greaterThan(100));
      expect(current.bottom, lessThan(_phone.height));
    });

    testWidgets('a bonus round opens after level 5 and is played once', (
      tester,
    ) async {
      final services = _services(
        progress: _progressAfter(5),
        dictionary: Dictionary(const []),
      );
      await openMapScreen(tester, services);

      await tester.tap(_key('map-bonus-1'));
      await _pumpFor(tester, 800);
      final bonus = tester.state<BonusScreenState>(find.byType(BonusScreen));
      expect(bonus.game.number, 1);

      await tester.tap(_key('finish-bonus'));
      await _pumpFor(tester, 400);
      await tester.tap(_key('confirm-finish-yes'));
      await _pumpFor(tester, 600);
      await tester.tap(_key('leave-bonus'));
      await _pumpFor(tester, 800);

      expect(find.byType(BonusScreen), findsNothing);
      expect(services.progress.bonus(1)!.tier, BonusTier.none);
      expect(
        find.descendant(
          of: _key('map-bonus-1'),
          matching: find.text('Kademe yok'),
        ),
        findsOneWidget,
      );

      await tester.tap(_key('map-bonus-1'));
      await _pumpFor(tester, 400);
      expect(find.byType(BonusScreen), findsNothing);
      expect(find.text('Bu bonus oynandı: Kademe yok.'), findsOneWidget);
    });
  });

  group('bonus round', () {
    /// The word along the bottom row's first three tiles of round 1.
    String bottomRowWord() {
      final probe = BonusGame(
        number: 1,
        language: Language.turkish,
        dictionary: Dictionary(const []),
      );
      return [for (var col = 0; col < 3; col++) probe.board.at(col, 7)!.letter]
          .join();
    }

    testWidgets('starts full and says how words are picked', (tester) async {
      final state = await _openBonus(tester);

      expect(state.game.board.isFull, isTrue);
      expect(state.game.incoming, isEmpty);
      final strip = _key('rules-strip');
      for (final text in ['komşu harfler, her yöne', 'en az 3 harf']) {
        expect(
          find.descendant(of: strip, matching: find.text(text)),
          findsOneWidget,
        );
      }
      expect(_key('tier-bar'), findsOneWidget);
      expect(_textOf(tester, 'bonus-tier'), '-');
      expect(_key('first-move-hint'), findsOneWidget);
      // A full board is no danger where nothing can be lost.
      expect(state.view.board.danger, isFalse);
    });

    testWidgets('tapping touching letters spells a word; Gönder clears it and '
        'no new letters come', (tester) async {
      final word = bottomRowWord();
      final recorder = _Recorder();
      final state = await _openBonus(
        tester,
        dictionary: Dictionary([word]),
        services: _services(recorder: recorder),
      );
      final view = state.view;
      final rules = state.game;

      for (var col = 0; col < 3; col++) {
        await tester.tapAt(_cellOnScreen(tester, view, Cell(col, 7)));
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

      await tester.tap(_key('submit-word'));
      await _pumpFor(tester, 2000);

      expect(rules.words, [word]);
      expect(rules.board.tileCount, 45);
      expect(rules.selection, isEmpty);
      expect(view.displayedScore, rules.score);
      expect(_textOf(tester, 'score'), '${rules.score * 10}');
      expect(_textOf(tester, 'word-count'), '1');
      expect(view.board.tiles.length, 45);
      expect(recorder.sound.kinds, contains(SoundKind.burst));
    });

    testWidgets('sliding over letters and lifting the finger submits the '
        'word', (tester) async {
      final word = bottomRowWord();
      final state = await _openBonus(tester, dictionary: Dictionary([word]));
      final view = state.view;

      final gesture = await tester.startGesture(
        _cellOnScreen(tester, view, const Cell(0, 7)),
      );
      for (var step = 1; step <= 10; step++) {
        await gesture.moveTo(
          Offset.lerp(
            _cellOnScreen(tester, view, const Cell(0, 7)),
            _cellOnScreen(tester, view, const Cell(2, 7)),
            step / 10,
          )!,
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.game.currentWord, word);
      await gesture.up();
      await _pumpFor(tester, 2000);

      expect(state.game.words, [word]);
    });

    testWidgets('a word that is not in the dictionary stays on the board and '
        'is refused out loud', (tester) async {
      final recorder = _Recorder();
      final state = await _openBonus(
        tester,
        services: _services(recorder: recorder),
      );

      for (var col = 0; col < 3; col++) {
        await tester.tapAt(_cellOnScreen(tester, state.view, Cell(col, 7)));
        await tester.pump();
      }
      await tester.tap(_key('submit-word'));
      await _pumpFor(tester, 1500);

      expect(state.game.words, isEmpty);
      expect(state.game.board.isFull, isTrue);
      expect(state.game.score, 0);
      expect(recorder.sound.kinds.last, SoundKind.reject);
    });

    testWidgets('Temizle drops the selection', (tester) async {
      final state = await _openBonus(tester);

      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(1, 6)));
      await tester.pump();
      expect(state.game.selection, [const Cell(1, 6)]);

      await tester.tap(_key('clear-word'));
      await tester.pump();
      expect(state.game.selection, isEmpty);
    });

    testWidgets('Bitir asks first, then shows the tier and keeps it', (
      tester,
    ) async {
      final services = _services();
      final state = await _openBonus(tester, services: services);

      await tester.tap(_key('finish-bonus'));
      await _pumpFor(tester, 400);
      expect(_key('confirm-finish'), findsOneWidget);
      await tester.tap(find.text('Sürdür'));
      await _pumpFor(tester, 400);
      expect(state.game.isOver, isFalse);
      expect(services.progress.bonus(1), isNull);

      await tester.tap(_key('finish-bonus'));
      await _pumpFor(tester, 400);
      await tester.tap(_key('confirm-finish-yes'));
      await _pumpFor(tester, 600);

      expect(state.game.isOver, isTrue);
      expect(_key('bonus-result'), findsOneWidget);
      expect(_textOf(tester, 'result-tier'), 'Kademe yok');
      expect(services.progress.bonus(1)!.score, 0);
    });

    testWidgets('ends by itself when no word is left, with the tier earned', (
      tester,
    ) async {
      final word = bottomRowWord();
      final services = _services();
      final state = await _openBonus(
        tester,
        dictionary: Dictionary([word]),
        services: services,
      );

      for (var col = 0; col < 3; col++) {
        await tester.tapAt(_cellOnScreen(tester, state.view, Cell(col, 7)));
        await tester.pump();
      }
      await tester.tap(_key('submit-word'));
      await _pumpFor(tester, 2500);

      // The only word of the dictionary may be on the board a second time.
      if (!state.game.isOver) return;
      expect(_key('bonus-result'), findsOneWidget);
      expect(find.text('Bonus bitti'), findsOneWidget);
      final record = services.progress.bonus(1)!;
      expect(record.score, state.game.score);
      expect(record.tier, state.game.tier);
    });

    testWidgets('the tier follows the score', (tester) async {
      final state = await _openBonus(tester);
      final bar = tester.widget<TierBar>(find.byType(TierBar));

      expect(bar.thresholds, [65, 115, 190]);
      expect(state.game.thresholds, bar.thresholds);
      expect(tierName(BonusGame.tierFor(65, 'tr')), 'Bronz');
      expect(tierName(BonusGame.tierFor(115, 'tr')), 'Gümüş');
      expect(tierName(BonusGame.tierFor(190, 'tr')), 'Altın');
    });

    testWidgets('leaving a round that was started asks first and ends it', (
      tester,
    ) async {
      final services = _services(
        progress: _progressAfter(5),
        dictionary: Dictionary(const []),
      );
      await _pumpApp(tester, services: services);
      await tester.tap(_key('open-map'));
      await _pumpFor(tester, 600);
      await tester.tap(_key('map-bonus-1'));
      await _pumpFor(tester, 800);
      final state = tester.state<BonusScreenState>(find.byType(BonusScreen));

      // Untouched, the round can be left and played later.
      await tester.tap(_key('leave-game'));
      await _pumpFor(tester, 800);
      expect(find.byType(BonusScreen), findsNothing);
      expect(services.progress.bonus(1), isNull);

      await tester.tap(_key('map-bonus-1'));
      await _pumpFor(tester, 800);
      final again = tester.state<BonusScreenState>(find.byType(BonusScreen));
      expect(again, isNot(same(state)));
      await tester.tapAt(_cellOnScreen(tester, again.view, const Cell(1, 6)));
      await tester.pump();

      await tester.tap(_key('leave-game'));
      await _pumpFor(tester, 400);
      expect(_key('confirm-finish'), findsOneWidget);
      await tester.tap(_key('confirm-finish-yes'));
      await _pumpFor(tester, 800);

      expect(find.byType(BonusScreen), findsNothing);
      expect(services.progress.bonus(1), isNotNull);
    });
  });

  group('endless mode', () {
    testWidgets('walks a first-time player through, with the game on hold', (
      tester,
    ) async {
      final services = _services();
      final state = await _openEndless(tester, services: services, intro: true);
      final rules = state.game;
      final startRow = rules.piece!.row;

      expect(_key('endless-intro'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
      await _pumpFor(tester, 2000);
      expect(rules.piece!.row, startRow);
      // A touch on the board does nothing yet.
      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(0, 6)));
      await _pumpFor(tester, 300);
      expect(rules.board.tileCount, 0);

      await tester.tap(_key('intro-continue'));
      await tester.pump();
      expect(find.text('2 / 3'), findsOneWidget);
      await tester.tap(_key('intro-continue'));
      await tester.pump();
      expect(find.text('Başla'), findsOneWidget);
      await tester.tap(_key('intro-continue'));
      await tester.pump();

      expect(_key('endless-intro'), findsNothing);
      expect(services.endlessIntroSeen, isTrue);
      await _pumpFor(tester, rules.fallIntervalMs * 2 + 100);
      expect(rules.piece!.row, greaterThan(startRow));
    });

    testWidgets('the walk-through can be skipped and is shown once', (
      tester,
    ) async {
      final services = _services();
      final state = await _openEndless(tester, services: services, intro: true);

      await tester.tap(_key('intro-skip'));
      await tester.pump();
      expect(_key('endless-intro'), findsNothing);
      expect(state.view.onHold, isFalse);

      await _openEndless(tester, services: services, intro: true);
      await tester.tap(find.byTooltip('Yeniden başlat'));
      await _pumpFor(tester, 300);
      expect(_key('endless-intro'), findsNothing);
    });

    testWidgets('the letter falls on its own, slowly at first', (tester) async {
      final state = await _openEndless(tester);
      final rules = state.game;
      final startRow = rules.piece!.row;
      expect(rules.fallIntervalMs, 650);
      expect(_textOf(tester, 'stage'), '1');
      expect(_textOf(tester, 'words-to-next-stage'), '5 kelime');
      expect(_key('best-score'), findsNothing);

      await _pumpFor(tester, rules.fallIntervalMs * 2 + 100);

      expect(rules.piece!.row, greaterThan(startRow));
    });

    testWidgets('the fall slows down on screen when the stack is high', (
      tester,
    ) async {
      final state = await _openEndless(tester);
      final rules = state.game;

      for (var drop = 0; drop < 6; drop++) {
        state.view.dropNow();
        await _pumpFor(tester, 500);
      }
      expect(rules.inDanger, isTrue);
      expect(rules.fallIntervalMs, 813);

      // One row takes about 0.8 s now: after 0.7 s the letter has not
      // moved, after another 0.3 s it has.
      final piece = rules.piece!.tile;
      final row = rules.piece!.row;
      await _pumpFor(tester, 100);
      final seen = rules.piece!.row;
      await _pumpFor(tester, 650);
      expect(rules.piece!.tile, piece);
      expect(rules.piece!.row, lessThanOrEqualTo(seen + 1));
      expect(row, lessThanOrEqualTo(seen));
    });

    testWidgets('the buttons steer and drop the letter', (tester) async {
      final state = await _openEndless(tester);
      final rules = state.game;
      final tile = rules.piece!.tile;
      final startCol = rules.piece!.col;

      await tester.tap(_key('steer-left'));
      await tester.pump();
      expect(rules.piece!.col, startCol - 1);

      await tester.tap(_key('steer-right'));
      await tester.tap(_key('steer-right'));
      await tester.pump();
      expect(rules.piece!.col, startCol + 1);

      await tester.tap(_key('drop-now'));
      await _pumpFor(tester, 600);
      expect(rules.board.at(startCol + 1, 7), tile);
      expect(rules.piece!.tile, isNot(tile));
    });

    testWidgets('a tap on a column drops the letter there', (tester) async {
      final recorder = _Recorder();
      final state = await _openEndless(
        tester,
        services: _services(recorder: recorder),
      );
      final rules = state.game;
      final tile = rules.piece!.tile;

      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(0, 5)));
      await _pumpFor(tester, 600);

      expect(rules.board.at(0, 7), tile);
      expect(recorder.sound.kinds, contains(SoundKind.land));
    });

    testWidgets('a finger held on the board steers; lifting it drops', (
      tester,
    ) async {
      final state = await _openEndless(tester);
      final view = state.view;
      final rules = state.game;
      final tile = rules.piece!.tile;

      final gesture = await tester.startGesture(
        _cellOnScreen(tester, view, const Cell(0, 5)),
      );
      await tester.pump();
      expect(rules.piece!.col, 0);
      expect(rules.board.tileCount, 0);

      await gesture.moveTo(_cellOnScreen(tester, view, const Cell(4, 6)));
      await tester.pump();
      expect(rules.piece!.col, 4);
      expect(view.board.highlightColumn, 4);
      expect(rules.board.tileCount, 0);

      await gesture.up();
      await _pumpFor(tester, 600);
      expect(rules.board.at(4, 7), tile);
    });

    testWidgets('sliding off the board before lifting does not drop', (
      tester,
    ) async {
      final state = await _openEndless(tester);
      final view = state.view;
      final rules = state.game;
      final tile = rules.piece!.tile;

      final gesture = await tester.startGesture(
        _cellOnScreen(tester, view, const Cell(1, 5)),
      );
      await tester.pump();
      await gesture.moveTo(
        _cellOnScreen(tester, view, const Cell(1, 7)) +
            Offset(0, view.board.cell * 1.5),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(rules.piece!.tile, tile);
      expect(rules.piece!.col, 1);
      expect(rules.board.tileCount, 0);
    });

    testWidgets('the arrow keys steer and drop the letter', (tester) async {
      final state = await _openEndless(tester);
      final rules = state.game;
      final tile = rules.piece!.tile;
      final startCol = rules.piece!.col;

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(rules.piece!.col, startCol - 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _pumpFor(tester, 600);
      expect(rules.board.at(startCol - 1, 7), tile);
    });

    Future<void> pileUp(WidgetTester tester, RealtimeView view) async {
      for (var drop = 0; drop < 40 && !view.finished; drop++) {
        view.dropNow();
        await _pumpFor(tester, 500);
      }
      expect(view.finished, isTrue);
    }

    testWidgets('the game ends when letters pile up to the top, and can be '
        'restarted', (tester) async {
      final recorder = _Recorder();
      final services = _services(recorder: recorder);
      final state = await _openEndless(tester, services: services);
      final view = state.view;

      await pileUp(tester, view);

      expect(state.game.isOver, isTrue);
      expect(_key('game-over'), findsOneWidget);
      expect(find.text('Oyun bitti'), findsOneWidget);
      expect(_textOf(tester, 'final-score'), '${state.game.score * 10}');
      expect(recorder.sound.kinds.last, SoundKind.gameOver);
      // No continue before the ads are on.
      expect(_key('continue-endless'), findsNothing);
      expect(services.progress.endlessBest('tr')!.stage, 1);

      await tester.tap(_key('play-again'));
      await _pumpFor(tester, 300);

      expect(state.view, isNot(same(view)));
      expect(state.game.isOver, isFalse);
      expect(state.game.board.tileCount, 0);
      expect(_key('game-over'), findsNothing);
    });

    testWidgets('shows the best score as the line to beat', (tester) async {
      final progress = _progressAfter(10)
        ..recordEndless(
          'tr',
          const EndlessRecord(score: 42, stage: 2, words: 7),
        );
      final state = await _openEndless(
        tester,
        services: _services(progress: progress),
      );

      expect(_textOf(tester, 'best-score'), 'en iyi: 420');

      await pileUp(tester, state.view);
      expect(find.text('En iyi: 420'), findsOneWidget);
      expect(progress.endlessBest('tr')!.score, 42);
    });

    testWidgets('one continue per game, for an ad, after a count from three', (
      tester,
    ) async {
      final progress = _progressAfter(10);
      final state = await _openEndless(
        tester,
        services: _services(progress: progress),
      );
      final view = state.view;
      await pileUp(tester, view);

      await tester.tap(_key('continue-endless'));
      await _pumpFor(tester, 200);
      expect(_key('fake-ad'), findsOneWidget);
      await _pumpFor(tester, 600);

      expect(_key('fake-ad'), findsNothing);
      expect(_key('game-over'), findsNothing);
      expect(state.game.isOver, isFalse);
      expect(state.game.continued, isTrue);
      expect(progress.rewardedAdsToday, 1);
      expect(_textOf(tester, 'resume-countdown'), '3');
      // Nothing falls during the count.
      final row = state.game.piece!.row;
      expect(view.onHold, isTrue);
      await _pumpFor(tester, 1000);
      expect(_textOf(tester, 'resume-countdown'), '2');
      await _pumpFor(tester, 1000);
      expect(_textOf(tester, 'resume-countdown'), '1');
      expect(state.game.piece!.row, row);
      await _pumpFor(tester, 1000);
      expect(_key('resume-countdown'), findsNothing);
      expect(view.onHold, isFalse);

      await pileUp(tester, view);
      expect(_key('game-over'), findsOneWidget);
      expect(_key('continue-endless'), findsNothing);
    });

    testWidgets('an ad that fails to load continues nothing', (tester) async {
      final progress = _progressAfter(10);
      final state = await _openEndless(
        tester,
        services: _services(progress: progress, adsFail: true),
      );
      await pileUp(tester, state.view);

      await tester.tap(_key('continue-endless'));
      await _pumpFor(tester, 1000);

      expect(find.text('Reklam yüklenemedi. Sonra dene.'), findsOneWidget);
      expect(state.game.isOver, isTrue);
      expect(_key('game-over'), findsOneWidget);
    });
  });

  group('mixer', () {
    /// A level on [_stuck]; the ads are on once level 5 is done.
    Future<LevelScreenState> openStuck(
      WidgetTester tester, {
      AppServices? services,
      Dictionary? dictionary,
      LevelScript script = _stuck,
    }) => _openLevel(
      tester,
      _level(id: 20, goals: const [WordsGoal(9)]),
      script: script,
      services: services ?? _services(progress: _progressAfter(19)),
      dictionary: dictionary,
    );

    Future<void> mix(WidgetTester tester) async {
      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 1200);
    }

    List<String> letters(Board board) =>
        [for (final cell in board.occupiedCells) board.tileAt(cell)!.letter]
          ..sort();

    testWidgets('the first mix is free: the letters trade places, and no '
        'move is counted', (tester) async {
      final recorder = _Recorder();
      final services = _services(
        recorder: recorder,
        progress: _progressAfter(19),
      );
      final state = await openStuck(tester, services: services);
      final view = state.view;
      final rules = state.game;
      final before = rules.board.toRows();
      final lettersBefore = letters(rules.board);

      expect(_textOf(tester, 'mixer-label'), 'Karıştır');
      expect(_textOf(tester, 'mixer-free'), '1');
      expect(find.byTooltip('Karıştır: 1 ücretsiz hak'), findsOneWidget);

      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 100);
      expect(view.mixing, isTrue);

      // The letters are on their way, not there yet.
      final moved = [
        for (final cell in rules.board.occupiedCells)
          if (before[cell.row][cell.col] != rules.board.tileAt(cell)!.letter)
            cell,
      ];
      expect(moved, isNotEmpty);
      double offBy(Cell cell) => view.board
          .tileFor(rules.board.tileAt(cell)!)!
          .position
          .distanceTo(view.board.centerOf(cell));
      expect(moved.map(offBy), contains(greaterThan(1)));

      // The board takes no letter meanwhile.
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 7)));
      await _pumpFor(tester, 1200);

      expect(view.busy, isFalse);
      expect(view.mixing, isFalse);
      expect(moved.map(offBy), everyElement(lessThan(0.01)));
      expect(rules.board.toRows(), isNot(before));
      expect(letters(rules.board), lettersBefore);
      expect(rules.moves, 0);
      expect(rules.score, 0);
      expect(rules.mixesUsed, 1);
      expect(_textOf(tester, 'move-count'), '0');
      expect(
        view.board.tiles.length,
        rules.board.tileCount + rules.tray.length,
      );
      expect(recorder.sound.kinds, contains(SoundKind.mix));
      expect(
        (services.analytics as _RecordingAnalytics).events,
        contains('mixer_used'),
      );
      // The K of the tray now has a word to make.
      expect([
        for (var col = 0; col < 6; col++) rules.preview(0, col)?.chains ?? 0,
      ], contains(1));
    });

    testWidgets('the second and the third mix cost an ad each; then the '
        'rights are spent', (tester) async {
      final progress = _progressAfter(19);
      final state = await openStuck(
        tester,
        services: _services(progress: progress),
      );
      final rules = state.game;
      await mix(tester);

      expect(_key('mixer-free'), findsNothing);
      expect(_key('mixer-ad'), findsOneWidget);
      expect(_textOf(tester, 'mixer-label'), 'Karıştır');
      expect(find.byTooltip('Karıştır: reklam izleyerek'), findsOneWidget);

      final before = rules.board.toRows();
      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 200);
      expect(_key('fake-ad'), findsOneWidget);
      // Nothing moves until the ad has been watched.
      expect(rules.mixesUsed, 1);
      expect(rules.board.toRows(), before);

      await _pumpFor(tester, 1600);
      expect(_key('fake-ad'), findsNothing);
      expect(rules.mixesUsed, 2);
      expect(rules.board.toRows(), isNot(before));
      expect(progress.rewardedAdsToday, 1);

      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 2000);
      expect(rules.mixesUsed, 3);
      expect(progress.rewardedAdsToday, 2);
      expect(rules.moves, 0);

      expect(_textOf(tester, 'mixer-label'), 'hak bitti');
      expect(_key('mixer-ad'), findsNothing);
      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 600);
      expect(_key('fake-ad'), findsNothing);
      expect(rules.mixesUsed, 3);
    });

    testWidgets('an ad closed early mixes nothing and uses nothing up', (
      tester,
    ) async {
      final progress = _progressAfter(19);
      final state = await openStuck(
        tester,
        services: _services(progress: progress),
      );
      final rules = state.game;
      await mix(tester);
      final before = rules.board.toRows();

      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 200);
      _expectTouchTargets(tester, ['close-ad'], _phone);
      await tester.tap(_key('close-ad'));
      await _pumpFor(tester, 800);

      expect(_key('fake-ad'), findsNothing);
      expect(find.text('Reklam yüklenemedi. Sonra dene.'), findsNothing);
      expect(rules.mixesUsed, 1);
      expect(rules.board.toRows(), before);
      expect(progress.rewardedAdsToday, 0);
      // The game's screen is still there, and so is the offer.
      expect(find.byType(LevelScreen), findsOneWidget);
      expect(_key('mixer-ad'), findsOneWidget);
    });

    testWidgets('without an ad to show the button says so; a tap tries and '
        'mixes nothing', (tester) async {
      final progress = _progressAfter(19);
      final state = await openStuck(
        tester,
        services: _services(progress: progress, adsFail: true),
      );
      final rules = state.game;
      // The free mix needs no ad.
      await mix(tester);
      expect(rules.mixesUsed, 1);
      final before = rules.board.toRows();

      expect(_textOf(tester, 'mixer-label'), 'reklam yok');
      expect(_key('mixer-ad'), findsNothing);

      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 1600);

      expect(find.text('Reklam yüklenemedi. Sonra dene.'), findsOneWidget);
      expect(rules.mixesUsed, 1);
      expect(rules.board.toRows(), before);
      expect(progress.rewardedAdsToday, 0);
      expect(_textOf(tester, 'mixer-label'), 'reklam yok');
    });

    testWidgets('after the last ad of the day the button says so and '
        'is off', (tester) async {
      final progress = _progressAfter(19);
      for (var ad = 0; ad < GameConfig.dailyRewardedAds; ad++) {
        progress.countRewardedAd();
      }
      final state = await openStuck(
        tester,
        services: _services(progress: progress),
      );
      // The free mix is not an ad.
      expect(_textOf(tester, 'mixer-free'), '1');
      await mix(tester);
      expect(state.game.mixesUsed, 1);

      expect(_textOf(tester, 'mixer-label'), 'bugünlük bitti');
      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 600);
      expect(_key('fake-ad'), findsNothing);
      expect(state.game.mixesUsed, 1);
    });

    testWidgets('no ad is offered for a mix before level 5 is done', (
      tester,
    ) async {
      final state = await openStuck(
        tester,
        services: _services(progress: _progressAfter(3)),
      );
      await mix(tester);
      expect(state.game.mixesUsed, 1);

      expect(_textOf(tester, 'mixer-label'), 'hak bitti');
      expect(_key('mixer-ad'), findsNothing);
      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 600);
      expect(_key('fake-ad'), findsNothing);
      expect(state.game.mixesUsed, 1);
    });

    testWidgets('is off with fewer than four free letters, or when they are '
        'all the same', (tester) async {
      var state = await openStuck(
        tester,
        script: const LevelScript(layout: ['KU.Ç..'], tray: ['B', 'B', 'B']),
      );
      expect(_textOf(tester, 'mixer-free'), '1');
      await mix(tester);
      expect(state.game.mixesUsed, 0);
      expect(state.game.board.toRows().last, 'KU.Ç..');
      expect(_key('notice'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      state = await openStuck(
        tester,
        script: const LevelScript(layout: ['AAAAA.'], tray: ['B', 'B', 'B']),
      );
      await mix(tester);
      expect(state.game.mixesUsed, 0);
    });

    testWidgets('is off while a move plays out', (tester) async {
      final state = await openStuck(tester);
      final view = state.view;

      await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 7)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(view.busy, isTrue);
      await tester.tap(_key('mixer-button'));
      await _pumpFor(tester, 1200);

      expect(state.game.moves, 1);
      expect(state.game.mixesUsed, 0);
      expect(_textOf(tester, 'mixer-free'), '1');
    });

    testWidgets('a mix that cannot help says so and costs nothing', (
      tester,
    ) async {
      final services = _services(progress: _progressAfter(19));
      final state = await openStuck(
        tester,
        services: services,
        dictionary: Dictionary(const []),
      );
      final before = state.game.board.toRows();

      await mix(tester);

      expect(
        find.text('Bu tahtada karıştırmak işe yaramıyor.'),
        findsOneWidget,
      );
      expect(state.game.mixesUsed, 0);
      expect(state.game.board.toRows(), before);
      expect(_textOf(tester, 'mixer-free'), '1');
      expect(
        (services.analytics as _RecordingAnalytics).events,
        contains('mixer_used'),
      );
    });

    testWidgets('a mixed board without a move trades a letter of the tray', (
      tester,
    ) async {
      // Only K helps, wherever an A ends up above a T.
      final state = await openStuck(
        tester,
        script: const LevelScript(
          layout: ['AAAAAA', 'TTTTTT'],
          tray: ['B', 'Z', 'B'],
        ),
        dictionary: Dictionary(const ['KAT']),
      );
      final view = state.view;
      final rules = state.game;
      final dearest = rules.tray[1];

      await mix(tester);

      expect(rules.mixesUsed, 1);
      expect([for (final tile in rules.tray) tile.letter], ['B', 'K', 'B']);
      expect(view.board.tileFor(dearest), isNull);
      final dealt = view.board.tileFor(rules.tray[1])!;
      expect(dealt.position.distanceTo(view.slotCenter(1)), lessThan(0.01));
      expect(
        view.board.tiles.length,
        rules.board.tileCount + rules.tray.length,
      );

      // The new letter makes its word.
      final column = [
        for (var col = 0; col < 6; col++)
          if ((rules.preview(1, col)?.chains ?? 0) > 0) col,
      ].first;
      await _move(tester, view, 1, column);
      expect(view.lastWord, 'KAT');
    });

    testWidgets('level 4 teaches it: the board waits for the mix, which '
        'comes out as drawn', (tester) async {
      final services = _services(progress: _progressAfter(3));
      await _pumpApp(
        tester,
        services: services,
        launchOptions: const LaunchOptions(level: 4),
      );
      await _pumpFor(tester, 600);
      final state = _levelScreen(tester);
      final view = state.view;
      final rules = state.game;
      final script = (await services.levels.script(
        rules.level,
        Language.turkish,
      ))!;
      List<String> stack() =>
          rules.board.toRows().sublist(rules.board.height - 3);

      expect(stack(), script.layout);
      expect(_textOf(tester, 'mixer-lesson'), LevelLessons.beforeMix);
      expect(_key('mixer-beckon'), findsOneWidget);
      expect(_key('first-move-hint'), findsNothing);

      // Neither the tray nor the board answers before the mix.
      await tester.tapAt(_slotOnScreen(tester, view, 1));
      await tester.pump();
      expect(view.selectedSlot, 0);
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 7)));
      await _pumpFor(tester, 600);
      expect(rules.moves, 0);
      // Nor does a hint point at a move that is not there.
      await _pumpFor(tester, 8000);
      expect(rules.moves, 0);
      expect(_key('mixer-lesson'), findsOneWidget);

      await mix(tester);

      expect(stack(), script.mixed);
      expect(rules.mixesUsed, 1);
      expect(rules.moves, 0);
      expect(_key('mixer-lesson'), findsNothing);
      expect(_key('mixer-beckon'), findsNothing);
      expect(_textOf(tester, 'note-text'), LevelLessons.afterMix);
      expect(_textOf(tester, 'mixer-label'), 'hak bitti');

      await tester.tap(_key('lesson-read'));
      await tester.pump();
      expect(_key('lesson-card'), findsNothing);

      // K, the first letter of the tray, now makes KUŞ on the left.
      await _move(tester, view, 0, 0);
      expect(view.lastWord, 'KUŞ');
      expect(rules.moves, 1);
    });

    testWidgets('the rules sheet of a level tells about it', (tester) async {
      await openStuck(tester);
      await tester.tap(_key('show-rules'));
      await _pumpFor(tester, 600);

      expect(
        find.descendant(
          of: _key('rules-sheet'),
          matching: find.textContaining('Karıştır'),
        ),
        findsOneWidget,
      );
    });

    group('in the endless mode', () {
      Future<EndlessScreenState> openStacked(
        WidgetTester tester, {
        AppServices? services,
      }) async {
        final all = services ?? _services(progress: _progressAfter(19));
        all.endlessIntroSeen = true;
        await _pumpScreen(
          tester,
          EndlessScreen(
            services: all,
            language: Language.turkish,
            dictionary: Dictionary(_words),
            game: _StackedEndless(const ['ŞZŞTŞZ', 'UAUAUA']),
          ),
        );
        return _endlessScreen(tester);
      }

      testWidgets('the letter waits through the mix and a second longer', (
        tester,
      ) async {
        final state = await openStacked(tester);
        final view = state.view;
        final rules = state.game;
        final piece = rules.piece!.tile;
        final before = rules.board.toRows();

        expect(_textOf(tester, 'mixer-free'), '1');
        await tester.tap(_key('mixer-button'));
        await _pumpFor(tester, 100);
        final row = rules.piece!.row;
        expect(view.onHold, isTrue);
        expect(rules.mixesUsed, 1);

        // 0.6 s of mixing, then a second of rest.
        await _pumpFor(tester, 1400);
        expect(view.onHold, isTrue);
        expect(rules.piece!.tile, piece);
        expect(rules.piece!.row, row);
        // The buttons wait as well.
        await tester.tap(_key('drop-now'));
        await tester.pump();
        expect(rules.piece!.tile, piece);

        await _pumpFor(tester, 500);
        expect(view.onHold, isFalse);
        expect(view.busy, isFalse);
        expect(rules.board.toRows(), isNot(before));
        expect(rules.moves, 0);

        await _pumpFor(tester, 1500);
        expect(rules.piece!.row, greaterThan(row));
      });

      testWidgets('the letter waits through the ad as well, and falls on '
          'when the ad is closed', (tester) async {
        final progress = _progressAfter(19);
        final state = await openStacked(
          tester,
          services: _services(progress: progress),
        );
        final view = state.view;
        final rules = state.game;
        await tester.tap(_key('mixer-button'));
        await _pumpFor(tester, 2200);
        expect(view.onHold, isFalse);
        expect(_key('mixer-ad'), findsOneWidget);

        await tester.tap(_key('mixer-button'));
        await _pumpFor(tester, 200);
        final row = rules.piece!.row;
        expect(_key('fake-ad'), findsOneWidget);
        expect(view.onHold, isTrue);

        await tester.tap(_key('close-ad'));
        await _pumpFor(tester, 400);
        expect(view.onHold, isFalse);
        expect(rules.mixesUsed, 1);
        expect(progress.rewardedAdsToday, 0);

        await _pumpFor(tester, 1500);
        expect(rules.piece!.row, greaterThan(row));
      });

      testWidgets('is off during the walk-through', (tester) async {
        final services = _services(progress: _progressAfter(19));
        await _pumpScreen(
          tester,
          EndlessScreen(
            services: services,
            language: Language.turkish,
            dictionary: Dictionary(_words),
            game: _StackedEndless(const ['ŞZŞTŞZ', 'UAUAUA']),
          ),
        );
        final state = _endlessScreen(tester);
        expect(_key('endless-intro'), findsOneWidget);

        await tester.tap(_key('mixer-button'), warnIfMissed: false);
        await _pumpFor(tester, 1200);
        expect(state.game.mixesUsed, 0);
      });
    });

    group('in a bonus round', () {
      final anagrams = Dictionary(const [
        'KAT',
        'KTA',
        'AKT',
        'ATK',
        'TAK',
        'TKA',
      ]);

      Future<BonusScreenState> openRound(
        WidgetTester tester,
        List<String> rows, {
        AppServices? services,
        Size size = _phone,
      }) async {
        await _pumpScreen(
          tester,
          BonusScreen(
            services: services ?? _services(progress: _progressAfter(19)),
            language: Language.turkish,
            dictionary: anagrams,
            number: 1,
            game: BonusGame.fromRows(
              rows: rows,
              language: Language.turkish,
              dictionary: anagrams,
            ),
          ),
          size: size,
        );
        final state = tester.state<BonusScreenState>(find.byType(BonusScreen));
        expect(state.view.isLoaded, isTrue);
        return state;
      }

      Future<void> spell(
        WidgetTester tester,
        BonusScreenState state,
        List<Cell> cells,
      ) async {
        for (final cell in cells) {
          await tester.tapAt(_cellOnScreen(tester, state.view, cell));
          await tester.pump();
        }
        await tester.tap(_key('submit-word'));
        await _pumpFor(tester, 2500);
      }

      const firstWord = [Cell(0, 7), Cell(1, 7), Cell(2, 7)];

      testWidgets('the button mixes the board and drops the selection', (
        tester,
      ) async {
        final state = await openRound(tester, const [
          'TXKXAX',
          'XAXTXK',
          'KXTXAX',
        ]);
        final rules = state.game;
        final before = rules.board.toRows();
        await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(0, 7)));
        await tester.pump();
        expect(rules.selection, hasLength(1));

        expect(_textOf(tester, 'mixer-free'), '1');
        await mix(tester);

        expect(rules.mixesUsed, 1);
        expect(rules.selection, isEmpty);
        expect(rules.board.toRows(), isNot(before));
        expect(rules.paths.hasWord(rules.board), isTrue);
        expect(_key('mixer-ad'), findsOneWidget);
      });

      testWidgets('out of words, a mix is offered; taking it plays on', (
        tester,
      ) async {
        final state = await openRound(tester, const ['T.....', 'KATKXA']);
        final rules = state.game;
        await spell(tester, state, firstWord);

        expect(rules.words, ['KAT']);
        expect(rules.isOver, isFalse);
        expect(_key('out-of-words'), findsOneWidget);
        expect(find.text('Kelime kalmadı'), findsOneWidget);
        expect(find.text('ücretsiz'), findsOneWidget);
        expect(_key('bonus-result'), findsNothing);
        _expectTouchTargets(tester, ['mix-and-continue', 'end-bonus'], _phone);

        await tester.tap(_key('mix-and-continue'));
        await _pumpFor(tester, 1200);

        expect(_key('out-of-words'), findsNothing);
        expect(rules.isOver, isFalse);
        expect(rules.mixesUsed, 1);
        expect(rules.paths.hasWord(rules.board), isTrue);

        // The last word leaves one letter: nothing to mix, the round ends.
        await spell(
          tester,
          state,
          rules.paths.findWords(rules.board).values.first,
        );
        expect(rules.words, hasLength(2));
        expect(_key('out-of-words'), findsNothing);
        expect(_key('bonus-result'), findsOneWidget);
      });

      testWidgets('the offered mix can be turned down, which ends the '
          'round', (tester) async {
        final services = _services(progress: _progressAfter(19));
        final state = await openRound(tester, const [
          'T.....',
          'KATKXA',
        ], services: services);
        await spell(tester, state, firstWord);

        await tester.tap(_key('end-bonus'));
        await _pumpFor(tester, 800);

        expect(state.game.isOver, isTrue);
        expect(state.game.mixesUsed, 0);
        expect(_key('out-of-words'), findsNothing);
        expect(_key('bonus-result'), findsOneWidget);
        expect(services.progress.bonus(1)!.score, state.game.score);
      });

      testWidgets('a later offer costs an ad', (tester) async {
        final progress = _progressAfter(19);
        // A board that runs out of words one word after its first mix,
        // with letters left that a second mix brings together.
        final state = await openRound(tester, const [
          'XXKXXX',
          'XXXTKA',
          'KTXAXT',
        ], services: _services(progress: progress));
        final rules = state.game;
        await mix(tester);
        expect(rules.mixesUsed, 1);

        var guard = 0;
        while (!rules.outOfWords && !rules.isOver && guard++ < 6) {
          await spell(
            tester,
            state,
            rules.paths.findWords(rules.board).values.first,
          );
        }
        expect(rules.outOfWords, isTrue);
        expect(_key('out-of-words'), findsOneWidget);
        expect(find.text('reklam izle'), findsOneWidget);

        await tester.tap(_key('mix-and-continue'));
        await _pumpFor(tester, 200);
        expect(_key('fake-ad'), findsOneWidget);
        await _pumpFor(tester, 2000);

        expect(_key('out-of-words'), findsNothing);
        expect(rules.mixesUsed, 2);
        expect(rules.isOver, isFalse);
        expect(progress.rewardedAdsToday, 1);
      });

      testWidgets('with no mix left to offer the round ends by itself', (
        tester,
      ) async {
        // Ads are not on yet: the free mix is the only one.
        final state = await openRound(tester, const [
          'T.....',
          'KATKXA',
          'KATKXA',
        ], services: _services(progress: _progressAfter(3)));
        final rules = state.game;
        await mix(tester);
        expect(_textOf(tester, 'mixer-label'), 'hak bitti');

        var guard = 0;
        while (!rules.isOver && guard++ < 6) {
          await spell(
            tester,
            state,
            rules.paths.findWords(rules.board).values.first,
          );
          expect(_key('out-of-words'), findsNothing);
        }
        expect(rules.isOver, isTrue);
        expect(_key('bonus-result'), findsOneWidget);
      });

      for (final size in _phoneViewports) {
        final name = '${size.width.toInt()}x${size.height.toInt()}';

        testWidgets('the offer fits $name', (tester) async {
          final state = await openRound(tester, const [
            'T.....',
            'KATKXA',
          ], size: size);
          await spell(tester, state, firstWord);

          expect(tester.takeException(), isNull);
          _expectTouchTargets(tester, ['mix-and-continue', 'end-bonus'], size);
          final card = tester.getRect(_key('out-of-words'));
          expect(card.top, greaterThanOrEqualTo(0));
          expect(card.bottom, lessThanOrEqualTo(size.height));
        });
      }
    });

    for (final (language, size) in _phoneScreens) {
      final name = _screenName(language, size);

      testWidgets('the lesson of level 4 fits $name', (tester) async {
        _speak(tester, language);
        await _pumpApp(
          tester,
          services: _services(progress: _progressAfter(3)),
          launchOptions: const LaunchOptions(level: 4),
          size: size,
        );
        await _pumpFor(tester, 600);
        final view = _levelScreen(tester).view;

        expect(tester.takeException(), isNull);
        _expectBoardFits(tester, view, size);
        _expectTouchTargets(tester, ['mixer-button'], size);
        final button = tester.getRect(_key('mixer-button'));
        expect(button.width, greaterThanOrEqualTo(48));
        expect(button.height, greaterThanOrEqualTo(48));
        // The button keeps clear of the tray; the tray stays in reach.
        final last = _slotOnScreen(tester, view, 2);
        expect(button.left - last.dx, greaterThanOrEqualTo(22));
        expect(
          last.dx - _slotOnScreen(tester, view, 1).dx,
          greaterThanOrEqualTo(44),
        );
        // The card leaves the letters of the board in view.
        Rect card() => tester.getRect(
          find
              .ancestor(of: _key('note-text'), matching: find.byType(Container))
              .first,
        );
        final top = view.game.board.height - 3;
        final letters =
            _cellOnScreen(tester, view, Cell(0, top)).dy - view.board.cell / 2;
        expect(card().bottom, lessThanOrEqualTo(letters));

        await tester.tap(_key('mixer-button'));
        await _pumpFor(tester, 1200);
        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, ['lesson-read'], size);
        expect(card().bottom, lessThanOrEqualTo(letters));
      });
    }
  });

  group('jokers', () {
    JokerInventory stocked([int count = 2]) => JokerInventory()..fill(count);

    /// A level on [_twoWords] that nine words win, with two of every joker.
    Future<LevelScreenState> openWith(
      WidgetTester tester, {
      AppServices? services,
      LevelScript script = _twoWords,
      LevelSpec? level,
      Size size = _phone,
    }) => _openLevel(
      tester,
      level ?? _level(id: 20, goals: const [WordsGoal(9)]),
      script: script,
      services: services ?? _services(jokers: stocked()),
      size: size,
    );

    /// What the button with [key] says under its icon.
    String label(WidgetTester tester, String key) => tester
        .widget<Text>(
          find.descendant(of: _key(key), matching: find.byType(Text)).first,
        )
        .data!;

    String count(WidgetTester tester, String key) => tester
        .widget<Text>(
          find.descendant(of: _key(key), matching: _key('joker-count')),
        )
        .data!;

    bool live(WidgetTester tester, String key) =>
        tester.widget<JokerButton>(_key(key)).enabled;

    Future<void> press(WidgetTester tester, String kind) async {
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      await tester.tap(_key('joker-$kind'));
      await tester.pump();
    }

    testWidgets('the drawer holds the three jokers and says how many may '
        'still be used', (tester) async {
      final state = await openWith(tester);

      expect(label(tester, 'joker-toggle'), 'Joker');
      expect(count(tester, 'joker-toggle'), '2');
      expect(_key('joker-drawer'), findsNothing);

      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(_key('joker-drawer'), findsOneWidget);
      expect(_textOf(tester, 'joker-uses'), 'bu oyunda kalan hak: 2');
      expect(label(tester, 'joker-toggle'), 'Kapat');
      for (final (key, name) in [
        ('joker-hint', 'İpucu'),
        ('joker-eraser', 'Silgi'),
        ('joker-wild', 'Joker harf'),
      ]) {
        expect(label(tester, key), name);
        expect(count(tester, key), '2');
        expect(live(tester, key), isTrue);
      }
      // The Mixer waits while the jokers are being looked at.
      expect(state.mixerEnabled, isFalse);

      // A tap anywhere else closes it; the board takes nothing meanwhile.
      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(5, 2)));
      await _pumpFor(tester, 600);
      expect(_key('joker-drawer'), findsNothing);
      expect(state.game.moves, 0);
      expect(state.game.jokersUsed, 0);
      expect(state.mixerEnabled, isTrue);
    });

    testWidgets('the hint points out a word, costs no move, and goes out '
        'after six seconds', (tester) async {
      final services = _services(jokers: stocked());
      final state = await openWith(tester, services: services);
      final view = state.view;

      await press(tester, 'hint');

      final hint = view.hint!;
      expect(['KUŞ', 'ÇAY'], contains(hint.words.single));
      expect(view.selectedSlot, hint.slot);
      expect(view.board.hintCells, isNotEmpty);
      expect(_key('joker-drawer'), findsNothing);
      expect(state.game.moves, 0);
      expect(state.game.jokersUsed, 1);
      expect(services.jokers.stock(JokerKind.hint), 1);
      expect(count(tester, 'joker-toggle'), '1');
      expect(
        (services.analytics as _RecordingAnalytics).events,
        contains('joker_used'),
      );

      await _pumpFor(tester, 5000);
      expect(view.hint, isNotNull);
      await _pumpFor(tester, 1500);
      expect(view.hint, isNull);
    });

    testWidgets('the hint goes out with the next move', (tester) async {
      final state = await openWith(tester);
      await press(tester, 'hint');
      final hint = state.view.hint!;

      await tester.tapAt(_cellOnScreen(tester, state.view, Cell(hint.col, 7)));
      await _pumpFor(tester, 1200);

      expect(state.view.hint, isNull);
      expect(state.view.lastWord, hint.words.single);
      expect(state.game.moves, 1);
    });

    testWidgets('a hint with no word to show is not spent, and the Mixer '
        'draws the eye', (tester) async {
      final services = _services(jokers: stocked());
      final state = await openWith(tester, services: services, script: _stuck);

      await press(tester, 'hint');

      expect(find.text('Şu an kurulabilecek kelime yok.'), findsOneWidget);
      expect(state.view.hint, isNull);
      expect(state.game.jokersUsed, 0);
      expect(services.jokers.stock(JokerKind.hint), 2);
      expect(_key('mixer-beckon'), findsOneWidget);

      await _pumpFor(tester, 4500);
      expect(_key('mixer-beckon'), findsNothing);
    });

    testWidgets('the wild letter joins the tray, can be taken back, and '
        'stands for the missing letter of a word', (tester) async {
      final services = _services(jokers: stocked());
      final state = await openWith(tester, services: services);
      final view = state.view;
      final rules = state.game;

      await press(tester, 'wild');
      expect(rules.offeredWild, isNotNull);
      expect(rules.tray, hasLength(4));
      expect(view.selectedSlot, 3);
      expect(view.board.tiles.length, rules.board.tileCount + 4);
      // On offer it is not used yet, but it holds one of the two places.
      expect(rules.jokersUsed, 0);
      expect(services.jokers.stock(JokerKind.wild), 2);

      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(label(tester, 'joker-wild'), 'Geri al');
      await tester.tap(_key('joker-wild'));
      await _pumpFor(tester, 400);
      expect(rules.offeredWild, isNull);
      expect(rules.tray, hasLength(3));
      expect(view.board.tiles.length, rules.board.tileCount + 3);
      expect(rules.jokersUsed, 0);

      await press(tester, 'wild');
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(2, 7)));
      await _pumpFor(tester, 1200);

      expect(view.lastWord, 'KUŞ');
      expect(rules.moves, 1);
      expect(rules.jokersUsed, 1);
      expect(rules.offeredWild, isNull);
      expect(rules.tray, hasLength(3));
      expect(services.jokers.stock(JokerKind.wild), 1);
      // K and U score; the wild letter adds nothing.
      expect(rules.score, lessThan(Scoring.wordScore('KUŞ', Language.turkish)));
      expect(view.board.tiles.length, rules.board.tileCount + 3);
      // One wild letter a game.
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(live(tester, 'joker-wild'), isFalse);
      expect(live(tester, 'joker-hint'), isTrue);
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
    });

    testWidgets('the eraser takes the letter that is tapped, and no move is '
        'counted', (tester) async {
      final services = _services(jokers: stocked());
      final state = await openWith(tester, services: services);
      final view = state.view;
      final rules = state.game;

      await press(tester, 'eraser');
      expect(view.erasing, isTrue);
      expect(view.board.picking, isTrue);
      expect(
        _textOf(tester, 'note-text'),
        'Silmek istediğin en üstteki harfe dokun.',
      );

      // Giving up costs nothing.
      await tester.tap(_key('eraser-cancel'));
      await tester.pump();
      expect(view.erasing, isFalse);
      expect(rules.jokersUsed, 0);

      await press(tester, 'eraser');
      // An empty cell is not a letter; the eraser keeps waiting.
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(2, 7)));
      await tester.pump();
      expect(view.erasing, isTrue);

      await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 7)));
      await _pumpFor(tester, 800);

      expect(view.erasing, isFalse);
      expect(_key('eraser-pick'), findsNothing);
      expect(rules.board.tileAt(const Cell(0, 7)), isNull);
      expect(rules.board.tileCount, 3);
      expect(view.board.tiles.length, 3 + rules.tray.length);
      expect(rules.moves, 0);
      expect(rules.jokersUsed, 1);
      expect(services.jokers.stock(JokerKind.eraser), 1);
    });

    testWidgets('the eraser does not take a stone, and is not spent on it', (
      tester,
    ) async {
      final services = _services(jokers: stocked());
      final state = await openWith(
        tester,
        services: services,
        script: const LevelScript(),
        level: _level(
          id: 20,
          prefillRows: 2,
          obstacles: const [
            ObstacleGroup(TileKind.stone, 2, ObstaclePattern.base),
          ],
          goals: const [WordsGoal(9)],
        ),
      );
      final rules = state.game;
      final stone = rules.board.occupiedCells.firstWhere(
        (cell) => rules.board.tileAt(cell)!.kind == TileKind.stone,
      );
      final tiles = rules.board.tileCount;

      await press(tester, 'eraser');
      await tester.tapAt(_cellOnScreen(tester, state.view, stone));
      await _pumpFor(tester, 400);

      expect(
        find.text(
          'Silgi yalnızca sütunun en üstündeki harfi siler; taşı, buzu ve '
          'kilidi silemez.',
        ),
        findsOneWidget,
      );
      expect(state.view.erasing, isTrue);
      expect(rules.board.tileCount, tiles);
      expect(rules.jokersUsed, 0);
      expect(services.jokers.stock(JokerKind.eraser), 2);
    });

    testWidgets('two jokers a game: after that the button says so', (
      tester,
    ) async {
      final services = _services(jokers: stocked(3));
      final state = await openWith(tester, services: services);

      await press(tester, 'hint');
      await press(tester, 'eraser');
      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(0, 7)));
      await _pumpFor(tester, 800);

      expect(state.game.jokersUsed, 2);
      expect(state.game.canUseJoker, isFalse);
      expect(label(tester, 'joker-toggle'), 'hak bitti');
      expect(live(tester, 'joker-toggle'), isFalse);
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(_key('joker-drawer'), findsNothing);
      expect(services.jokers.stock(JokerKind.wild), 3);
    });

    testWidgets('a joker that has run out can be had for an ad', (
      tester,
    ) async {
      final progress = _progressAfter(19);
      final services = _services(progress: progress, jokers: JokerInventory());
      final state = await openWith(tester, services: services);

      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(label(tester, 'joker-hint'), 'reklamla');
      expect(find.byTooltip('İpucu: reklam izleyerek'), findsOneWidget);

      await tester.tap(_key('joker-hint'));
      await _pumpFor(tester, 200);
      expect(_key('fake-ad'), findsOneWidget);
      expect(services.jokers.stock(JokerKind.hint), 0);

      await _pumpFor(tester, 1000);
      expect(_key('fake-ad'), findsNothing);
      expect(services.jokers.stock(JokerKind.hint), 1);
      expect(progress.rewardedAdsToday, 1);
      expect(find.text('1 ipucu eklendi.'), findsOneWidget);
      // The ad brought the joker; using it is the player's next tap.
      expect(state.game.jokersUsed, 0);
      expect(label(tester, 'joker-hint'), 'İpucu');
      expect(count(tester, 'joker-hint'), '1');
      expect(
        (services.analytics as _RecordingAnalytics).events,
        contains('joker_earned'),
      );
    });

    testWidgets('an ad closed early brings no joker', (tester) async {
      final progress = _progressAfter(19);
      final services = _services(progress: progress, jokers: JokerInventory());
      await openWith(tester, services: services);

      await press(tester, 'eraser');
      await _pumpFor(tester, 200);
      await tester.tap(_key('close-ad'));
      await _pumpFor(tester, 400);

      expect(services.jokers.stock(JokerKind.eraser), 0);
      expect(progress.rewardedAdsToday, 0);
      expect(label(tester, 'joker-eraser'), 'reklamla');
    });

    testWidgets('one wild letter a day for an ad, three jokers in all', (
      tester,
    ) async {
      final progress = _progressAfter(19);
      final jokers = JokerInventory();
      final services = _services(progress: progress, jokers: jokers);
      final today = services.today;
      // The day's wild letter has been had and used.
      jokers
        ..adWatchedFor(JokerKind.wild, today)
        ..spend(JokerKind.wild);
      await openWith(tester, services: services);

      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(label(tester, 'joker-wild'), 'Joker harf');
      expect(count(tester, 'joker-wild'), '0');
      expect(live(tester, 'joker-wild'), isFalse);
      expect(label(tester, 'joker-hint'), 'reklamla');

      jokers
        ..adWatchedFor(JokerKind.hint, today)
        ..spend(JokerKind.hint)
        ..adWatchedFor(JokerKind.hint, today)
        ..spend(JokerKind.hint);
      // The drawer is drawn anew.
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(label(tester, 'joker-hint'), 'İpucu');
      expect(live(tester, 'joker-hint'), isFalse);
      expect(live(tester, 'joker-eraser'), isFalse);
    });

    testWidgets('no ad is offered for a joker before level 5 is done', (
      tester,
    ) async {
      await openWith(tester, services: _services(jokers: JokerInventory()));
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      for (final key in ['joker-hint', 'joker-eraser', 'joker-wild']) {
        expect(live(tester, key), isFalse, reason: key);
        expect(count(tester, key), '0', reason: key);
      }
    });

    testWidgets('when no ad loads the button says so; a tap tries', (
      tester,
    ) async {
      final services = _services(
        progress: _progressAfter(19),
        jokers: JokerInventory(),
        adsFail: true,
      );
      await openWith(tester, services: services);
      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      expect(label(tester, 'joker-hint'), 'reklam yok');
      await tester.tap(_key('joker-hint'));
      await _pumpFor(tester, 1600);
      expect(find.text('Reklam yüklenemedi. Sonra dene.'), findsOneWidget);
      expect(services.jokers.stock(JokerKind.hint), 0);
    });

    testWidgets('are off while a move plays out', (tester) async {
      final state = await openWith(tester);
      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(2, 7)));
      await _pumpFor(tester, 100);
      expect(state.view.busy, isTrue);

      await tester.tap(_key('joker-toggle'));
      await tester.pump();
      for (final key in ['joker-hint', 'joker-eraser', 'joker-wild']) {
        expect(live(tester, key), isFalse, reason: key);
      }
      await _pumpFor(tester, 1200);
    });

    group('earning', () {
      testWidgets('the fifth level in a row and the fifth with three stars '
          'bring a joker each, named on the card of the win', (tester) async {
        final jokers = JokerInventory();
        for (var id = 1; id <= 4; id++) {
          jokers.levelWon(
            id,
            stars: 3,
            firstCompletion: true,
            firstTry: true,
            usedJoker: false,
          );
        }
        final services = _services(
          progress: _progressAfter(11),
          jokers: jokers,
        );
        final state = await _openLevel(
          tester,
          _level(),
          script: _twoWords,
          services: services,
        );

        await _move(tester, state.view, 0, 2);

        expect(_key('level-won'), findsOneWidget);
        expect(
          _textOf(tester, 'joker-earned-threeStars'),
          '3 yıldız ödülü: 1 ipucu',
        );
        expect(_textOf(tester, 'joker-earned-streak'), 'Seri ödülü: 1 silgi');
        expect(jokers.stock(JokerKind.hint), 1);
        expect(jokers.stock(JokerKind.eraser), 1);
        expect(jokers.threeStarCount, 0);
        expect(jokers.streakCount, 0);
        expect(
          (services.analytics as _RecordingAnalytics).events.where(
            (event) => event == 'joker_earned',
          ),
          hasLength(2),
        );
      });

      testWidgets('a win with a joker counts towards none of them', (
        tester,
      ) async {
        final jokers = stocked();
        final services = _services(
          progress: _progressAfter(11),
          jokers: jokers,
        );
        final state = await _openLevel(
          tester,
          _level(),
          script: _twoWords,
          services: services,
        );

        await press(tester, 'wild');
        await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(2, 7)));
        await _pumpFor(tester, 1200);

        expect(_key('level-won'), findsOneWidget);
        expect(jokers.threeStarCount, 0);
        expect(jokers.streakCount, 0);
      });

      testWidgets('a lost level breaks the streak', (tester) async {
        final jokers = JokerInventory()
          ..levelWon(
            1,
            stars: 3,
            firstCompletion: true,
            firstTry: true,
            usedJoker: false,
          );
        final services = _services(
          progress: _progressAfter(19),
          jokers: jokers,
        );
        final state = await _openLevel(
          tester,
          _crowdedLevel(),
          services: services,
        );
        expect(jokers.streakCount, 1);

        await _fillBoard(tester, state.view);

        expect(_key('level-lost'), findsOneWidget);
        expect(jokers.streakCount, 0);
        expect(jokers.threeStarCount, 1);
      });

      testWidgets('a full stock loses the joker, and says so', (tester) async {
        final jokers = JokerInventory();
        for (var id = 1; id <= 4; id++) {
          jokers.levelWon(
            id,
            stars: 2,
            firstCompletion: true,
            firstTry: true,
            usedJoker: false,
          );
        }
        jokers.fill(3);
        final services = _services(
          progress: _progressAfter(11),
          jokers: jokers,
        );
        final state = await _openLevel(
          tester,
          _level(),
          script: _twoWords,
          services: services,
        );
        expect(JokerKind.values.every(jokers.isFull), isTrue);

        await _move(tester, state.view, 0, 2);

        expect(
          _textOf(tester, 'joker-earned-streak'),
          'Seri ödülü: stok dolu, silgi eklenemedi',
        );
        expect(
          find.text('Joker stoğu dolu: kazanılan joker eklenemedi.'),
          findsOneWidget,
        );
        expect(jokers.stock(JokerKind.eraser), 3);
      });

      testWidgets('the map shows the stock and how far the counters are', (
        tester,
      ) async {
        final jokers = JokerInventory()
          ..levelWon(
            1,
            stars: 3,
            firstCompletion: true,
            firstTry: true,
            usedJoker: false,
          )
          ..levelWon(
            2,
            stars: 2,
            firstCompletion: true,
            firstTry: true,
            usedJoker: false,
          )
          ..longWordMade();
        final services = _services(progress: _progressAfter(2), jokers: jokers);
        await _pumpApp(tester, services: services);
        await tester.tap(_key('open-map'));
        await _pumpFor(tester, 600);

        expect(
          _textOf(tester, 'joker-counters'),
          '3 yıldız 1/5 · Seri 2/5 · Uzun kelime 1/3',
        );
        // The day's gift came with opening the game.
        expect(_textOf(tester, 'stock-hint'), 'İpucu 1');
        expect(_textOf(tester, 'stock-eraser'), 'Silgi 0');
        expect(_textOf(tester, 'stock-wild'), 'Joker harf 0');
      });

      testWidgets('before a level starts a joker that has run out can be had '
          'for an ad', (tester) async {
        final progress = _progressAfter(12);
        final services = _services(progress: progress);
        await _pumpApp(tester, services: services);
        await tester.tap(_key('open-map'));
        await _pumpFor(tester, 600);
        await tester.tap(_key('map-level-13'));
        await _pumpFor(tester, 600);

        expect(_key('joker-shelf'), findsOneWidget);
        // The day's gift is a hint; the other two have run out.
        expect(_textOf(tester, 'shelf-hint'), '1 adet');
        expect(_key('shelf-ad-hint'), findsNothing);
        expect(_textOf(tester, 'shelf-eraser'), 'reklamla +1');

        await tester.tap(_key('shelf-ad-eraser'));
        await _pumpFor(tester, 200);
        expect(_key('fake-ad'), findsOneWidget);
        await _pumpFor(tester, 1000);

        expect(services.jokers.stock(JokerKind.eraser), 1);
        expect(_textOf(tester, 'shelf-eraser'), '1 adet');
        expect(progress.rewardedAdsToday, 1);
        expect(_key('level-sheet'), findsOneWidget);
      });

      testWidgets('the day\'s gift comes with opening the game, once a day', (
        tester,
      ) async {
        var now = DateTime(2026, 12, 8, 9);
        final services = _services(clock: () => now);
        await _pumpApp(tester, services: services);

        expect(
          _textOf(tester, 'daily-gift'),
          'Günlük hediye · 1. gün: 1 ipucu',
        );
        expect(services.jokers.stock(JokerKind.hint), 1);

        // Later the same day there is nothing more.
        now = DateTime(2026, 12, 8, 21);
        await tester.pumpWidget(const SizedBox());
        await _pumpApp(tester, services: services);
        expect(_key('daily-gift'), findsNothing);
        expect(services.jokers.stock(JokerKind.hint), 1);

        now = DateTime(2026, 12, 9, 8);
        await tester.pumpWidget(const SizedBox());
        await _pumpApp(tester, services: services);
        expect(
          _textOf(tester, 'daily-gift'),
          'Günlük hediye · 2. gün: 1 silgi',
        );
        expect(services.jokers.stock(JokerKind.eraser), 1);
      });

      testWidgets('a bonus round says what its tier brought', (tester) async {
        final services = _services();
        final state = await _openBonus(tester, services: services);

        await tester.tap(_key('finish-bonus'));
        await _pumpFor(tester, 400);
        await tester.tap(_key('confirm-finish-yes'));
        await _pumpFor(tester, 600);

        expect(state.game.tier, BonusTier.none);
        expect(
          _textOf(tester, 'bonus-no-reward'),
          'Bronz ve üstü bir joker kazandırır.',
        );
        expect(services.jokers.stock(JokerKind.hint), 0);
        // Jokers are not used in a bonus round.
        expect(_key('joker-toggle'), findsNothing);
      });
    });

    group('lessons', () {
      Future<LevelScreenState> openLesson(
        WidgetTester tester,
        int level, {
        AppServices? services,
        Size size = _phone,
      }) async {
        await _pumpApp(
          tester,
          services:
              services ??
              _services(
                progress: _progressAfter(level - 1),
                dictionary: _turkish,
              ),
          launchOptions: LaunchOptions(level: level),
          size: size,
        );
        await _pumpFor(tester, 600);
        return _levelScreen(tester);
      }

      testWidgets('level 14 gives an eraser and waits until it is used', (
        tester,
      ) async {
        final services = _services(
          progress: _progressAfter(13),
          dictionary: _turkish,
        );
        final state = await openLesson(tester, 14, services: services);
        final view = state.view;
        final rules = state.game;

        expect(services.jokers.stock(JokerKind.eraser), 1);
        expect(
          _textOf(tester, 'joker-lesson'),
          'Hediye: 1 silgi. ${LevelLessons.beforeJoker[JokerKind.eraser]}',
        );
        expect(_key('joker-beckon'), findsOneWidget);

        // The board takes no letter before the eraser.
        await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 0)));
        await _pumpFor(tester, 600);
        expect(rules.moves, 0);
        expect(state.mixerEnabled, isFalse);

        await tester.tap(_key('joker-toggle'));
        await tester.pump();
        expect(
          find.descendant(
            of: _key('joker-eraser'),
            matching: _key('joker-beckon'),
          ),
          findsOneWidget,
        );
        await tester.tap(_key('joker-eraser'));
        await tester.pump();
        expect(_key('eraser-pick'), findsOneWidget);

        final top = Cell(0, rules.board.landingRow(0)! + 1);
        await tester.tapAt(_cellOnScreen(tester, view, top));
        await _pumpFor(tester, 800);

        expect(rules.jokersUsed, 1);
        expect(rules.moves, 0);
        expect(services.jokers.stock(JokerKind.eraser), 0);
        expect(services.jokerLessonDone(JokerKind.eraser), isTrue);
        expect(_key('joker-lesson'), findsNothing);
        expect(
          _textOf(tester, 'note-text'),
          LevelLessons.afterJoker[JokerKind.eraser],
        );
        expect(view.inputLocked, isFalse);

        await tester.tap(_key('lesson-read'));
        await tester.pump();
        expect(_key('joker-after'), findsNothing);
      });

      testWidgets('level 17 gives a wild letter and walks through dropping '
          'it next to two letters', (tester) async {
        final services = _services(
          progress: _progressAfter(16),
          dictionary: _turkish,
        );
        final state = await openLesson(tester, 17, services: services);
        final view = state.view;
        final rules = state.game;
        final script = (await services.levels.script(
          rules.level,
          Language.turkish,
        ))!;
        final move = script.moves.single;

        expect(services.jokers.stock(JokerKind.wild), 1);
        expect(
          _textOf(tester, 'joker-lesson'),
          'Hediye: 1 joker harf. ${LevelLessons.beforeJoker[JokerKind.wild]}',
        );

        await tester.tap(_key('joker-toggle'));
        await tester.pump();
        await tester.tap(_key('joker-wild'));
        await _pumpFor(tester, 300);

        expect(rules.offeredWild, isNotNull);
        expect(_key('joker-lesson'), findsNothing);
        expect(view.guidePhase, GuidePhase.pickColumn);
        // Only the pointed-out column takes it.
        await tester.tapAt(_cellOnScreen(tester, view, const Cell(5, 7)));
        await _pumpFor(tester, 600);
        expect(rules.moves, 0);

        await tester.tapAt(_cellOnScreen(tester, view, Cell(move.column, 7)));
        await _pumpFor(tester, 1500);

        expect(view.lastWord, move.word);
        expect(rules.moves, 1);
        expect(rules.jokersUsed, 1);
        expect(services.jokers.stock(JokerKind.wild), 0);
        expect(services.jokerLessonDone(JokerKind.wild), isTrue);
        expect(
          _textOf(tester, 'note-text'),
          LevelLessons.afterMove['wild']!.single,
        );
      });

      testWidgets('level 8 gives a hint and teaches it on the third move', (
        tester,
      ) async {
        final services = _services(
          progress: _progressAfter(7),
          dictionary: _turkish,
        );
        final state = await openLesson(tester, 8, services: services);
        final view = state.view;
        final rules = state.game;

        // One from the day's gift, one from the level.
        expect(services.jokers.stock(JokerKind.hint), 2);
        expect(_key('joker-lesson'), findsNothing);

        for (var move = 0; move < 2; move++) {
          view.dropSelected(move);
          await _pumpFor(tester, 1500);
        }
        expect(rules.moves, 2);
        expect(
          _textOf(tester, 'joker-lesson'),
          'Hediye: 1 ipucu. ${LevelLessons.beforeJoker[JokerKind.hint]}',
        );
        expect(view.inputLocked, isTrue);

        await tester.tap(_key('joker-toggle'));
        await tester.pump();
        await tester.tap(_key('joker-hint'));
        await _pumpFor(tester, 300);

        expect(_key('joker-lesson'), findsNothing);
        expect(view.inputLocked, isFalse);
        expect(view.hint, isNotNull);
        expect(rules.jokersUsed, 1);
        expect(rules.moves, 2);
        expect(services.jokerLessonDone(JokerKind.hint), isTrue);
        expect(
          _textOf(tester, 'note-text'),
          LevelLessons.afterJoker[JokerKind.hint],
        );
        // The card goes with the next move.
        final hint = view.hint!;
        await tester.tapAt(_cellOnScreen(tester, view, Cell(hint.col, 6)));
        await _pumpFor(tester, 1500);
        expect(_key('joker-after'), findsNothing);
      });

      testWidgets('a lesson is given once: the level plays as any other the '
          'next time', (tester) async {
        final services = _services(
          progress: _progressAfter(13),
          dictionary: _turkish,
        )..markJokerLessonDone(JokerKind.eraser);
        services.jokers.giveLessonGift(JokerKind.eraser);
        final state = await openLesson(tester, 14, services: services);

        expect(_key('joker-lesson'), findsNothing);
        expect(state.view.inputLocked, isFalse);
        expect(services.jokers.stock(JokerKind.eraser), 1);
      });

      for (final size in _phoneViewports) {
        final name = '${size.width.toInt()}x${size.height.toInt()}';
        testWidgets('the lesson of level 14 fits $name', (tester) async {
          final state = await openLesson(tester, 14, size: size);
          final view = state.view;

          expect(tester.takeException(), isNull);
          _expectBoardFits(tester, view, size);
          _expectTouchTargets(tester, ['joker-toggle', 'mixer-button'], size);
          // The card leaves the letters of the board in view.
          final card = tester.getRect(
            find
                .ancestor(
                  of: _key('note-text'),
                  matching: find.byType(Container),
                )
                .first,
          );
          final top = view.game.board.height - state.game.level.prefillRows;
          final letters =
              _cellOnScreen(tester, view, Cell(0, top)).dy -
              view.board.cell / 2;
          expect(card.bottom, lessThanOrEqualTo(letters));

          await tester.tap(_key('joker-toggle'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          _expectTouchTargets(tester, [
            'joker-toggle',
            'joker-hint',
            'joker-eraser',
            'joker-wild',
          ], size);
        });
      }
    });

    group('in the endless mode', () {
      Future<EndlessScreenState> openStacked(
        WidgetTester tester, {
        AppServices? services,
        List<String> rows = const ['ŞZŞTŞZ', 'UAUAUA'],
      }) async {
        final all = services ?? _services(jokers: stocked());
        all.endlessIntroSeen = true;
        await _pumpScreen(
          tester,
          EndlessScreen(
            services: all,
            language: Language.turkish,
            dictionary: Dictionary(_words),
            game: _StackedEndless(rows),
          ),
        );
        return _endlessScreen(tester);
      }

      testWidgets('the letter waits while the jokers are open', (tester) async {
        final state = await openStacked(tester);
        final rules = state.game;
        final row = rules.piece!.row;

        await tester.tap(_key('joker-toggle'));
        await tester.pump();
        expect(state.view.onHold, isTrue);
        expect(_key('steer-left'), findsNothing);
        for (final key in ['joker-hint', 'joker-eraser', 'joker-wild']) {
          expect(live(tester, key), isTrue, reason: key);
        }
        await _pumpFor(tester, 2500);
        expect(rules.piece!.row, row);

        await tester.tap(_key('joker-toggle'));
        await tester.pump();
        expect(state.view.onHold, isFalse);
        expect(_key('steer-left'), findsOneWidget);
        await _pumpFor(tester, 2500);
        expect(rules.piece!.row, greaterThan(row));
        expect(rules.jokersUsed, 0);
      });

      testWidgets('the wild letter takes the place of the falling letter; '
          'the hint lights a column and holds the fall two seconds', (
        tester,
      ) async {
        final services = _services(jokers: stocked());
        // On an U that stands on a Ş a K makes KUŞ.
        final state = await openStacked(
          tester,
          services: services,
          rows: const ['UAUAUA', 'ŞZŞTŞZ'],
        );
        final view = state.view;
        final rules = state.game;

        await press(tester, 'wild');
        expect(rules.piece!.tile.isWild, isTrue);
        expect(rules.jokersUsed, 1);
        expect(services.jokers.stock(JokerKind.wild), 1);
        expect(view.onHold, isFalse);

        // The wild letter makes a word in every column.
        await press(tester, 'hint');
        final row = rules.piece!.row;
        expect(view.hintColumn, isNotNull);
        expect(view.board.beckonCell, isNotNull);
        expect(rules.jokersUsed, 2);
        expect(services.jokers.stock(JokerKind.hint), 1);
        await _pumpFor(tester, 1800);
        expect(rules.piece!.row, row);
        await _pumpFor(tester, 2500);
        expect(rules.piece!.row, greaterThan(row));
        expect(label(tester, 'joker-toggle'), 'hak bitti');
      });

      testWidgets('the letter waits while the eraser picks its letter', (
        tester,
      ) async {
        final services = _services(jokers: stocked());
        final state = await openStacked(tester, services: services);
        final view = state.view;
        final rules = state.game;
        final piece = rules.piece!.tile;
        final row = rules.piece!.row;

        await press(tester, 'eraser');
        expect(view.erasing, isTrue);
        expect(view.onHold, isTrue);
        expect(_key('eraser-pick'), findsOneWidget);
        await _pumpFor(tester, 2500);
        expect(rules.piece!.row, row);

        await tester.tapAt(_cellOnScreen(tester, view, const Cell(0, 6)));
        await _pumpFor(tester, 800);

        expect(view.erasing, isFalse);
        expect(view.onHold, isFalse);
        expect(rules.piece!.tile, piece);
        // The Ş on top of the first column is gone.
        expect(rules.board.tileAt(const Cell(0, 6)), isNull);
        expect(rules.board.tileAt(const Cell(0, 7))!.letter, 'U');
        expect(rules.jokersUsed, 1);
        expect(services.jokers.stock(JokerKind.eraser), 1);
      });

      for (final size in _phoneViewports) {
        final name = '${size.width.toInt()}x${size.height.toInt()}';
        testWidgets('the jokers fit $name', (tester) async {
          final state = await _openEndless(
            tester,
            size: size,
            services: _services(jokers: stocked()),
          );

          expect(tester.takeException(), isNull);
          _expectBoardFits(tester, state.view, size);
          _expectTouchTargets(tester, [
            'steer-left',
            'drop-now',
            'steer-right',
            'joker-toggle',
            'mixer-button',
          ], size);

          await tester.tap(_key('joker-toggle'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          _expectTouchTargets(tester, [
            'joker-toggle',
            'joker-hint',
            'joker-eraser',
            'joker-wild',
          ], size);
        });
      }
    });

    for (final (language, size) in _phoneScreens) {
      final name = _screenName(language, size);
      testWidgets('the drawer and a tray of four fit $name', (tester) async {
        _speak(tester, language);
        final state = await openWith(tester, size: size);
        final view = state.view;

        expect(tester.takeException(), isNull);
        _expectBoardFits(tester, view, size);
        _expectTouchTargets(tester, ['joker-toggle', 'mixer-button'], size);
        final toggle = tester.getRect(_key('joker-toggle'));
        expect(toggle.width, greaterThanOrEqualTo(48));
        expect(toggle.height, greaterThanOrEqualTo(48));

        await tester.tap(_key('joker-toggle'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, [
          'joker-toggle',
          'joker-hint',
          'joker-eraser',
          'joker-wild',
        ], size);
        final drawer = tester.getRect(_key('joker-drawer'));
        expect(drawer.left, greaterThanOrEqualTo(0));
        expect(drawer.right, lessThanOrEqualTo(size.width));
        expect(drawer.bottom, lessThanOrEqualTo(size.height));

        // With the wild letter the tray has four letters, still a finger
        // apart and clear of the buttons at either end.
        await tester.tap(_key('joker-wild'));
        await _pumpFor(tester, 400);
        expect(state.game.tray, hasLength(4));
        final slots = [
          for (var slot = 0; slot < 4; slot++)
            _slotOnScreen(tester, view, slot),
        ];
        for (var slot = 1; slot < 4; slot++) {
          expect(slots[slot].dx - slots[slot - 1].dx, greaterThanOrEqualTo(44));
        }
        final mixer = tester.getRect(_key('mixer-button'));
        expect(slots.first.dx - toggle.right, greaterThanOrEqualTo(22));
        expect(mixer.left - slots.last.dx, greaterThanOrEqualTo(22));
      });
    }
  });

  group('duel', () {
    testWidgets('Kapışma opens the rivals: the first is open, the others '
        'wait for the one before', (tester) async {
      final dictionaries = _FixedDictionaries(Dictionary(_words));
      await _pumpApp(tester, services: _services(dictionaries: dictionaries));
      expect(
        _textOf(tester, 'play-duel-detail'),
        'Aynı tahtada rakibine karşı',
      );

      await tester.tap(_key('play-duel'));
      await _pumpFor(tester, 600);

      expect(find.byType(DuelLobbyScreen), findsOneWidget);
      expect(duelRivals, hasLength(GameConfig.duelRivals.length));
      for (var rival = 1; rival <= duelRivals.length; rival++) {
        expect(_key('duel-rival-$rival'), findsOneWidget);
      }
      expect(_key('duel-two-players'), findsOneWidget);

      await tester.tap(_key('duel-rival-2'));
      await _pumpFor(tester, 400);
      expect(find.byType(DuelScreen), findsNothing);
      expect(find.text('Bu rakip, Defne yenilince açılır.'), findsOneWidget);

      await tester.tap(_key('duel-rival-1'));
      await _pumpFor(tester, 600);
      expect(_duelScreen(tester).rival, 1);
      expect(dictionaries.requested, [Language.turkish]);

      await tester.tap(_key('leave-game'));
      await _pumpFor(tester, 600);
      expect(find.byType(DuelScreen), findsNothing);
      expect(find.byType(DuelLobbyScreen), findsOneWidget);
    });

    testWidgets('walks a first-time player through, with the game on hold', (
      tester,
    ) async {
      final services = _services();
      final state = await _openDuel(
        tester,
        services: services,
        intro: true,
        game: _duel(starts: DuelSide.second),
      );

      expect(_key('duel-intro'), findsOneWidget);
      // Neither the rival nor the player moves while the card is read.
      await _pumpFor(tester, 2000);
      expect(state.game.moves, 0);
      await tester.tapAt(_cellOnScreen(tester, state.view, const Cell(5, 7)));
      await tester.pump();
      expect(state.game.moves, 0);

      await tester.tap(_key('intro-continue'));
      await tester.pump();
      await tester.tap(_key('intro-continue'));
      await tester.pump();
      expect(_textOf(tester, 'intro-continue'), 'Başla');
      await tester.tap(_key('intro-continue'));
      await _pumpFor(tester, 2400);

      expect(_key('duel-intro'), findsNothing);
      expect(services.hasSeen('duel_intro'), isTrue);
      expect(state.game.moves, 1);
    });

    testWidgets('the points of a word go to the side that dropped its last '
        'letter', (tester) async {
      final state = await _openDuel(tester, rival: null, game: _duel(turns: 2));
      expect(_textOf(tester, 'duel-turn-text'), 'Tur 1/2 · Sıra Mavi\'de');
      expect(_textOf(tester, 'duel-turns-first'), '2');

      await _move(tester, state.view, 0, 2);

      expect(state.game.wordsOf(DuelSide.first), ['KUŞ']);
      final points = Scoring.wordScore('KUŞ', Language.turkish);
      expect(_textOf(tester, 'duel-score-first'), '${shownPoints(points)}');
      expect(_textOf(tester, 'duel-score-second'), '0');
      expect(_textOf(tester, 'duel-turn-text'), 'Tur 1/2 · Sıra Turuncu\'da');
      expect(_textOf(tester, 'duel-turns-first'), '1');

      // The other side takes the letter the first one left in the tray;
      // the round is over once its move has played out.
      state.view
        ..selectSlot(1)
        ..dropSelected(5);
      await tester.pump();
      expect(state.game.round, 2);
      expect(_textOf(tester, 'duel-turn-text'), 'Tur 1/2 · Sıra Turuncu\'da');
      await _pumpFor(tester, 1200);
      expect(state.game.wordsOf(DuelSide.second), ['ÇAY']);
      expect(
        _textOf(tester, 'duel-score-second'),
        '${shownPoints(Scoring.wordScore('ÇAY', Language.turkish))}',
      );
      expect(_textOf(tester, 'duel-turn-text'), 'Tur 2/2 · Sıra Mavi\'de');
    });

    testWidgets('the score of a word shows while it bursts, on its own side', (
      tester,
    ) async {
      final state = await _openDuel(tester, rival: null, game: _duel(turns: 2));
      final view = state.view;

      view.dropSelected(2);
      await tester.pump();
      // The move is booked, but not shown yet.
      expect(state.game.scoreOf(DuelSide.first), greaterThan(0));
      expect(view.shownScore(DuelSide.first), 0);
      expect(view.turnShown, DuelSide.first);
      expect(view.roundShown, 1);

      await _pumpFor(tester, 1200);
      expect(
        view.shownScore(DuelSide.first),
        state.game.scoreOf(DuelSide.first),
      );
      expect(view.shownScore(DuelSide.second), 0);
      expect(view.turnShown, DuelSide.second);
    });

    testWidgets('the rival answers by itself; the board waits for it', (
      tester,
    ) async {
      final recorder = _Recorder();
      final state = await _openDuel(
        tester,
        services: _services(recorder: recorder),
        game: _duel(turns: 2),
      );
      final view = state.view;

      // The player passes the word up.
      await tester.tapAt(_slotOnScreen(tester, view, 2));
      await tester.pump();
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(5, 7)));
      await _pumpFor(tester, 400);
      expect(state.game.moves, 1);
      expect(view.rivalToMove, isTrue);
      expect(_textOf(tester, 'duel-turn-text'), 'Tur 1/2 · Defne oynuyor');

      // A tap during the rival's turn does nothing.
      await tester.tapAt(_cellOnScreen(tester, view, const Cell(5, 7)));
      await tester.pump();
      expect(state.game.moves, 1);

      await _pumpFor(tester, 2400);
      expect(state.game.moves, 2);
      expect(state.game.wordsOf(DuelSide.second), hasLength(1));
      expect(state.game.scoreOf(DuelSide.second), greaterThan(0));
      expect(view.rivalToMove, isFalse);
      expect(_textOf(tester, 'duel-turn-text'), 'Tur 2/2 · Sıra sende');
      expect(recorder.sound.kinds, contains(SoundKind.word));
    });

    testWidgets('a win is booked, opens the next rival and leads on to it', (
      tester,
    ) async {
      final recorder = _Recorder();
      final analytics = _RecordingAnalytics();
      final services = _services(recorder: recorder, analytics: analytics);
      final state = await _openDuel(
        tester,
        services: services,
        game: _oneWordDuel(),
      );

      await _move(tester, state.view, 0, 2);
      await _pumpFor(tester, 2400);

      expect(_key('duel-over'), findsOneWidget);
      expect(_textOf(tester, 'duel-result'), 'Kazandın!');
      expect(
        _textOf(tester, 'duel-final-first'),
        '${shownPoints(state.game.scoreOf(DuelSide.first))}',
      );
      expect(_textOf(tester, 'duel-final-second'), '0');
      expect(_key('rival-unlocked'), findsOneWidget);
      expect(find.text('Yeni rakip açıldı: Kerem'), findsOneWidget);
      expect(services.progress.openRival, 2);
      expect(services.progress.duel(1).wins, 1);
      expect(services.progress.duelWins, 1);
      // Only the player's own words are kept.
      expect(services.stats.totalWords, 1);
      expect(services.stats.streakOn(services.today), 1);
      expect(recorder.sound.kinds, contains(SoundKind.streak));
      expect(analytics.events, containsAll(['duel_start', 'duel_end']));
      expect(analytics.events, isNot(contains('duel_quit')));

      await tester.tap(_key('duel-next'));
      await _pumpFor(tester, 400);
      expect(_key('duel-over'), findsNothing);
      expect(state.rival, 2);
      expect(state.game.isOver, isFalse);
      expect(state.game.turnsPerSide, GameConfig.duelTurnsPerSide);
      expect(state.game.toMove, DuelSide.first);
    });

    testWidgets('a loss offers a rematch, in which the rival moves first', (
      tester,
    ) async {
      final recorder = _Recorder();
      final services = _services(recorder: recorder);
      final state = await _openDuel(tester, services: services);

      await _move(tester, state.view, 2, 5);
      await _pumpFor(tester, 2400);

      expect(_textOf(tester, 'duel-result'), 'Defne kazandı');
      expect(_key('rival-unlocked'), findsNothing);
      expect(_key('duel-next'), findsNothing);
      expect(services.progress.openRival, 1);
      expect(services.progress.duel(1).losses, 1);
      // The rival's word is not the player's.
      expect(services.stats.totalWords, 0);
      expect(recorder.sound.kinds, contains(SoundKind.gameOver));

      expect(_textOf(tester, 'duel-again'), 'Rövanş');
      await tester.tap(_key('duel-again'));
      await _pumpFor(tester, 300);
      expect(_key('duel-over'), findsNothing);
      expect(state.rival, 1);
      expect(state.game.starts, DuelSide.second);
      expect(state.view.rivalToMove, isTrue);
    });

    testWidgets('two players share the tray; the card names the winner', (
      tester,
    ) async {
      final services = _services();
      final state = await _openDuel(tester, rival: null, services: services);

      await _move(tester, state.view, 2, 5);
      await _move(tester, state.view, 0, 2);

      expect(_textOf(tester, 'duel-result'), 'Turuncu kazandı!');
      expect(find.textContaining('Turuncu · 1 kelime'), findsOneWidget);
      expect(services.progress.sharedDuels, 1);
      expect(services.progress.duel(1).games, 0);
      // The words of a shared game are nobody's record.
      expect(services.stats.totalWords, 0);
      expect(services.stats.streakOn(services.today), 1);

      await tester.tap(_key('duel-lobby'));
      await _pumpFor(tester, 400);
    });

    testWidgets('equal scores are a draw', (tester) async {
      final services = _services();
      final state = await _openDuel(
        tester,
        services: services,
        game: _duel(dictionary: Dictionary(const [])),
      );

      await _move(tester, state.view, 0, 2);
      await _pumpFor(tester, 2400);

      expect(_textOf(tester, 'duel-result'), 'Berabere!');
      expect(services.progress.duel(1).draws, 1);
      expect(services.progress.openRival, 1);
    });

    testWidgets('a word the game must not show is not named on the card', (
      tester,
    ) async {
      final state = await _openDuel(
        tester,
        game: _duel(
          dictionary: Dictionary(const ['KUŞ'], hidden: const ['KUŞ']),
        ),
      );

      await _move(tester, state.view, 0, 2);
      await _pumpFor(tester, 2400);

      expect(_textOf(tester, 'duel-result'), 'Kazandın!');
      expect(find.textContaining('KUŞ'), findsNothing);
      expect(find.textContaining('1 kelime kurdun'), findsOneWidget);
    });

    testWidgets('a duel that is left is told to the analytics and counts '
        'for nothing', (tester) async {
      final analytics = _RecordingAnalytics();
      final services = _services(analytics: analytics);
      final state = await _openDuel(
        tester,
        services: services,
        game: _duel(turns: 3),
      );
      await _move(tester, state.view, 0, 2);

      await tester.pumpWidget(const SizedBox());

      expect(analytics.events, contains('duel_quit'));
      expect(analytics.events, isNot(contains('duel_end')));
      expect(services.progress.duel(1).games, 0);
    });

    testWidgets('the rules sheet tells who gets the points', (tester) async {
      await _openDuel(tester);

      await tester.tap(_key('show-rules'));
      await tester.pumpAndSettle();

      expect(_key('rules-sheet'), findsOneWidget);
      expect(find.textContaining('tamamlayan harfi bırakan'), findsOneWidget);
    });

    testWidgets('the rivals show the wins and the home screen who is next', (
      tester,
    ) async {
      final services = _services();
      services.progress
        ..recordDuel(1, DuelResult.win)
        ..recordDuel(1, DuelResult.win)
        ..recordDuel(2, DuelResult.loss);
      await _pumpApp(tester, services: services);
      expect(_textOf(tester, 'play-duel-detail'), 'Sıradaki rakip: Kerem');

      await tester.tap(_key('play-duel'));
      await _pumpFor(tester, 600);

      expect(_textOf(tester, 'duel-wins-1'), '2');
      expect(_key('duel-wins-2'), findsNothing);
    });

    testWidgets('an ad may come after a duel that was won, not after one '
        'that was lost', (tester) async {
      var now = DateTime(2026, 12, 9, 14);
      final interstitials = _CountingInterstitials();
      final services = _services(
        progress: _progressAfter(11),
        clock: () => now,
        interstitials: interstitials,
      );
      now = now.add(const Duration(minutes: 30));
      var state = await _openDuel(tester, services: services);
      await _move(tester, state.view, 2, 5);
      await _pumpFor(tester, 2400);
      expect(_textOf(tester, 'duel-result'), 'Defne kazandı');

      await tester.tap(_key('duel-again'));
      await _pumpFor(tester, 300);
      expect(interstitials.shown, 0);

      await tester.pumpWidget(const SizedBox());
      state = await _openDuel(tester, services: services, game: _oneWordDuel());
      await _move(tester, state.view, 0, 2);
      await _pumpFor(tester, 2400);
      expect(_textOf(tester, 'duel-result'), 'Kazandın!');

      await tester.tap(_key('duel-again'));
      await _pumpFor(tester, 300);
      expect(interstitials.shown, 1);
      expect(
        (services.analytics as _RecordingAnalytics).events,
        contains('interstitial_ad'),
      );
    });

    for (final (language, size) in _phoneScreens) {
      final name = _screenName(language, size);

      testWidgets('the rivals fit $name', (tester) async {
        _speak(tester, language);
        await _pumpApp(tester, size: size);
        _expectTouchTargets(tester, ['play-duel'], size);
        await tester.tap(_key('play-duel'));
        await _pumpFor(tester, 600);

        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, ['leave-game', 'duel-rival-1'], size);
        await tester.ensureVisible(_key('duel-two-players'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, ['duel-two-players'], size);
      });

      testWidgets('a duel fits $name', (tester) async {
        _speak(tester, language);
        final state = await _openDuel(
          tester,
          rival: 5,
          intro: true,
          size: size,
        );

        expect(tester.takeException(), isNull);
        _expectBoardFits(tester, state.view, size);
        _expectTouchTargets(tester, [
          'leave-game',
          'show-rules',
          'intro-skip',
          'intro-continue',
        ], size);
        for (final key in [
          'duel-side-first',
          'duel-side-second',
          'duel-turn',
        ]) {
          final part = tester.getRect(_key(key));
          expect(part.left, greaterThanOrEqualTo(0), reason: key);
          expect(part.right, lessThanOrEqualTo(size.width), reason: key);
        }
        // The card leaves the tray in view.
        final card = tester.getRect(
          find
              .ancestor(of: _key('note-text'), matching: find.byType(Container))
              .first,
        );
        expect(card.bottom, lessThan(_slotOnScreen(tester, state.view, 0).dy));
      });

      testWidgets('the card of a finished duel fits $name', (tester) async {
        _speak(tester, language);
        final state = await _openDuel(tester, size: size, game: _oneWordDuel());
        await _move(tester, state.view, 0, 2);
        await _pumpFor(tester, 2400);

        expect(tester.takeException(), isNull);
        expect(_key('rival-unlocked'), findsOneWidget);
        final card = tester.getRect(_key('duel-over'));
        expect(card.top, greaterThanOrEqualTo(0));
        expect(card.bottom, lessThanOrEqualTo(size.height));
        _expectTouchTargets(tester, [
          'duel-next',
          'duel-again',
          'duel-lobby',
        ], size);
      });
    }
  });

  group('the save', () {
    testWidgets('progress, jokers, records and lessons come back after a '
        'reload', (tester) async {
      final recorder = _Recorder();
      final first = _services(
        recorder: recorder,
        vault: _vaultIn(recorder.store),
      );
      for (var id = 1; id <= 3; id++) {
        first.progress.startAttempt(id);
        first.progress.completeLevel(id, stars: 3, moves: 5, score: 20);
      }
      first.jokers.grant(JokerKind.eraser, JokerSource.ad);
      first.stats.wordsMade(['KAR', 'MASA'], 'tr');
      first.markJokerLessonDone(JokerKind.hint);
      first.endlessIntroSeen = true;
      await tester.pump();

      final again = _services(
        recorder: recorder,
        vault: _vaultIn(recorder.store),
      );
      expect(again.progress.nextLevel, 4);
      expect(again.progress.totalStars, 9);
      expect(again.jokers.stock(JokerKind.eraser), 1);
      expect(again.stats.longestWord, 'MASA');
      expect(again.jokerLessonDone(JokerKind.hint), isTrue);
      expect(again.endlessIntroSeen, isTrue);

      await _pumpApp(tester, services: again);
      expect(_textOf(tester, 'play-level'), 'Devam: Bölüm 4');
    });

    testWidgets('the daily gift is taken once a day, across reloads', (
      tester,
    ) async {
      final recorder = _Recorder();
      var now = DateTime(2026, 12, 9, 10);
      AppServices load() => _services(
        recorder: recorder,
        vault: _vaultIn(recorder.store),
        clock: () => now,
      );

      await _pumpApp(tester, services: load());
      expect(_key('daily-gift'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await _pumpApp(tester, services: load());
      expect(_key('daily-gift'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      now = DateTime(2026, 12, 10, 9);
      final next = load();
      await _pumpApp(tester, services: next);
      expect(_key('daily-gift'), findsOneWidget);
      expect(next.jokers.giftCycleDay, 2);
    });

    testWidgets('a broken save starts over and says so', (tester) async {
      final store = MemoryKeyValueStore({'save.v1': '{"v":1,"progress":'});
      final analytics = DebugAnalytics();
      final services = _services(vault: _vaultIn(store), analytics: analytics);
      expect(services.progress.nextLevel, 1);
      expect(analytics.events.single, contains('save_reset'));
      expect(analytics.events.single, contains('corrupt'));

      await _pumpApp(tester, services: services);
      expect(_textOf(tester, 'play-level'), 'Bölüm 1');
    });

    testWidgets('the progress can be reset; the settings stay', (tester) async {
      final recorder = _Recorder();
      recorder.settings.soundOn = false;
      final services = _services(
        recorder: recorder,
        vault: _vaultIn(recorder.store),
      );
      services.progress.unlockThrough(7);
      services.stats.wordsMade(['KAR'], 'tr');
      await _pumpApp(tester, services: services);
      expect(_textOf(tester, 'play-level'), 'Devam: Bölüm 7');

      await tester.ensureVisible(_key('reset-progress'));
      await tester.tap(_key('reset-progress'));
      await tester.pumpAndSettle();
      await tester.tap(_key('confirm-reset-no'));
      await tester.pumpAndSettle();
      expect(services.progress.nextLevel, 7);

      await tester.tap(_key('reset-progress'));
      await tester.pumpAndSettle();
      await tester.tap(_key('confirm-reset-yes'));
      await tester.pumpAndSettle();
      expect(_textOf(tester, 'play-level'), 'Bölüm 1');
      expect(services.stats.totalWords, 0);

      final again = _services(
        recorder: recorder,
        vault: _vaultIn(recorder.store),
      );
      expect(again.progress.nextLevel, 1);
      expect(again.stats.totalWords, 0);
      expect(recorder.settings.soundOn, isFalse);
    });

    testWidgets('the word language is remembered', (tester) async {
      final recorder = _Recorder();
      await _pumpApp(tester, services: _services(recorder: recorder));
      await tester.tap(find.text(Language.english.name));
      await tester.pump();
      expect(recorder.settings.gameLanguage, 'en');

      await tester.pumpWidget(const SizedBox());
      await _pumpApp(tester, services: _services(recorder: recorder));
      final languages = tester.widget<ChoicePills<Language>>(
        _key('language-choice'),
      );
      expect(languages.selected, Language.english);
    });

    testWidgets('the statistics show the records', (tester) async {
      final services = _services(clock: () => DateTime(2026, 12, 9, 12));
      services.stats
        ..wordsMade(['KAR', 'MASA', 'KALEMLİK'], 'tr')
        ..dayPlayed(services.today - 1)
        ..dayPlayed(services.today);
      await _pumpApp(tester, services: services);
      await tester.ensureVisible(_key('open-stats'));
      await tester.tap(_key('open-stats'));
      await tester.pumpAndSettle();

      expect(_textOf(tester, 'stat-total-words'), '3');
      expect(_textOf(tester, 'stat-longest-word'), 'KALEMLİK');
      expect(_textOf(tester, 'stat-daily-streak'), '2 gün');
      expect(_textOf(tester, 'stat-duel-wins'), '0 galibiyet');
      expect(_key('stat-endless-games'), findsNothing);
      expect(find.textContaining('Sonsuz'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the statistics of a build with the endless mode show its '
        'records too', (tester) async {
      final services = _services(endless: true);
      services.progress.recordDuel(1, DuelResult.win);
      await _pumpApp(tester, services: services);
      await tester.ensureVisible(_key('open-stats'));
      await tester.tap(_key('open-stats'));
      await tester.pumpAndSettle();

      expect(_textOf(tester, 'stat-duel-wins'), '1 galibiyet');
      expect(find.text('Yenilen: 1 / 5'), findsOneWidget);
      expect(_textOf(tester, 'stat-endless-games'), '0');
      expect(_key('stat-endless-best-tr'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a level played to the end counts its words and the day', (
      tester,
    ) async {
      final services = _services(progress: _progressAfter(11));
      final state = await _openLevel(
        tester,
        _level(),
        script: _twoWords,
        services: services,
      );
      await _move(tester, state.view, 0, 2);
      expect(_key('level-won'), findsOneWidget);
      expect(services.stats.totalWords, 1);
      expect(services.stats.streakOn(services.today), 1);
    });
  });

  group('the language of the screens', () {
    Future<void> open(
      WidgetTester tester, {
      String device = 'en',
      AppServices? services,
      LaunchOptions launchOptions = const LaunchOptions(),
    }) async {
      tester.platformDispatcher.localeTestValue = Locale(device);
      tester.platformDispatcher.localesTestValue = [Locale(device)];
      _useScreen(tester);
      await tester.pumpWidget(
        WordrisApp(
          services: services ?? _services(),
          launchOptions: launchOptions,
        ),
      );
      await tester.pump();
    }

    Language wordLanguage(WidgetTester tester) =>
        tester.widget<ChoicePills<Language>>(_key('language-choice')).selected;

    testWidgets('is Turkish on a device set to Turkish', (tester) async {
      await open(tester, device: 'tr');

      expect(texts.language, UiLanguage.turkish);
      expect(_textOf(tester, 'privacy-policy'), 'Gizlilik politikası');
      expect(find.text('Kapışma'), findsOneWidget);
      expect(wordLanguage(tester), Language.turkish);
    });

    for (final device in ['en', 'de', 'ar', 'az']) {
      testWidgets('is English on a device set to "$device", with English '
          'words until the player chooses', (tester) async {
        final recorder = _Recorder();
        await open(
          tester,
          device: device,
          services: _services(recorder: recorder),
        );

        expect(texts.language, UiLanguage.english);
        expect(_textOf(tester, 'privacy-policy'), 'Privacy policy');
        expect(find.text('Face-Off'), findsOneWidget);
        expect(find.text('Kapışma'), findsNothing);
        expect(wordLanguage(tester), Language.english);
        // Nothing is chosen for the player: the choice is still theirs.
        expect(recorder.settings.gameLanguage, isNull);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the word language the player chose stays, whatever the '
        'screens speak', (tester) async {
      final recorder = _Recorder()..settings.gameLanguage = 'tr';
      await open(tester, services: _services(recorder: recorder));

      expect(texts.language, UiLanguage.english);
      expect(wordLanguage(tester), Language.turkish);

      await tester.tap(find.text(Language.english.name));
      await tester.pump();
      expect(recorder.settings.gameLanguage, 'en');
      expect(wordLanguage(tester), Language.english);
      expect(texts.language, UiLanguage.english);
    });

    testWidgets('a link sets it whatever the device is set to', (tester) async {
      await open(
        tester,
        device: 'tr',
        launchOptions: LaunchOptions.fromUri(Uri.parse('/?arayuz=en')),
      );
      expect(texts.language, UiLanguage.english);
      expect(_textOf(tester, 'privacy-policy'), 'Privacy policy');
      // The link speaks of the screens only; `dil` is the word language.
      expect(wordLanguage(tester), Language.english);

      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        launchOptions: LaunchOptions.fromUri(Uri.parse('/?arayuz=tr&dil=en')),
      );
      expect(texts.language, UiLanguage.turkish);
      expect(_textOf(tester, 'privacy-policy'), 'Gizlilik politikası');
      expect(wordLanguage(tester), Language.english);
    });

    testWidgets('follows the device when it changes, or says late what it '
        'is set to, and stays on the screen it was on', (tester) async {
      await open(tester, device: 'tr');
      await tester.ensureVisible(_key('open-stats'));
      await tester.tap(_key('open-stats'));
      await tester.pumpAndSettle();
      expect(find.text('İstatistikler'), findsOneWidget);

      tester.platformDispatcher.localeTestValue = const Locale('en');
      tester.platformDispatcher.localesTestValue = const [Locale('en')];
      await tester.pump();

      expect(texts.language, UiLanguage.english);
      expect(find.text('İstatistikler'), findsNothing);
      expect(find.text('Statistics'), findsOneWidget);

      await tester.tap(find.byTooltip('Back to the home screen'));
      await tester.pumpAndSettle();
      expect(_textOf(tester, 'privacy-policy'), 'Privacy policy');
    });

    testWidgets('a link that sets it is not undone by the device', (
      tester,
    ) async {
      await open(
        tester,
        device: 'tr',
        launchOptions: const LaunchOptions(uiLanguage: UiLanguage.english),
      );
      tester.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
      tester.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
      await tester.pump();

      expect(texts.language, UiLanguage.english);
      expect(_textOf(tester, 'privacy-policy'), 'Privacy policy');
    });

    testWidgets('the first level teaches in English', (tester) async {
      _speak(tester, UiLanguage.english);
      await _pumpApp(tester);
      await tester.tap(_key('play-main'));
      await _pumpFor(tester, 600);
      final view = _levelScreen(tester).view;
      await _move(tester, view, 1, 2);

      expect(tester.takeException(), isNull);
      final note = _textOf(tester, 'note-text');
      expect(note, isNotEmpty);
      expect(note, isNot(matches(RegExp('[çğıöşüÇĞİÖŞÜ]'))));
    });

    testWidgets('the rivals, the statistics and the map speak English', (
      tester,
    ) async {
      _speak(tester, UiLanguage.english);
      await _pumpApp(tester, services: _services(progress: _progressAfter(12)));
      final turkish = RegExp('[çğıöşüÇĞİÖŞÜ]');
      // The names of the word languages are written in their own language.
      Iterable<String> shown() => tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
          .where((text) => !Language.all.any((l) => l.name == text));

      expect(shown().where(turkish.hasMatch), isEmpty);
      for (final key in ['play-duel', 'open-stats', 'open-map']) {
        await tester.ensureVisible(_key(key));
        await tester.tap(_key(key));
        await _pumpFor(tester, 600);
        expect(tester.takeException(), isNull, reason: key);
        expect(shown(), isNotEmpty, reason: key);
        expect(shown().where(turkish.hasMatch), isEmpty, reason: key);
        await tester.tap(_key('leave-game').hitTestable().first);
        await tester.pumpAndSettle();
      }
    });
  });

  group('on a phone', () {
    for (final (language, size) in _phoneScreens) {
      final name = _screenName(language, size);
      final turkish = language == UiLanguage.turkish;

      for (final endless in [false, true]) {
        testWidgets('the home screen ${endless ? 'with the endless mode ' : ''}'
            'fits $name', (tester) async {
          _speak(tester, language);
          await _pumpApp(
            tester,
            services: _services(
              recorder: _Recorder(canVibrate: false),
              endless: endless,
            ),
            size: size,
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          final play = tester.getRect(_key('play-main'));
          expect(play.left, greaterThanOrEqualTo(0));
          expect(play.right, lessThanOrEqualTo(size.width));
          expect(_key('play-endless'), endless ? findsOneWidget : findsNothing);
          for (final key in [
            'play-duel',
            'open-map',
            if (endless) 'play-endless',
            'toggle-sound',
            'open-stats',
            'how-to-play',
            'reset-progress',
            'open-licenses',
          ]) {
            final target = tester.getSize(_key(key));
            expect(target.height, greaterThanOrEqualTo(44), reason: key);
            expect(target.width, greaterThanOrEqualTo(44), reason: key);
          }
        });
      }

      testWidgets('the card that asks before a reset fits $name', (
        tester,
      ) async {
        _speak(tester, language);
        await _pumpApp(tester, size: size);
        await tester.ensureVisible(_key('reset-progress'));
        await tester.tap(_key('reset-progress'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final card = tester.getRect(_key('confirm-reset'));
        expect(card.left, greaterThanOrEqualTo(0));
        expect(card.right, lessThanOrEqualTo(size.width));
        expect(card.top, greaterThanOrEqualTo(0));
        expect(card.bottom, lessThanOrEqualTo(size.height));
        _expectTouchTargets(tester, [
          'confirm-reset-no',
          'confirm-reset-yes',
        ], size);
      });

      testWidgets('the licences fit $name', (tester) async {
        _speak(tester, language);
        LicenseRegistry.addLicense(
          () => Stream.value(
            const LicenseEntryWithLineBreaks([
              'A word list with a long name',
            ], 'You may use these words.'),
          ),
        );
        await _pumpApp(tester, size: size);
        await tester.ensureVisible(_key('open-licenses'));
        await tester.tap(_key('open-licenses'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_key('license-list'), findsOneWidget);
        final row = tester.getRect(
          find
              .descendant(
                of: _key('license-list'),
                matching: find.byType(Pressable),
              )
              .first,
        );
        expect(row.height, greaterThanOrEqualTo(44));
        expect(row.right, lessThanOrEqualTo(size.width));

        await tester.tap(find.text('A word list with a long name').first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('You may use these words.'), findsWidgets);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('You may use these words.'), findsNothing);

        await tester.tap(
          find.byTooltip(
            turkish ? 'Ana ekrana dön' : 'Back to the home screen',
          ),
        );
        await tester.pumpAndSettle();
        expect(_key('play-main'), findsOneWidget);
      });

      testWidgets('the home screen with the privacy options fits $name', (
        tester,
      ) async {
        _speak(tester, language);
        final consent = _FakeConsent(hasPrivacyOptions: true);
        await _pumpApp(
          tester,
          services: _services(adConsent: consent),
          size: size,
        );
        await tester.pump();
        // What ads have to ask is asked on the start screen.
        expect(consent.calls, ['prepare', 'settle']);

        await tester.ensureVisible(_key('privacy-options'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final target = tester.getRect(_key('privacy-options'));
        expect(target.height, greaterThanOrEqualTo(44));
        expect(target.left, greaterThanOrEqualTo(0));
        expect(target.right, lessThanOrEqualTo(size.width));

        await tester.tap(_key('privacy-options'));
        expect(consent.calls.last, 'options');
      });

      testWidgets('the privacy policy is one tap from the home screen and '
          'opens in the browser $name', (tester) async {
        _speak(tester, language);
        final opened = <Uri>[];
        await _pumpApp(
          tester,
          services: _services(
            openLink: (address) async {
              opened.add(address);
              return true;
            },
          ),
          size: size,
        );
        await tester.pump();

        await tester.ensureVisible(_key('privacy-policy'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          _textOf(tester, 'privacy-policy'),
          turkish ? 'Gizlilik politikası' : 'Privacy policy',
        );
        final target = tester.getRect(_key('privacy-policy'));
        expect(target.height, greaterThanOrEqualTo(44));
        expect(target.left, greaterThanOrEqualTo(0));
        expect(target.right, lessThanOrEqualTo(size.width));

        await tester.tap(_key('privacy-policy'));
        await tester.pump();
        expect(opened, [
          Uri.parse(
            'https://lettiko.diagrun.com/privacy/${turkish ? '' : 'en/'}',
          ),
        ]);
        expect(_key('notice'), findsNothing);
      });

      testWidgets('a boss level with obstacles fits $name', (tester) async {
        _speak(tester, language);
        final services = _services(progress: _progressAfter(59));
        await _pumpApp(
          tester,
          services: services,
          launchOptions: const LaunchOptions(level: 60),
          size: size,
        );
        await _pumpFor(tester, 600);
        final state = _levelScreen(tester);

        expect(tester.takeException(), isNull);
        expect(state.game.level.goals, hasLength(2));
        _expectBoardFits(tester, state.view, size);
        _expectTouchTargets(tester, [
          'leave-game',
          'show-rules',
          'restart-level',
          'mixer-button',
        ], size);
        for (final key in ['goal-strip', 'rules-strip']) {
          final strip = tester.getRect(_key(key));
          expect(strip.left, greaterThanOrEqualTo(0), reason: key);
          expect(strip.right, lessThanOrEqualTo(size.width), reason: key);
        }
      });

      testWidgets('the guided first level fits $name', (tester) async {
        _speak(tester, language);
        await _pumpApp(tester, size: size);
        await tester.tap(_key('play-main'));
        await _pumpFor(tester, 600);
        final view = _levelScreen(tester).view;
        expect(tester.takeException(), isNull);
        _expectBoardFits(tester, view, size);

        await _move(tester, view, 1, 2);
        expect(tester.takeException(), isNull);

        // The card leaves the letters on the board and the tray in view.
        final card = tester.getRect(
          find
              .ancestor(of: _key('note-text'), matching: find.byType(Container))
              .first,
        );
        expect(
          card.bottom,
          lessThan(_cellOnScreen(tester, view, const Cell(0, 5)).dy),
        );
        _expectTouchTargets(tester, ['tutorial-continue'], size);
      });

      testWidgets('the win card fits $name', (tester) async {
        _speak(tester, language);
        final state = await _openLevel(
          tester,
          _level(id: 10),
          script: _twoWords,
          services: _services(progress: _progressAfter(9), endless: true),
          size: size,
        );
        await _move(tester, state.view, 0, 2);

        expect(tester.takeException(), isNull);
        expect(_key('endless-unlocked'), findsOneWidget);
        _expectTouchTargets(tester, ['next-level'], size);
        final card = tester.getRect(_key('level-won'));
        expect(card.top, greaterThanOrEqualTo(0));
        expect(card.bottom, lessThanOrEqualTo(size.height));
        _expectTouchTargets(tester, ['replay-level', 'to-map'], size);
      });

      testWidgets('the loss card fits $name', (tester) async {
        _speak(tester, language);
        final state = await _openLevel(
          tester,
          _crowdedLevel(),
          dictionary: Dictionary(const []),
          size: size,
        );
        await _fillBoard(tester, state.view);

        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, ['continue-level', 'retry-level'], size);
        final card = tester.getRect(_key('level-lost'));
        expect(card.top, greaterThanOrEqualTo(0));
        expect(card.bottom, lessThanOrEqualTo(size.height));
      });

      testWidgets('the map fits $name', (tester) async {
        _speak(tester, language);
        final services = _services(progress: _progressAfter(12));
        await _pumpApp(tester, services: services, size: size);
        await tester.tap(_key('open-map'));
        await _pumpFor(tester, 600);

        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, ['leave-game'], size);
        for (final key in ['map-level-13', 'map-level-12']) {
          final stop = tester.getRect(_key(key));
          expect(stop.height, greaterThanOrEqualTo(44), reason: key);
          expect(stop.width, greaterThanOrEqualTo(44), reason: key);
          expect(stop.left, greaterThanOrEqualTo(0), reason: key);
          expect(stop.right, lessThanOrEqualTo(size.width), reason: key);
        }

        await tester.tap(_key('map-level-13'));
        await _pumpFor(tester, 600);
        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, ['start-level'], size);
      });

      testWidgets('a bonus round fits $name', (tester) async {
        _speak(tester, language);
        final state = await _openBonus(tester, size: size);

        expect(tester.takeException(), isNull);
        _expectBoardFits(tester, state.view, size);
        _expectTouchTargets(tester, [
          'leave-game',
          'show-rules',
          'clear-word',
          'submit-word',
          'finish-bonus',
          'mixer-button',
        ], size);

        await tester.tap(_key('finish-bonus'));
        await _pumpFor(tester, 400);
        _expectTouchTargets(tester, ['confirm-finish-yes'], size);
        await tester.tap(_key('confirm-finish-yes'));
        await _pumpFor(tester, 600);
        expect(tester.takeException(), isNull);
        _expectTouchTargets(tester, ['leave-bonus'], size);
      });

      testWidgets('the endless mode fits $name', (tester) async {
        _speak(tester, language);
        final state = await _openEndless(tester, size: size, intro: true);

        expect(tester.takeException(), isNull);
        _expectBoardFits(tester, state.view, size);
        _expectTouchTargets(tester, [
          'leave-game',
          'show-rules',
          'steer-left',
          'drop-now',
          'steer-right',
          'mixer-button',
          'intro-skip',
          'intro-continue',
        ], size);
      });
    }

    testWidgets('the tray letters are at least 44 points apart and in reach', (
      tester,
    ) async {
      final state = await _openLevel(
        tester,
        _level(),
        size: const Size(320, 454),
      );
      final view = state.view;

      final first = _slotOnScreen(tester, view, 0);
      final second = _slotOnScreen(tester, view, 1);
      expect(second.dx - first.dx, greaterThanOrEqualTo(44));
      // A touch 22 points off a letter's centre still picks it.
      await tester.tapAt(_slotOnScreen(tester, view, 2) + const Offset(22, 0));
      await tester.pump();
      expect(view.selectedSlot, 2);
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
          home: EndlessScreen(
            services: _services()..endlessIntroSeen = true,
            language: Language.turkish,
            dictionary: Dictionary(const []),
            seed: 7,
          ),
        ),
      );
      await _pumpFor(tester, 300);
      final back = find.byTooltip('Ana ekrana dön');
      final drop = _key('drop-now');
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
