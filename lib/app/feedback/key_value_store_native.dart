import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'key_value_store.dart';

Future<KeyValueStore> openPlatformKeyValueStore() => PrefsKeyValueStore.open();

/// The app's preferences (`UserDefaults` on iOS), read once when the app
/// starts. Writes go to memory at once and to the device behind the scenes,
/// in the order they were made.
class PrefsKeyValueStore implements KeyValueStore {
  PrefsKeyValueStore._(this._prefs, this._values);

  static const _prefix = 'wordris.';

  final SharedPreferencesAsync? _prefs;
  final Map<String, String> _values;

  /// Whether what is written reaches the device.
  bool get isPersistent => _prefs != null;

  /// Reads what the device holds. A device that cannot be read gives an
  /// empty store that lasts until the app is closed, so a failure here never
  /// keeps the game from starting.
  static Future<PrefsKeyValueStore> open({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      final prefs = SharedPreferencesAsync();
      final values = await _readAll(prefs).timeout(timeout);
      return PrefsKeyValueStore._(prefs, values);
    } on Object {
      // Nothing is written to the device from here on, so a save that could
      // not be read this time is still there the next time.
      return PrefsKeyValueStore._(null, {});
    }
  }

  static Future<Map<String, String>> _readAll(
    SharedPreferencesAsync prefs,
  ) async {
    final keys = {
      for (final key in await prefs.getKeys())
        if (key.startsWith(_prefix)) key,
    };
    final stored = keys.isEmpty
        ? const <String, Object?>{}
        : await prefs.getAll(allowList: keys);
    return {
      for (final MapEntry(:key, :value) in stored.entries)
        if (value is String) key.substring(_prefix.length): value,
    };
  }

  @override
  String? read(String key) => _values[key];

  @override
  void write(String key, String value) {
    _values[key] = value;
    final prefs = _prefs;
    if (prefs != null) unawaited(_persist(prefs, key, value));
  }

  Future<void> _persist(
    SharedPreferencesAsync prefs,
    String key,
    String value,
  ) async {
    try {
      await prefs.setString('$_prefix$key', value);
    } on Object {
      // Kept in memory only.
    }
  }
}
