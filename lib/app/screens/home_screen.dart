import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../build_info.dart';
import '../dictionary_repository.dart';
import '../launch_options.dart';
import '../mechanic.dart';
import '../theme.dart';
import 'game_screen.dart';

/// Start screen: choose the word language and one of the three mechanics.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.dictionaries,
    this.launchOptions = const LaunchOptions(),
  });

  final DictionaryRepository dictionaries;
  final LaunchOptions launchOptions;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Language _language = widget.launchOptions.language ?? Language.turkish;
  Mechanic? _opening;

  @override
  void initState() {
    super.initState();
    final mechanic = widget.launchOptions.mechanic;
    if (mechanic != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _open(mechanic, seed: widget.launchOptions.seed),
      );
    }
  }

  Future<void> _open(Mechanic mechanic, {int? seed}) async {
    if (_opening != null) return;
    setState(() => _opening = mechanic);
    final language = _language;
    try {
      final dictionary = await widget.dictionaries.load(language);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(
            mechanic: mechanic,
            language: language,
            dictionary: dictionary,
            seed: seed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
              children: [
                const Text(
                  'wordris',
                  style: TextStyle(
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    color: WordrisColors.accent,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Prototip · üç mekaniği dene, birini seç',
                  style: TextStyle(
                    fontSize: 15,
                    color: WordrisColors.textMuted,
                  ),
                ),
                const SizedBox(height: 22),
                const _SectionLabel('KELİME DİLİ'),
                const SizedBox(height: 8),
                SegmentedButton<Language>(
                  segments: [
                    for (final language in Language.all)
                      ButtonSegment(
                        value: language,
                        label: Text(language.name),
                      ),
                  ],
                  selected: {_language},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) =>
                      setState(() => _language = selection.single),
                ),
                const SizedBox(height: 22),
                const _SectionLabel('MEKANİK'),
                const SizedBox(height: 8),
                for (final mechanic in Mechanic.values) ...[
                  _MechanicCard(
                    mechanic: mechanic,
                    loading: _opening == mechanic,
                    onTap: () => _open(mechanic),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                const Text(
                  'Üçünde de en az 3 harfli kelimeler geçerli. Kelimeler '
                  'soldan sağa ya da yukarıdan aşağıya okunur.',
                  style: TextStyle(
                    fontSize: 13,
                    color: WordrisColors.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Sürüm: $buildLabel',
                        style: TextStyle(
                          fontSize: 12,
                          color: WordrisColors.textMuted,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => showLicensePage(
                        context: context,
                        applicationName: 'wordris prototip',
                      ),
                      child: const Text('Sözlük ve lisanslar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
        color: WordrisColors.textMuted,
      ),
    );
  }
}

class _MechanicCard extends StatelessWidget {
  const _MechanicCard({
    required this.mechanic,
    required this.loading,
    required this.onTap,
  });

  final Mechanic mechanic;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WordrisColors.panel,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('mechanic-${mechanic.code}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: WordrisColors.tile,
                  borderRadius: BorderRadius.circular(12),
                  border: const Border(
                    bottom: BorderSide(color: WordrisColors.tileEdge, width: 4),
                  ),
                ),
                child: Text(
                  mechanic.badge,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: WordrisColors.tileText,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mechanic.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: WordrisColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      mechanic.summary,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: WordrisColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (loading)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else
                const Icon(
                  Icons.play_arrow_rounded,
                  color: WordrisColors.accent,
                  size: 30,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
