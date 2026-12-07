/// Identifies the build the player is looking at, so feedback can name it.
/// CI passes the commit with `--dart-define=WORDRIS_BUILD=<sha>`.
const buildLabel = String.fromEnvironment(
  'WORDRIS_BUILD',
  defaultValue: 'yerel',
);
