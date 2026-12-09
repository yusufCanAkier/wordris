import 'package:flutter/services.dart';
import 'package:wordris_core/wordris_core.dart';

/// Loads the bundled word lists, once per language.
class DictionaryRepository {
  DictionaryRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, Future<Dictionary>> _cache = {};
  final Map<String, Future<Dictionary>> _wideCache = {};

  /// The play layer: all that the levels and the endless mode need.
  Future<Dictionary> load(Language language) => _cache.putIfAbsent(
    language.code,
    () async => Dictionary.fromLines(await _bundle.loadString(_path(language))),
  );

  /// Both layers, for the mode where the player spells the words. The wide
  /// list is several times larger, so it is only fetched when asked for.
  Future<Dictionary> loadWide(Language language) =>
      _wideCache.putIfAbsent(language.code, () async {
        final lists = await Future.wait([
          _bundle.loadString(_path(language)),
          _bundle.loadString(_path(language, layer: '.wide')),
        ]);
        return Dictionary.fromLines(lists[0], wide: lists[1]);
      });

  static String _path(Language language, {String layer = ''}) =>
      'assets/dict/${language.code}$layer.txt';
}
