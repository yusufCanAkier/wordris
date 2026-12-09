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

  /// The code of the word language last chosen, or null before any.
  String? get gameLanguage => _store.read('lang');

  set gameLanguage(String? code) {
    if (code != null) _set('lang', code);
  }

  void _set(String key, String value) {
    if (_store.read(key) == value) return;
    _store.write(key, value);
    notifyListeners();
  }
}
