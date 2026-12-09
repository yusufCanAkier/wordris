import 'package:material_ui/material_ui.dart';

/// What has to be asked before ads may be shown, and the player's way back
/// to those choices.
abstract class AdConsent {
  /// Finds out, without showing anything, what has to be asked. Does
  /// nothing while ads are not on yet.
  Future<void> prepare();

  /// Asks what is still to be asked, to be called at a quiet moment: on the
  /// start screen, between two games. Completes with true when it put
  /// something on screen.
  Future<bool> settle(BuildContext context);

  /// True where the player must be able to change the choices later; the
  /// start screen then has a button for [showPrivacyOptions].
  bool get hasPrivacyOptions;

  /// Tells when [hasPrivacyOptions] has changed.
  Listenable get changes;

  Future<void> showPrivacyOptions();
}

/// Nothing to ask: the browser, where the ads are trial cards.
class NoAdConsent implements AdConsent {
  NoAdConsent();

  @override
  Future<void> prepare() async {}

  @override
  Future<bool> settle(BuildContext context) async => false;

  @override
  bool get hasPrivacyOptions => false;

  @override
  final Listenable changes = Listenable.merge(const []);

  @override
  Future<void> showPrivacyOptions() async {}
}
