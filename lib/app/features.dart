/// What a build of the game ships with.
abstract final class Features {
  /// The endless mode: letters fall by themselves and speed up. Left out
  /// of the builds that go to the store; its code and the records players
  /// set in it stay. `--dart-define=WORDRIS_ENDLESS=true` builds it in
  /// again.
  static const endless = bool.fromEnvironment('WORDRIS_ENDLESS');
}
