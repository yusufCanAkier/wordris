import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../build_info.dart';
import '../dictionary_repository.dart';
import '../feedback/game_feedback.dart';
import '../game_mode.dart';
import '../launch_options.dart';
import '../theme.dart';
import 'game_screen.dart';

/// Start screen: one big way into the main mode, the two side modes beneath
/// it, and the few settings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.dictionaries,
    required this.feedback,
    this.launchOptions = const LaunchOptions(),
  });

  final DictionaryRepository dictionaries;
  final GameFeedback feedback;
  final LaunchOptions launchOptions;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Language _language = widget.launchOptions.language ?? Language.turkish;
  GameMode? _opening;

  @override
  void initState() {
    super.initState();
    widget.feedback.settings.addListener(_onSettingsChanged);
    final options = widget.launchOptions;
    final mode = options.mode;
    if (mode != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _open(mode, seed: options.seed, tutorial: options.tutorial),
      );
    }
  }

  @override
  void dispose() {
    widget.feedback.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() => setState(() {});

  /// Opens [mode]. The main mode starts with the tutorial until the player
  /// has been through it; [tutorial] overrides that.
  Future<void> _open(GameMode mode, {int? seed, bool? tutorial}) async {
    if (_opening != null) return;
    setState(() => _opening = mode);
    final language = _language;
    final feedback = widget.feedback;
    try {
      final dictionary = await widget.dictionaries.load(language);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(
            mode: mode,
            language: language,
            dictionary: dictionary,
            feedback: feedback,
            seed: seed,
            tutorial:
                mode == GameMode.main &&
                (tutorial ?? !feedback.settings.tutorialSeen),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feedback = widget.feedback;
    final settings = feedback.settings;
    final canVibrate = feedback.haptics.isAvailable;
    return Scaffold(
      body: Listener(
        onPointerDown: (_) => feedback.userActed(),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'wordris',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 46,
                        fontWeight: FontWeight.w700,
                        color: WordrisColors.accent,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Harfleri düşür, kelimeleri patlat',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: WordrisColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _PlayButton(
                      loading: _opening == GameMode.main,
                      onTap: () => _open(GameMode.main),
                    ),
                    const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _SideEntry(
                              key: const ValueKey('play-endless'),
                              icon: Icons.all_inclusive_rounded,
                              title: 'Sonsuz mod',
                              summary: 'Harfler düşer, hız artar',
                              loading: _opening == GameMode.endless,
                              onTap: () => _open(GameMode.endless),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SideEntry(
                              key: const ValueKey('play-bonus'),
                              icon: Icons.star_rounded,
                              title: 'Bonus',
                              summary: 'Kelimeyi sen seç',
                              loading: _opening == GameMode.bonus,
                              onTap: () => _open(GameMode.bonus),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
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
                      style: const ButtonStyle(
                        minimumSize: WidgetStatePropertyAll(Size(0, 48)),
                      ),
                      onSelectionChanged: (selection) =>
                          setState(() => _language = selection.single),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _Toggle(
                            key: const ValueKey('toggle-sound'),
                            icon: settings.soundOn
                                ? Icons.volume_up_rounded
                                : Icons.volume_off_rounded,
                            label: 'Ses',
                            value: settings.soundOn,
                            onChanged: (value) => settings.soundOn = value,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _Toggle(
                            key: const ValueKey('toggle-haptics'),
                            icon: Icons.vibration_rounded,
                            label: 'Titreşim',
                            value: canVibrate && settings.hapticsOn,
                            onChanged: canVibrate
                                ? (value) => settings.hapticsOn = value
                                : null,
                          ),
                        ),
                      ],
                    ),
                    if (!canVibrate) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Bu tarayıcı titreşimi desteklemiyor.',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 12,
                          color: WordrisColors.textMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      child: TextButton.icon(
                        key: const ValueKey('how-to-play'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () => _open(GameMode.main, tutorial: true),
                        icon: const Icon(Icons.school_rounded),
                        label: const Text('Nasıl oynanır?'),
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Sürüm: $buildLabel',
                          style: TextStyle(
                            fontSize: 12,
                            color: WordrisColors.textMuted,
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () => showLicensePage(
                            context: context,
                            applicationName: 'wordris',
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

/// The way into the main mode; the largest thing on the screen.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WordrisColors.accent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('play-main'),
        onTap: onTap,
        child: SizedBox(
          height: 84,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: WordrisColors.tileText,
                  ),
                )
              else
                const Icon(
                  Icons.play_arrow_rounded,
                  size: 44,
                  color: WordrisColors.tileText,
                ),
              const SizedBox(width: 6),
              const Text(
                'Oyna',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: WordrisColors.tileText,
                ),
              ),
              const SizedBox(width: 14),
            ],
          ),
        ),
      ),
    );
  }
}

/// A smaller entry for one of the side modes.
class _SideEntry extends StatelessWidget {
  const _SideEntry({
    super.key,
    required this.icon,
    required this.title,
    required this.summary,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String summary;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WordrisColors.panel,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (loading)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  else
                    Icon(icon, size: 22, color: WordrisColors.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: WordrisColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                summary,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.25,
                  color: WordrisColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A labelled on/off switch as one large touch target. Disabled when
/// [onChanged] is null.
class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final color = !enabled
        ? WordrisColors.textMuted.withValues(alpha: 0.5)
        : (value ? WordrisColors.textPrimary : WordrisColors.textMuted);
    return Semantics(
      toggled: value,
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: WordrisColors.panel,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? () => onChanged!(!value) : null,
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                  Text(
                    value ? 'Açık' : 'Kapalı',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: value && enabled ? WordrisColors.matched : color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
