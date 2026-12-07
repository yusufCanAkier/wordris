import 'package:flutter/services.dart';
import 'package:wordris_core/wordris_core.dart';

/// Loads the bundled word lists, once per language.
class DictionaryRepository {
  DictionaryRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, Future<Dictionary>> _cache = {};

  Future<Dictionary> load(Language language) => _cache.putIfAbsent(
    language.code,
    () async => Dictionary.fromLines(
      await _bundle.loadString('assets/dict/${language.code}.txt'),
    ),
  );
}
