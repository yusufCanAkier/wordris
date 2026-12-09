import 'package:web/web.dart' as web;

import 'key_value_store.dart';

Future<KeyValueStore> openPlatformKeyValueStore() async => LocalStorageStore();

/// Browser local storage. Private browsing can refuse access; the settings
/// then simply last for the visit.
class LocalStorageStore implements KeyValueStore {
  static const _prefix = 'wordris.';

  final Map<String, String> _fallback = {};

  @override
  String? read(String key) {
    try {
      return web.window.localStorage.getItem('$_prefix$key') ?? _fallback[key];
    } catch (_) {
      return _fallback[key];
    }
  }

  @override
  void write(String key, String value) {
    _fallback[key] = value;
    try {
      web.window.localStorage.setItem('$_prefix$key', value);
    } catch (_) {
      // Kept in memory only.
    }
  }
}
