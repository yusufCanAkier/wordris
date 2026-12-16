import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import '../feedback/haptics.dart';
import '../feedback/sound.dart';
import '../game/duel_view.dart';
import '../score_display.dart';
import '../services/app_services.dart';
import '../theme.dart';
import 'play_widgets.dart';

/// One rival of the duel mode as the player meets it.
class Rival {
  const Rival(this.name, this.about);

  final String name;

  /// A line on how it plays.
  final String about;
}

/// The rivals, weakest first; their skills are [GameConfig.duelRivals].
const duelRivals = [
  Rival('Defne', 'Yeni başladı; çoğu kelimeyi gözden kaçırır.'),
  Rival('Kerem', 'Aceleci; gördüğünü alır, arkasına bakmaz.'),
  Rival('Elif', 'Dengeli oynar; arada bir önünü keser.'),
  Rival('Baran', 'Az kelime kaçırır, sana fırsat da pek bırakmaz.'),
  Rival('Nermin Hoca', 'Sözlüğü ezbere bilir; hata affetmez.'),
];

/// The rival with [number], from 1.
Rival rivalNumbered(int number) =>
    duelRivals[(number - 1).clamp(0, duelRivals.length - 1)];

Color duelSideColor(DuelSide side) => switch (side) {
  DuelSide.first => WordrisColors.sideFirst,
  DuelSide.second => WordrisColors.sideSecond,
};

/// Opens the duel mode: the rivals and the game for two. With [rival] or
/// [twoPlayers] that game starts at once.
Future<void> openDuelLobby(
  BuildContext context,
  AppServices services,
  Language language, {
  int? rival,
  bool twoPlayers = false,
  int? seed,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => DuelLobbyScreen(
      services: services,
      language: language,
      startRival: rival,
      startTwoPlayers: twoPlayers,
      seed: seed,
    ),
  ),
);

/// Where a duel is chosen: the rivals in the order they open, and the
/// game two people play on one phone.
class DuelLobbyScreen extends StatefulWidget {
  const DuelLobbyScreen({
    super.key,
    required this.services,
    required this.language,
    this.startRival,
    this.startTwoPlayers = false,
    this.seed,
  });

  final AppServices services;
  final Language language;

  /// The rival to play at once; a link asks for it.
  final int? startRival;

  /// Whether the game for two starts at once.
  final bool startTwoPlayers;

  /// Fixes the letters of a game started at once.
  final int? seed;

  @override
  State<DuelLobbyScreen> createState() => _DuelLobbyScreenState();
}

class _DuelLobbyScreenState extends State<DuelLobbyScreen> {
  /// The entry being opened: a rival's number, or 0 for the game for two.
  int? _opening;

  ProgressStore get _progress => widget.services.progress;

  @override
  void initState() {
    super.initState();
    final rival = widget.startRival;
    if (rival == null && !widget.startTwoPlayers) return;
    if (rival != null) _progress.unlockRivalsThrough(rival);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _open(rival?.clamp(1, duelRivals.length), seed: widget.seed),
    );
  }

  /// Opens a duel against [rival]; null is the game for two.
  Future<void> _open(int? rival, {int? seed}) async {
    if (_opening != null) return;
    setState(() => _opening = rival ?? 0);
    try {
      final dictionary = await widget.services.dictionaries.load(
        widget.language,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DuelScreen(
            services: widget.services,
            language: widget.language,
            dictionary: dictionary,
            rival: rival,
            seed: seed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  void _tapRival(int rival) {
    if (_progress.isRivalOpen(rival)) {
      _open(rival);
      return;
    }
    showNotice(
      context,
      'Bu rakip, ${rivalNumbered(_progress.openRival).name} yenilince açılır.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Listener(
        onPointerDown: (_) => widget.services.feedback.userActed(),
        child: SafeArea(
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
                          'Kapışma',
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
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Tahta da harfler de ortak. Kelimeyi tamamlayan '
                            'harfi kim bırakırsa puanı o alır.',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.35,
                              color: WordrisColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (
                            var rival = 1;
                            rival <= duelRivals.length;
                            rival++
                          )
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _RivalEntry(
                                key: ValueKey('duel-rival-$rival'),
                                number: rival,
                                open: _progress.isRivalOpen(rival),
                                record: _progress.duel(rival),
                                loading: _opening == rival,
                                onTap: () => _tapRival(rival),
                              ),
                            ),
                          const SizedBox(height: 6),
                          _LobbyEntry(
                            key: const ValueKey('duel-two-players'),
                            leading: const Icon(
                              Icons.people_alt_rounded,
                              size: 24,
                              color: WordrisColors.tileText,
                            ),
                            leadingColor: WordrisColors.accent,
                            title: 'İki kişi, aynı telefonda',
                            about:
                                'Telefonu ortaya koyun, sırayla oynayın: '
                                'Mavi Turuncu\'ya karşı.',
                            loading: _opening == 0,
                            trailing: const Icon(
                              Icons.chevron_right_rounded,
                              color: WordrisColors.accent,
                            ),
                            onTap: () => _open(null),
                          ),
                        ],
                      ),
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

class _RivalEntry extends StatelessWidget {
  const _RivalEntry({
    super.key,
    required this.number,
    required this.open,
    required this.record,
    required this.loading,
    required this.onTap,
  });

  final int number;
  final bool open;
  final DuelRecord record;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rival = rivalNumbered(number);
    return _LobbyEntry(
      leading: Text(
        rival.name.characters.first,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          height: 1,
          color: WordrisColors.tileText,
        ),
      ),
      leadingColor: open ? WordrisColors.sideSecond : WordrisColors.stone,
      title: '$number. ${rival.name}',
      about: rival.about,
      dimmed: !open,
      loading: loading,
      trailing: !open
          ? const Icon(Icons.lock_rounded, color: WordrisColors.textMuted)
          : record.wins > 0
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  size: 18,
                  color: WordrisColors.gold,
                ),
                const SizedBox(width: 3),
                Text(
                  '${record.wins}',
                  key: ValueKey('duel-wins-$number'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: WordrisColors.textPrimary,
                  ),
                ),
              ],
            )
          : const Icon(
              Icons.chevron_right_rounded,
              color: WordrisColors.accent,
            ),
      onTap: onTap,
    );
  }
}

/// One line of the lobby: a round badge, a name, a sentence, and what is
/// to be had on the right.
class _LobbyEntry extends StatelessWidget {
  const _LobbyEntry({
    super.key,
    required this.leading,
    required this.leadingColor,
    required this.title,
    required this.about,
    required this.loading,
    required this.trailing,
    required this.onTap,
    this.dimmed = false,
  });

  final Widget leading;
  final Color leadingColor;
  final String title;
  final String about;
  final bool loading;
  final Widget trailing;
  final VoidCallback onTap;

  /// Drawn muted: the entry is still locked.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WordrisColors.panel,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: leadingColor,
                    shape: BoxShape.circle,
                  ),
                  child: loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: WordrisColors.tileText,
                          ),
                        )
                      : leading,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: dimmed
                                ? WordrisColors.textMuted
                                : WordrisColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        about,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.25,
                          color: WordrisColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A duel: the shared board, the two scores above it, and the card that
/// says who won.
class DuelScreen extends StatefulWidget {
  const DuelScreen({
    super.key,
    required this.services,
    required this.language,
    required this.dictionary,
    this.rival,
    this.seed,
    this.game,
    this.skill,
  });

  final AppServices services;
  final Language language;
  final Dictionary dictionary;

  /// The number of the rival the computer plays, from 1; null when two
  /// people play.
  final int? rival;

  /// Fixes the letters of the first game; later games are random.
  final int? seed;

  /// The first game to play instead of a newly dealt one; for tests.
  @visibleForTesting
  final DuelGame? game;

  /// How the rival plays instead of as its number says; for tests.
  @visibleForTesting
  final RivalSkill? skill;

  @override
  State<DuelScreen> createState() => DuelScreenState();
}

class DuelScreenState extends State<DuelScreen> {
  static const _introSeen = 'duel_intro';

  late DuelView view;
  late int? _rival = widget.rival;

  /// Games started on this visit; the sides take turns at moving first.
  int _games = 0;
  bool _booked = false;
  bool _leaving = false;

  /// True when this game's win opened the next rival.
  bool _openedNext = false;

  /// Step of the first-visit walk-through on screen, or null.
  int? _introStep;

  /// When the game started, for the analytics.
  DateTime _startedAt = DateTime.now();

  AppServices get _services => widget.services;
  DuelGame get game => view.duel;

  /// The number of the rival being played; null when two people play.
  int? get rival => _rival;

  List<String> get _introSteps => [
    'Tahta da alttaki üç harf de ortak. Sırayla birer harf seçip bir '
        'sütuna bırakırsınız.',
    'Kelimeyi tamamlayan harfi bırakan puanı alır. Rakibine hazır kelime '
        'bırakma!',
    'Herkesin ${game.turnsPerSide} hamlesi var. Sonunda puanı yüksek olan '
        'kazanır.',
  ];

  @override
  void initState() {
    super.initState();
    if (!_services.hasSeen(_introSeen)) _introStep = 0;
    _start(seed: widget.seed, game: widget.game);
  }

  @override
  void dispose() {
    view.revision.removeListener(_onGameChanged);
    _leaveGame();
    super.dispose();
  }

  void _start({int? seed, DuelGame? game}) {
    final rival = _rival;
    final letters = seed ?? math.Random().nextInt(0x7FFFFFFF);
    final duel =
        game ??
        DuelGame(
          language: widget.language,
          dictionary: widget.dictionary,
          seed: letters,
          starts: _games.isEven ? DuelSide.first : DuelSide.second,
        );
    _games++;
    view = DuelView(
      duel,
      feedback: _services.feedback,
      rival: rival == null
          ? null
          : DuelRival(
              widget.skill ?? rivalSkill(rival),
              seed: rivalSeed(duel.seed, rival),
            ),
    )..revision.addListener(_onGameChanged);
    view.onHold = _introStep != null;
    _booked = false;
    _openedNext = false;
    _startedAt = _services.clock();
    _log('duel_start', {'starts': duel.starts == DuelSide.first});
  }

  void _log(String event, [Map<String, Object?> parameters = const {}]) =>
      _services.logEvent(
        event,
        mode: EventMode.duel,
        language: widget.language,
        parameters: {'rival': _rival ?? 0, ...parameters},
      );

  /// A game left before its end is told to the analytics; it counts for
  /// nothing else.
  void _leaveGame() {
    if (view.finished || _booked) return;
    _log('duel_quit', {
      'turns': game.moves,
      'score': game.scoreOf(DuelSide.first),
      'rival_score': game.scoreOf(DuelSide.second),
    });
  }

  /// How the game ended for the first side.
  DuelResult get _result => switch (game.winner) {
    DuelSide.first => DuelResult.win,
    DuelSide.second => DuelResult.loss,
    null => DuelResult.draw,
  };

  /// Books the result once the last animation of the game has played.
  void _onGameChanged() {
    if (!view.finished || _booked) return;
    _booked = true;
    final rival = _rival;
    final result = _result;
    final feedback = _services.feedback;
    if (rival != null) {
      _openedNext = _services.progress.recordDuel(rival, result);
      _services.bookDuel(game, widget.language, side: view.human);
    } else {
      _services.progress.recordSharedDuel();
      _services.bookDuel(game, widget.language);
    }
    if (rival != null && result == DuelResult.loss) {
      feedback
        ..play(SoundKind.gameOver)
        ..buzz(HapticStrength.heavy);
    } else if (result != DuelResult.draw) {
      feedback
        ..play(SoundKind.streak, step: 3)
        ..buzz(HapticStrength.heavy);
    }
    _log('duel_end', {
      'result': result.name,
      'score': game.scoreOf(DuelSide.first),
      'rival_score': game.scoreOf(DuelSide.second),
      'words': game.wordsOf(DuelSide.first).length,
      'rival_words': game.wordsOf(DuelSide.second).length,
      'turns': game.moves,
      'duration_s': _services.clock().difference(_startedAt).inSeconds,
      if (_openedNext) 'opened': rival! + 1,
    });
  }

  void _nextIntroStep({bool skip = false}) {
    final step = _introStep;
    if (step == null) return;
    setState(() {
      if (skip || step + 1 >= _introSteps.length) {
        _introStep = null;
        _services.markSeen(_introSeen);
        view.onHold = false;
      } else {
        _introStep = step + 1;
      }
    });
  }

  /// Leaves the card of a finished game by one of its buttons: what comes
  /// between two games comes now, unless the game was lost. False when
  /// the screen has gone meanwhile, or the card is being left already.
  Future<bool> _leaveCard(String placement) async {
    if (_leaving) return false;
    if (_rival != null && _result == DuelResult.loss) return true;
    setState(() => _leaving = true);
    await _services.betweenGames(
      context,
      placement: placement,
      mode: EventMode.duel,
      language: widget.language,
    );
    if (!mounted) return false;
    setState(() => _leaving = false);
    return true;
  }

  void _restart({int? rival}) {
    view.revision.removeListener(_onGameChanged);
    _leaveGame();
    setState(() {
      if (rival != null) {
        _rival = rival;
        _games = 0;
      }
      _start();
    });
  }

  Future<void> _again() async {
    if (await _leaveCard('duel_again')) _restart();
  }

  Future<void> _next() async {
    final next = _rival! + 1;
    if (await _leaveCard('duel_next')) _restart(rival: next);
  }

  Future<void> _toLobby() async {
    if (!await _leaveCard('duel_lobby') || !mounted) return;
    await Navigator.of(context).maybePop();
  }

  /// What [side] is called on this screen.
  String _nameOf(DuelSide side) {
    final rival = _rival;
    if (rival == null) return side == DuelSide.first ? 'Mavi' : 'Turuncu';
    return side == view.human ? 'Sen' : rivalNumbered(rival).name;
  }

  String get _turnText {
    if (view.finished || (game.isOver && !view.busy)) return 'Oyun bitti';
    final side = view.turnShown;
    final round = 'Tur ${view.roundShown}/${game.turnsPerSide}';
    if (_rival == null) {
      return '$round · Sıra ${side == DuelSide.first ? 'Mavi\'de' : 'Turuncu\'da'}';
    }
    return side == view.human
        ? '$round · Sıra sende'
        : '$round · ${_nameOf(side)} oynuyor';
  }

  @override
  Widget build(BuildContext context) {
    final introStep = _introStep;
    return PlayFrame(
      game: view,
      feedback: _services.feedback,
      header: (context) => Row(
        children: [
          BackToPrevious(tooltip: _rival == null ? 'Çık' : 'Rakiplere dön'),
          for (final side in DuelSide.values) ...[
            if (side == DuelSide.second) const SizedBox(width: 6),
            Expanded(
              child: _SideScore(
                side: side,
                name: _nameOf(side),
                score: view.shownScore(side),
                turnsLeft: game.turnsLeft(side),
                active: !view.finished && view.turnShown == side,
              ),
            ),
          ],
          IconButton(
            key: const ValueKey('show-rules'),
            tooltip: 'Kurallar',
            onPressed: () => showRulesSheet(
              context,
              game: view,
              title: 'Kapışma · kurallar',
              lines: [
                'Tahta ve alttaki üç harf iki tarafın ortağıdır. Sırası '
                    'gelen bir harf seçer ve bir sütuna bırakır.',
                'Kelimeler soldan sağa ya da yukarıdan aşağıya okunur; en az '
                    '${game.rules.minWordLength} harfli bir kelime oluşunca '
                    'sayılır ve tahtadan kalkar.',
                'Puanı, kelimeyi tamamlayan harfi bırakan alır. Kelime '
                    'kalkınca aşağı inen harflerin kurduğu zincir de onundur.',
                'Tepsideki harfi sen almazsan rakibin alabilir: bıraktığın '
                    'harf kadar bırakmadığın harf de önemlidir.',
                'Her tarafın ${game.turnsPerSide} hamlesi vardır. Hamleler '
                    'bitince puanı yüksek olan kazanır. Tahta dolarsa oyun '
                    'o anda biter.',
                'Bu modda joker ve karıştırma yoktur.',
              ],
            ),
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      strips: (context) => [
        _TurnStrip(
          text: _turnText,
          color: view.finished ? null : duelSideColor(view.turnShown),
        ),
      ],
      overlays: (context) => [
        if (introStep != null)
          NoteCard(
            key: const ValueKey('duel-intro'),
            text: _introSteps[introStep],
            progress: '${introStep + 1} / ${_introSteps.length}',
            actions: [
              TextButton(
                key: const ValueKey('intro-skip'),
                style: TextButton.styleFrom(minimumSize: const Size(56, 48)),
                onPressed: () => _nextIntroStep(skip: true),
                child: const Text('Geç'),
              ),
              const SizedBox(width: 4),
              FilledButton(
                key: const ValueKey('intro-continue'),
                style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                onPressed: _nextIntroStep,
                child: Text(
                  introStep + 1 == _introSteps.length ? 'Başla' : 'Devam',
                ),
              ),
            ],
          )
        else
          FirstMoveHint(
            text: 'Alttan bir harf seç, sonra bir sütuna dokun.',
            visible: !view.hasInteracted && !view.rivalToMove,
          ),
        if (view.finished) _resultCard(),
      ],
    );
  }

  Widget _resultCard() {
    final rival = _rival;
    final winner = game.winner;
    final result = _result;
    final String title;
    if (winner == null) {
      title = 'Berabere!';
    } else if (rival == null) {
      title = '${_nameOf(winner)} kazandı!';
    } else {
      title = result == DuelResult.win
          ? 'Kazandın!'
          : '${_nameOf(winner)} kazandı';
    }
    // The words of the side the card is about: the player's own against
    // the computer, the winner's between two people.
    final told = rival != null ? view.human : (winner ?? DuelSide.first);
    final longest = game.longestWordOf(told);
    final chain = game.bestChainOf(told);
    final hasNext = rival != null && rival < duelRivals.length;
    final offersNext =
        hasNext &&
        result == DuelResult.win &&
        _services.progress.isRivalOpen(rival + 1);
    return ResultCard(
      key: const ValueKey('duel-over'),
      children: [
        ResultTitle(title, key: const ValueKey('duel-result')),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final side in DuelSide.values) ...[
              if (side == DuelSide.second)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    '–',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: WordrisColors.textMuted,
                    ),
                  ),
                ),
              _FinalScore(
                side: side,
                name: _nameOf(side),
                score: game.scoreOf(side),
                won: winner == side,
              ),
            ],
          ],
        ),
        ResultNote(
          [
            if (rival != null)
              '${game.wordsOf(told).length} kelime kurdun'
            else ...[
              if (winner != null) _nameOf(told),
              '${game.wordsOf(told).length} kelime',
            ],
            if (longest != null) 'en uzun: $longest',
            if (chain > 1) 'en iyi zincir: x$chain',
          ].join(' · '),
        ),
        if (_openedNext)
          UnlockNote(
            key: const ValueKey('rival-unlocked'),
            icon: Icons.emoji_events_rounded,
            text: 'Yeni rakip açıldı: ${rivalNumbered(rival! + 1).name}',
          ),
        const SizedBox(height: 6),
        if (offersNext)
          CardButton(
            key: const ValueKey('duel-next'),
            label: 'Sıradaki rakip: ${rivalNumbered(rival + 1).name}',
            onPressed: _leaving ? null : _next,
          ),
        CardButton(
          key: const ValueKey('duel-again'),
          label: rival != null && result == DuelResult.win
              ? 'Tekrar oyna'
              : 'Rövanş',
          primary: !offersNext,
          onPressed: _leaving ? null : _again,
        ),
        CardLink(
          key: const ValueKey('duel-lobby'),
          label: rival == null ? 'Çık' : 'Rakipler',
          onPressed: _leaving ? null : _toLobby,
        ),
      ],
    );
  }
}

/// One side in the header: its name, its score and the turns it has left,
/// framed in its colour while it is to move.
class _SideScore extends StatelessWidget {
  const _SideScore({
    required this.side,
    required this.name,
    required this.score,
    required this.turnsLeft,
    required this.active,
  });

  final DuelSide side;
  final String name;
  final int score;
  final int turnsLeft;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = duelSideColor(side);
    return Container(
      key: ValueKey('duel-side-${side.name}'),
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: active ? WordrisColors.slot : WordrisColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? color : WordrisColors.panel,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    name,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                      color: color,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${shownPoints(score)}',
                    key: ValueKey('duel-score-${side.name}'),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      color: WordrisColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$turnsLeft',
                key: ValueKey('duel-turns-${side.name}'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  color: WordrisColors.textPrimary,
                ),
              ),
              const Text(
                'hamle',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                  color: WordrisColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Whose turn it is, and which round.
class _TurnStrip extends StatelessWidget {
  const _TurnStrip({required this.text, required this.color});

  final String text;

  /// The colour of the side to move; null once the game is over.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('duel-turn'),
      height: 22,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (color != null) ...[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                text,
                key: const ValueKey('duel-turn-text'),
                style: stripStyle.copyWith(
                  fontSize: 13,
                  color: WordrisColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One side's score on the card of a finished game.
class _FinalScore extends StatelessWidget {
  const _FinalScore({
    required this.side,
    required this.name,
    required this.score,
    required this.won,
  });

  final DuelSide side;
  final String name;
  final int score;
  final bool won;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: duelSideColor(side),
          ),
        ),
        Text(
          '${shownPoints(score)}',
          key: ValueKey('duel-final-${side.name}'),
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w700,
            height: 1.1,
            color: won ? WordrisColors.accent : WordrisColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
