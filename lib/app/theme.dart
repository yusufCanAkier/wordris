import 'package:material_ui/material_ui.dart';

/// Colours shared by the Flutter screens and the Flame board.
abstract final class WordrisColors {
  static const background = Color(0xFF171A33);
  static const panel = Color(0xFF22264A);
  static const slot = Color(0xFF2B305C);
  static const slotHighlight = Color(0xFF3A4180);
  static const danger = Color(0xFFE5484D);

  static const tile = Color(0xFFFFF1D0);
  static const tileEdge = Color(0xFFD9BF86);
  static const tileText = Color(0xFF2A2D45);

  static const selected = Color(0xFFFFB703);
  static const selectedEdge = Color(0xFFC98A00);
  static const matched = Color(0xFF7AE582);
  static const matchedEdge = Color(0xFF3FA34D);
  static const falling = Color(0xFFBDE0FE);
  static const fallingEdge = Color(0xFF7FB0DC);

  static const stone = Color(0xFF7C819E);
  static const stoneEdge = Color(0xFF545977);
  static const ice = Color(0xFFDDF1FF);
  static const iceEdge = Color(0xFF8FBDE6);
  static const frost = Color(0xFF6FC3FF);
  static const lock = Color(0xFFE9D5FF);
  static const lockEdge = Color(0xFF7E4BC4);
  static const wild = Color(0xFFFF9EC4);
  static const wildEdge = Color(0xFFC95C8C);

  static const bronze = Color(0xFFCD8B52);
  static const silver = Color(0xFFC9CEDB);
  static const gold = Color(0xFFFFC93C);
  static const hard = Color(0xFFFF8A4C);
  static const boss = Color(0xFFE5484D);

  /// The two sides of a duel.
  static const sideFirst = Color(0xFF63C7FF);
  static const sideSecond = Color(0xFFFF8A4C);

  static const accent = Color(0xFFFFB703);
  static const textPrimary = Color(0xFFF4F4FA);
  static const textMuted = Color(0xFF9CA0C4);
}

const wordrisFont = 'Poppins';

ThemeData buildWordrisTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: WordrisColors.accent,
    brightness: Brightness.dark,
    surface: WordrisColors.background,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: WordrisColors.background,
    fontFamily: wordrisFont,
    useMaterial3: true,
  );
}
