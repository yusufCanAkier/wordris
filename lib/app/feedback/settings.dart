import 'package:flutter/foundation.dart';

import 'key_value_store.dart';

/// The player's few preferences, remembered between visits.
class AppSettings extends ChangeNotifier {
  AppSettings(this._store);

  final KeyValueStore _store;

  bool get soundOn => _store.read('sound') != 'off';

  set soundOn(bool value) => _set('sound', value ? 'on' : 'off');

  bool get hapticsOn => _store.read('haptics') != 'off';

  set hapticsOn(bool value) => _set('haptics', value ? 'on' : 'off');

  /// True once the player has finished or skipped the tutorial.
  bool get tutorialSeen => _store.read('tutorial') == 'seen';

  set tutorialSeen(bool value) => _set('tutorial', value ? 'seen' : 'new');

  void _set(String key, String value) {
    if (_store.read(key) == value) return;
    _store.write(key, value);
    notifyListeners();
  }
}
