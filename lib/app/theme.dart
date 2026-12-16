import 'package:material_ui/material_ui.dart';

/// The colours of the game, shared by the Flutter screens and the Flame
/// board: a light ground, white cards, and two colours that stand for the
/// two sides of a duel and are on every screen.
abstract final class WordrisColors {
  static const ground = Color(0xFFF6F1E6);
  static const card = Color(0xFFFFFFFF);
  static const cardEdge = Color(0xFFE4DAC7);
  static const well = Color(0xFFEFE8DA);
  static const wellLit = Color(0xFFD9E0F7);

  static const ink = Color(0xFF22264A);
  static const inkMuted = Color(0xFF666A88);

  /// What lies over the screen behind a card that asks for an answer.
  static const scrim = Color(0x8C22264A);

  static const disc = Color(0xFF2E3A8C);
  static const discEdge = Color(0xFF1D2663);
  static const onDisc = Color(0xFFFFFFFF);

  static const coral = Color(0xFFF0624D);
  static const coralEdge = Color(0xFFC0402D);
  static const matched = Color(0xFF1FAE6E);
  static const matchedEdge = Color(0xFF14804F);
  static const falling = Color(0xFF4C9BE8);
  static const fallingEdge = Color(0xFF2C70B8);

  static const stone = Color(0xFFA9ADBD);
  static const stoneEdge = Color(0xFF787D92);
  static const ice = Color(0xFFD3EBFB);
  static const iceEdge = Color(0xFF7FB4E2);
  static const frost = Color(0xFF4FAEF2);
  static const lock = Color(0xFFE7D9FB);
  static const lockEdge = Color(0xFF7E4BC4);
  static const wild = Color(0xFFFFA3C7);
  static const wildEdge = Color(0xFFC2457E);

  /// The jokers on a white card: the wild letter's colour, dark enough to
  /// read, and what lies under it.
  static const joker = wildEdge;
  static const jokerWash = Color(0xFFFFE6F0);

  static const bronze = Color(0xFFB9763C);
  static const silver = Color(0xFF8E96AD);
  static const gold = Color(0xFFF2A100);
  static const hard = Color(0xFFE2702A);
  static const boss = Color(0xFFD93A3F);
  static const danger = Color(0xFFD93A3F);

  /// The two sides of a duel.
  static const sideFirst = disc;
  static const sideSecond = coral;
}

const wordrisFont = 'Nunito';

ThemeData buildWordrisTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: WordrisColors.disc,
    surface: WordrisColors.ground,
    primary: WordrisColors.disc,
    onSurface: WordrisColors.ink,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: WordrisColors.ground,
    fontFamily: wordrisFont,
    useMaterial3: true,
    splashFactory: NoSplash.splashFactory,
  );
}
