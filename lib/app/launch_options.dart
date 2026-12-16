import 'package:wordris_core/wordris_core.dart';

import 'game_mode.dart';
import 'l10n/texts.dart';

/// Options read from the page address, so a link can open a given place
/// directly or try a later level. What a link opens or fills in is kept in
/// the save like anything else:
///
/// `?mod=ana|sonsuz|bonus|harita|kapisma` what to open,
/// `&dil=tr|en` the word language,
/// `&arayuz=tr|en` the language the game speaks in, whatever the device is
/// set to,
/// `&bolum=12` opens that level (and everything before it),
/// `&ilerleme=23` counts the first 23 levels as done, with sample stars,
/// `&bonus=2` which bonus round `mod=bonus` opens,
/// `&rakip=3` the rival `mod=kapisma` plays against at once (and opens
/// the rivals before it); `&rakip=iki` starts a duel for two players,
/// `&tohum=123` the letter sequence of the endless mode or of the duel,
/// `&reklam=yok` makes the trial ads fail to load,
/// `&gecis=dene` shows a trial card where an ad comes between two games;
/// `&gecis=hemen` does so without the waits before and between such ads,
/// `&joker=2` starts with that many of every joker (0 to 3).
class LaunchOptions {
  const LaunchOptions({
    this.mode,
    this.language,
    this.uiLanguage,
    this.seed,
    this.level,
    this.completed,
    this.bonus,
    this.rival,
    this.twoPlayers = false,
    this.adsFail = false,
    this.trialInterstitials = false,
    this.interstitialsAtOnce = false,
    this.jokers,
  });

  factory LaunchOptions.fromUri(Uri uri) {
    final parameters = uri.queryParameters;
    int? positive(String name) {
      final value = int.tryParse(parameters[name] ?? '');
      return value != null && value > 0 ? value : null;
    }

    return LaunchOptions(
      mode: GameMode.byCode(parameters['mod']),
      language: Language.byCode(parameters['dil'] ?? ''),
      uiLanguage: UiLanguage.byCode(parameters['arayuz']),
      seed: int.tryParse(parameters['tohum'] ?? ''),
      // `ogretici=1` opened the tutorial of the first prototype; the first
      // level is that now.
      level: positive('bolum') ?? (parameters['ogretici'] == '1' ? 1 : null),
      completed: positive('ilerleme'),
      bonus: positive('bonus'),
      rival: positive('rakip'),
      twoPlayers: parameters['rakip'] == 'iki',
      adsFail: parameters['reklam'] == 'yok',
      trialInterstitials:
          parameters['gecis'] == 'dene' || parameters['gecis'] == 'hemen',
      interstitialsAtOnce: parameters['gecis'] == 'hemen',
      jokers: int.tryParse(parameters['joker'] ?? ''),
    );
  }

  final GameMode? mode;

  /// The language of the words on the board.
  final Language? language;

  /// The language of the texts, when the link sets it; the device decides
  /// otherwise.
  final UiLanguage? uiLanguage;
  final int? seed;

  /// The level to open.
  final int? level;

  /// Levels to count as completed.
  final int? completed;
  final int? bonus;

  /// The rival to play a duel against at once.
  final int? rival;

  /// Whether a duel for two players starts at once.
  final bool twoPlayers;
  final bool adsFail;

  /// Whether trial cards stand in for the ads between two games.
  final bool trialInterstitials;

  /// Whether those come without waiting for the app to have been open a
  /// while, or for the last ad to be a while ago.
  final bool interstitialsAtOnce;

  /// How many of every joker to start with.
  final int? jokers;
}
