import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris_core/wordris_core.dart';

/// Checks the font files that ship with the app: a font that lacks a letter
/// of the game shows that letter in a fallback font, or as an empty box.
/// Several well-known rounded fonts have no İ, Ş or Ğ.
void main() {
  // What the screens write in Turkish, beyond the letters on the tiles.
  const text =
      'abcçdefgğhıijklmnoöprsştuüvyzqwx'
      'ABCÇDEFGĞHIİJKLMNOÖPRSŞTUÜVYZQWX'
      '0123456789';

  final fonts = [
    for (final entry in Directory('assets/fonts').listSync())
      if (entry is File && entry.path.endsWith('.ttf')) entry,
  ]..sort((a, b) => a.path.compareTo(b.path));

  test('the three weights of the game\'s font are there', () {
    final names = [for (final font in fonts) font.uri.pathSegments.last];
    expect(names, hasLength(3));
    expect(names, everyElement(startsWith('Nunito-')));
  });

  for (final font in fonts) {
    test('${font.uri.pathSegments.last} has every letter the game shows', () {
      final glyphs = _CharacterMap.read(font.readAsBytesSync());
      final letters = {
        for (final language in Language.all) ...language.alphabet,
        ...text.split(''),
      };
      expect([
        for (final letter in letters)
          if (!glyphs.has(letter.runes.single)) letter,
      ], isEmpty);
    });
  }

  test('the pubspec ships each font file under its family', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final font in fonts) {
      expect(pubspec, contains('- asset: assets/fonts/${_name(font)}'));
    }
    expect(pubspec, contains('- assets/fonts/Nunito-OFL.txt'));
  });

  test('no icon font ships: the game draws its own signs', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('  uses-material-design: false\n'),
    );
    // With the font gone, one of Material's icons would show as an empty
    // box. Signs come from lib/app/kit/glyphs.dart.
    final icon = RegExp(r'\bIcons\.\w|\bIcon\(|\bIconData\b|\bImageIcon\(');
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      expect(
        icon.hasMatch(file.readAsStringSync()),
        isFalse,
        reason: file.path,
      );
    }
  });
}

String _name(File font) => font.uri.pathSegments.last;

/// The table of a TrueType font that says which characters it can draw.
class _CharacterMap {
  _CharacterMap(this._has);

  final bool Function(int codePoint) _has;

  bool has(int codePoint) => _has(codePoint);

  factory _CharacterMap.read(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    final tables = data.getUint16(4);
    int? cmap;
    for (var i = 0; i < tables; i++) {
      final record = 12 + i * 16;
      final tag = String.fromCharCodes(bytes.sublist(record, record + 4));
      if (tag == 'cmap') cmap = data.getUint32(record + 8);
    }
    if (cmap == null) throw const FormatException('no cmap table');

    // Windows Unicode (3, 1) or Unicode (0, x), in the two-byte format.
    final subtables = data.getUint16(cmap + 2);
    for (var i = 0; i < subtables; i++) {
      final record = cmap + 4 + i * 8;
      final platform = data.getUint16(record);
      final encoding = data.getUint16(record + 2);
      final start = cmap + data.getUint32(record + 4);
      final unicode = platform == 0 || (platform == 3 && encoding == 1);
      if (unicode && data.getUint16(start) == 4) {
        return _CharacterMap((code) => _format4(data, start, code));
      }
    }
    throw const FormatException('no two-byte Unicode cmap subtable');
  }

  static bool _format4(ByteData data, int start, int code) {
    final segments = data.getUint16(start + 6) ~/ 2;
    final ends = start + 14;
    final starts = ends + segments * 2 + 2;
    final deltas = starts + segments * 2;
    final offsets = deltas + segments * 2;
    for (var i = 0; i < segments; i++) {
      if (data.getUint16(ends + i * 2) < code) continue;
      final first = data.getUint16(starts + i * 2);
      if (first > code) return false;
      final delta = data.getUint16(deltas + i * 2);
      final offset = data.getUint16(offsets + i * 2);
      if (offset == 0) return (code + delta) & 0xFFFF != 0;
      final glyph = data.getUint16(
        offsets + i * 2 + offset + (code - first) * 2,
      );
      return glyph != 0 && (glyph + delta) & 0xFFFF != 0;
    }
    return false;
  }
}
