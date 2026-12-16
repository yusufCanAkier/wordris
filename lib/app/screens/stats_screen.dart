import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../score_display.dart';
import '../services/app_services.dart';
import '../theme.dart';
import 'play_widgets.dart';

Future<void> openStats(BuildContext context, AppServices services) =>
    Navigator.of(context)
        .push(gameRoute<void>((_) => StatsScreen(services: services)));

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
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: WordrisColors.ink,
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
                            icon: Glyph.words,
                            label: 'Toplam kelime',
                            value: '${stats.totalWords}',
                          ),
                          _Stat(
                            id: 'daily-streak',
                            icon: Glyph.fire,
                            label: 'Günlük seri',
                            value: '${stats.streakOn(services.today)} gün',
                            detail: 'En iyi: ${stats.bestStreak} gün',
                          ),
                        ],
                      ),
                      _Stat(
                        id: 'longest-word',
                        icon: Glyph.ruler,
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
                            icon: Glyph.flag,
                            label: 'Biten bölüm',
                            value: '${progress.completedLevels}',
                          ),
                          _Stat(
                            id: 'stars',
                            icon: Glyph.star,
                            label: 'Toplam yıldız',
                            value: '${progress.totalStars}',
                          ),
                        ],
                      ),
                      _Row(
                        children: [
                          _Stat(
                            id: 'best-chain',
                            icon: Glyph.bolt,
                            label: 'En uzun zincir',
                            value: '${stats.bestChain}',
                          ),
                          _Stat(
                            id: 'duel-wins',
                            icon: Glyph.trophy,
                            label: 'Kapışma',
                            value: '${progress.duelWins} galibiyet',
                            detail:
                                'Yenilen: $beatenRivals / '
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
                                icon: Glyph.endless,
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
                              icon: Glyph.restart,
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
                          color: WordrisColors.inkMuted,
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
                          color: WordrisColors.inkMuted,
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
  final Glyph icon;
  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      decoration: cardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GameIcon(icon, size: 17, color: WordrisColors.coral),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: WordrisColors.inkMuted,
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
                fontSize: 25,
                fontWeight: FontWeight.w900,
                color: WordrisColors.disc,
              ),
            ),
          ),
          if (detail case final detail?)
            Text(
              detail,
              style: const TextStyle(
                fontSize: 12,
                color: WordrisColors.inkMuted,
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
              style: const TextStyle(fontSize: 13, color: WordrisColors.ink),
            ),
          ),
          Expanded(
            child: ProgressBar(
              value: share,
              height: 12,
              color: WordrisColors.disc,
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
                color: WordrisColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
