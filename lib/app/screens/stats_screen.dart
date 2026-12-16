import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../score_display.dart';
import '../services/app_services.dart';
import '../theme.dart';
import 'play_widgets.dart';

Future<void> openStats(BuildContext context, AppServices services) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StatsScreen(services: services)),
    );

/// The player's own records, kept on the device.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final stats = services.stats;
    final progress = services.progress;
    final longest = stats.longestWord;
    final longestLanguage = Language.byCode(stats.longestWordLanguage ?? '');
    final lengths = [
      for (var length = 3; length <= PlayerStats.longestCountedLength; length++)
        (length, stats.wordsOfLength(length)),
    ];
    var beatenRivals = 0;
    for (var rival = 1; rival <= GameConfig.duelRivals.length; rival++) {
      if (progress.duel(rival).wins > 0) beatenRivals++;
    }
    final most = lengths.fold(
      1,
      (top, entry) => entry.$2 > top ? entry.$2 : top,
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                const SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      BackToPrevious(tooltip: 'Ana ekrana dön'),
                      Text(
                        'İstatistikler',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: WordrisColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    children: [
                      _Row(
                        children: [
                          _Stat(
                            id: 'total-words',
                            icon: Icons.text_fields_rounded,
                            label: 'Toplam kelime',
                            value: '${stats.totalWords}',
                          ),
                          _Stat(
                            id: 'daily-streak',
                            icon: Icons.local_fire_department_rounded,
                            label: 'Günlük seri',
                            value: '${stats.streakOn(services.today)} gün',
                            detail: 'En iyi: ${stats.bestStreak} gün',
                          ),
                        ],
                      ),
                      _Stat(
                        id: 'longest-word',
                        icon: Icons.straighten_rounded,
                        label: 'En uzun kelime',
                        value: longest ?? '—',
                        detail: longest == null
                            ? 'Henüz kelime yok'
                            : '${longest.runes.length} harf'
                                  '${longestLanguage == null ? '' : ' · ${longestLanguage.name}'}',
                      ),
                      _Row(
                        children: [
                          _Stat(
                            id: 'levels-done',
                            icon: Icons.flag_rounded,
                            label: 'Biten bölüm',
                            value: '${progress.completedLevels}',
                          ),
                          _Stat(
                            id: 'stars',
                            icon: Icons.star_rounded,
                            label: 'Toplam yıldız',
                            value: '${progress.totalStars}',
                          ),
                        ],
                      ),
                      _Row(
                        children: [
                          _Stat(
                            id: 'best-chain',
                            icon: Icons.bolt_rounded,
                            label: 'En uzun zincir',
                            value: '${stats.bestChain}',
                          ),
                          _Stat(
                            id: 'duel-wins',
                            icon: Icons.emoji_events_rounded,
                            label: 'Kapışma galibiyeti',
                            value: '${progress.duelWins}',
                            detail:
                                'Yenilen rakip: $beatenRivals / '
                                '${GameConfig.duelRivals.length}',
                          ),
                        ],
                      ),
                      if (services.endlessEnabled) ...[
                        _Row(
                          children: [
                            for (final language in Language.all)
                              _Stat(
                                id: 'endless-best-${language.code}',
                                icon: Icons.all_inclusive_rounded,
                                label: 'Sonsuz · ${language.name}',
                                value:
                                    '${shownPoints(progress.endlessBest(language.code)?.score ?? 0)}',
                                detail: switch (progress.endlessBest(
                                  language.code,
                                )) {
                                  final best? => 'Kademe ${best.stage}',
                                  null => 'Henüz oynanmadı',
                                },
                              ),
                          ],
                        ),
                        _Row(
                          children: [
                            _Stat(
                              id: 'endless-games',
                              icon: Icons.replay_rounded,
                              label: 'Sonsuz oyun',
                              value: '${stats.endlessGames}',
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Text(
                        'KELİME UZUNLUKLARI',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          color: WordrisColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final (length, count) in lengths)
                        _LengthBar(
                          label: length == PlayerStats.longestCountedLength
                              ? '$length+'
                              : '$length',
                          count: count,
                          share: count / most,
                        ),
                      const SizedBox(height: 14),
                      const Text(
                        'Bu kayıtlar yalnızca bu cihazda tutulur; hiçbir yere '
                        'gönderilmez.',
                        style: TextStyle(
                          fontSize: 12,
                          color: WordrisColors.textMuted,
                        ),
                      ),
                    ],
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

class _Row extends StatelessWidget {
  const _Row({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) const SizedBox(width: 10),
          Expanded(child: children[index]),
        ],
      ],
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.id,
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
  });

  final String id;
  final IconData icon;
  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: WordrisColors.panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: WordrisColors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: WordrisColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: ValueKey('stat-$id'),
              maxLines: 1,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: WordrisColors.textPrimary,
              ),
            ),
          ),
          if (detail case final detail?)
            Text(
              detail,
              style: const TextStyle(
                fontSize: 12,
                color: WordrisColors.textMuted,
              ),
            ),
        ],
      ),
    );
  }
}

class _LengthBar extends StatelessWidget {
  const _LengthBar({
    required this.label,
    required this.count,
    required this.share,
  });

  final String label;
  final int count;
  final double share;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              '$label harf',
              style: const TextStyle(
                fontSize: 13,
                color: WordrisColors.textPrimary,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: share,
                minHeight: 10,
                backgroundColor: WordrisColors.slot,
                color: WordrisColors.matched,
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '$count',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: WordrisColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
