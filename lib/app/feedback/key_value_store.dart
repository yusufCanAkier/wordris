import 'key_value_store_memory.dart'
    if (dart.library.js_interop) 'key_value_store_web.dart';

/// Where small things are kept between visits: the settings, and the save
/// (see `SaveVault`).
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

KeyValueStore createKeyValueStore() => createPlatformKeyValueStore();
