import 'package:material_ui/material_ui.dart';

/// The look under trial: a light ground, round letter discs and Nunito.
///
/// Only the board (the Flame canvas) and the home screen wear it; every
/// other screen still uses `WordrisColors` and Poppins from `theme.dart`.
/// Once the look is approved it replaces that file.
abstract final class LightColors {
  static const ground = Color(0xFFF6F1E6);
  static const card = Color(0xFFFFFFFF);
  static const cardEdge = Color(0xFFE4DAC7);
  static const well = Color(0xFFEFE8DA);
  static const wellLit = Color(0xFFD9E0F7);

  static const ink = Color(0xFF22264A);
  static const inkMuted = Color(0xFF666A88);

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
  static const wildEdge = Color(0xFFC95C8C);

  static const danger = Color(0xFFD93A3F);
}

const lightFont = 'Nunito';

ThemeData buildLightTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: LightColors.disc,
    surface: LightColors.ground,
    primary: LightColors.disc,
    onSurface: LightColors.ink,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: LightColors.ground,
    fontFamily: lightFont,
    useMaterial3: true,
  );
}
