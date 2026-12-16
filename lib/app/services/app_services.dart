import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../dictionary_repository.dart';
import '../features.dart';
import '../feedback/game_feedback.dart';
import 'ad_consent.dart';
import 'analytics.dart';
import 'interstitial_ads.dart';
import 'level_repository.dart';
import 'links.dart';
import 'rewarded_ads.dart';

/// Everything the screens share: the word lists, the levels, the player's
/// save, and the things that stand in for services still to come.
///
/// With a [SaveVault] the save is read from it at the start and written
/// back after every change; without one (the tests) it lasts as long as
/// the services do.
class AppServices {
  AppServices({
    required this.feedback,
    DictionaryRepository? dictionaries,
    LevelRepository? levels,
    MemoryProgressStore? progress,
    RewardedAds? ads,
    InterstitialAds? interstitials,
    AdConsent? adConsent,
    InterstitialPacer? adPacer,
    Analytics? analytics,
    JokerInventory? jokers,
    PlayerStats? stats,
    DateTime Function()? clock,
    this.openLink = openInBrowser,
    this.vault,
    this.endlessEnabled = Features.endless,
  }) : dictionaries = dictionaries ?? DictionaryRepository(),
       levels = levels ?? LevelRepository(),
       ads = ads ?? FakeRewardedAds(),
       interstitials = interstitials ?? const NoInterstitialAds(),
       adConsent = adConsent ?? NoAdConsent(),
       analytics = analytics ?? DebugAnalytics(),
       clock = clock ?? DateTime.now {
    this.adPacer = adPacer ?? InterstitialPacer(clock: this.clock);
    final vault = this.vault;
    if (vault != null) {
      final load = vault.load(today: () => today);
      _save = load.game;
      if (load.problem case final problem?) {
        this.analytics.log('save_reset', {
          'reason': problem.name,
          'backup': load.fromBackup,
        });
      }
    } else {
      _save = SaveGame(
        progress: progress ?? MemoryProgressStore(today: () => today),
        jokers: jokers ?? JokerInventory(),
        stats: stats ?? PlayerStats(),
        createdDay: today,
      );
    }
    _save.onChange = _saveSoon;
  }

  final GameFeedback feedback;
  final DictionaryRepository dictionaries;
  final LevelRepository levels;
  final RewardedAds ads;

  /// The ads that come between two games; [adPacer] says when.
  final InterstitialAds interstitials;
  late final InterstitialPacer adPacer;

  /// What the player has to be asked before ads may be shown.
  final AdConsent adConsent;

  /// Where the events go. Nothing leaves the device yet.
  final Analytics analytics;

  /// Opens a web page outside the game.
  final LinkOpener openLink;

  /// Where the save is kept on the device; null keeps it in memory.
  final SaveVault? vault;

  /// Whether this build has the endless mode ([Features.endless]). Without
  /// it nothing on screen leads to the mode or speaks of it.
  final bool endlessEnabled;

  late SaveGame _save;
  bool _saveDue = false;

  /// Which levels are open, the best results, the daily ad count.
  MemoryProgressStore get progress => _save.progress;

  /// The player's jokers and the counters that earn more.
  JokerInventory get jokers => _save.jokers;

  /// Words made, the longest word, the days played in a row.
  PlayerStats get stats => _save.stats;

  /// What time it is; the daily gift and the daily limits go by its day.
  final DateTime Function() clock;

  /// The number of today's calendar day.
  int get today => calendarDay(clock());

  void _saveSoon() {
    if (vault == null || _saveDue) return;
    _saveDue = true;
    scheduleMicrotask(saveNow);
  }

  /// Writes the save now, e.g. as the app goes into the background.
  void saveNow() {
    _saveDue = false;
    vault?.store(_save);
  }

  /// Forgets all progress, jokers and records; the settings stay.
  void resetProgress() {
    _save.onChange = null;
    _save = SaveGame.fresh(today: () => today)..onChange = _saveSoon;
    _saveDue = false;
    vault?.reset(_save);
    _booked = Expando();
    _gamesEnded = Expando();
  }

  // ---- Lessons -------------------------------------------------------------

  /// True once the lesson or walk-through [step] has been shown.
  bool hasSeen(String step) => _save.tutorialSeen.contains(step);

  void markSeen(String step) {
    if (_save.tutorialSeen.add(step)) _saveSoon();
  }

  /// True once the joker lesson of [kind] has been played through.
  bool jokerLessonDone(JokerKind kind) => hasSeen('joker_${kind.name}');

  void markJokerLessonDone(JokerKind kind) => markSeen('joker_${kind.name}');

  /// True once the endless mode's first-visit walk-through has been shown.
  bool get endlessIntroSeen => hasSeen('endless_intro');

  set endlessIntroSeen(bool value) {
    if (value) markSeen('endless_intro');
  }

  // ---- Records -------------------------------------------------------------

  Expando<int> _booked = Expando();
  Expando<bool> _gamesEnded = Expando();

  /// Adds the words of [game] made since it was last booked to the
  /// player's records. With [finished], also books today as a day played
  /// (and, for the endless mode, a game played: once a game).
  void bookPlay(GameSession game, Language language, {bool finished = false}) {
    final words = game.words;
    final from = _booked[game] ?? 0;
    if (words.length > from) {
      _booked[game] = words.length;
      stats.wordsMade(
        words.skip(from),
        language.code,
        isHidden: game.dictionary.isHidden,
      );
    }
    stats.chainMade(game.bestChain);
    if (!finished) return;
    stats.dayPlayed(today);
    if (game is RealtimeGame && _gamesEnded[game] != true) {
      _gamesEnded[game] = true;
      stats.endlessGameEnded();
    }
  }

  /// Books a duel that has ended: today as a day played and, with [side],
  /// the words and the chains of that side, which the player of the
  /// device made. A duel two people shared books no words. Once a game.
  void bookDuel(DuelGame game, Language language, {DuelSide? side}) {
    if (_gamesEnded[game] == true) return;
    _gamesEnded[game] = true;
    if (side != null) {
      stats
        ..wordsMade(
          game.wordsOf(side),
          language.code,
          isHidden: game.dictionary.isHidden,
        )
        ..chainMade(game.bestChainOf(side));
    }
    stats.dayPlayed(today);
  }

  // ---- Events and ads ------------------------------------------------------

  /// Logs [event] with the parameters every event carries: the mode (`map`,
  /// `bonus`, `endless` or `duel`) and the word language.
  void logEvent(
    String event, {
    required String mode,
    required Language language,
    Map<String, Object?> parameters = const {},
  }) => analytics.log(event, {
    'mode': mode,
    'lang': language.code,
    ...parameters,
  });

  /// Shows a rewarded ad for [placement] (`mixer`, `continue` or `joker`),
  /// counts it towards the day's limit when it was watched, and logs how it
  /// ended.
  Future<AdResult> showRewardedAd(
    BuildContext context, {
    required String placement,
    required String mode,
    required Language language,
  }) async {
    final result = await ads.show(context, placement: placement);
    if (result == AdResult.rewarded) progress.countRewardedAd();
    // An ad the player sat through, or part of, puts off the next one that
    // comes unasked.
    if (result != AdResult.failed) adPacer.adShown();
    logEvent(
      'rewarded_ad',
      mode: mode,
      language: language,
      parameters: {'placement': placement, 'result': result.name},
    );
    return result;
  }

  /// To be called when the player leaves a finished game: the quiet moment
  /// between two games. Asks what has to be asked before ads can be shown,
  /// if that is still open; otherwise shows an ad when one is due and
  /// loaded. [placement] says which button was left by.
  Future<void> betweenGames(
    BuildContext context, {
    required String placement,
    required String mode,
    required Language language,
  }) async {
    if (await adConsent.settle(context)) return;
    if (!context.mounted) return;
    if (!adPacer.allows(completedLevels: progress.completedLevels)) return;
    final result = await interstitials.showIfReady(context);
    if (result == InterstitialResult.off) return;
    if (result == InterstitialResult.shown) adPacer.adShown();
    logEvent(
      'interstitial_ad',
      mode: mode,
      language: language,
      parameters: {'placement': placement, 'result': result.name},
    );
  }
}

/// The mode code of the events for a screen's game.
abstract final class EventMode {
  static const map = 'map';
  static const bonus = 'bonus';
  static const endless = 'endless';
  static const duel = 'duel';
}

/// How much of [board] is filled, in percent, for the events.
int fillPercent(Board board) =>
    100 * board.tileCount ~/ (board.width * board.height);
