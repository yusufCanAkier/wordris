import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import '../theme.dart';
import 'play_widgets.dart';

Future<void> openLicenses(BuildContext context) =>
    Navigator.of(context).push(gameRoute<void>((_) => const LicensesScreen()));

/// The licences of the word lists, the typeface and the packages the game
/// is built with, by name; a tap opens the text.
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  /// The licence texts of each package, in the order they were registered.
  late final Future<Map<String, List<String>>> _licenses = _load();

  static Future<Map<String, List<String>>> _load() async {
    final texts = <String, List<String>>{};
    await for (final entry in LicenseRegistry.licenses) {
      final text = entry.paragraphs.map((p) => p.text).join('\n\n');
      for (final package in entry.packages) {
        texts.putIfAbsent(package, () => []).add(text);
      }
    }
    return texts;
  }

  void _show(String package, List<String> texts) {
    showGameSheet<void>(
      context,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                package,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              for (final text in texts) ...[
                const SizedBox(height: 12),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: WordrisColors.inkMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      BackToPrevious(tooltip: texts.backToHome),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            texts.licensesTitle,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: WordrisColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder(
                    future: _licenses,
                    builder: (context, snapshot) {
                      final licenses = snapshot.data;
                      if (licenses == null) {
                        return const Center(child: Spinner());
                      }
                      final packages = licenses.keys.toList();
                      return ListView.builder(
                        key: const ValueKey('license-list'),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        itemCount: packages.length,
                        itemBuilder: (context, index) {
                          final package = packages[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Pressable(
                              onTap: () => _show(package, licenses[package]!),
                              builder: (context, pressed) => Container(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                decoration: cardDecoration(
                                  radius: 24,
                                  color: pressed
                                      ? WordrisColors.well
                                      : WordrisColors.card,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        package,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: WordrisColors.ink,
                                        ),
                                      ),
                                    ),
                                    const GameIcon(
                                      Glyph.chevronRight,
                                      size: 20,
                                      color: WordrisColors.inkMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
