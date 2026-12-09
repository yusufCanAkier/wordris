import 'key_value_store_native.dart'
    if (dart.library.js_interop) 'key_value_store_web.dart';

/// Where small things are kept between visits: the settings, and the save
/// (see `SaveVault`).
///
/// Reads and writes are synchronous so the game never waits for the device.
/// A store that cannot reach the device keeps working from memory.
abstract class KeyValueStore {
  String? read(String key);

  void write(String key, String value);
}

class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore([Map<String, String>? initial]) : _values = {...?initial};

  final Map<String, String> _values;

  @override
  String? read(String key) => _values[key];

  @override
  void write(String key, String value) => _values[key] = value;
}

/// Opens the device's store: `localStorage` in the browser, the app's
/// preferences elsewhere. Never fails; when the device refuses, what is
/// written lasts until the app is closed.
Future<KeyValueStore> openKeyValueStore() => openPlatformKeyValueStore();
