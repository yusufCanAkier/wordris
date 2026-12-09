import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'ad_consent.dart';
import 'ad_network.dart';
import 'interstitial_ads.dart';
import 'rewarded_ads.dart';

/// The ads of an [AdNetwork]: asks what has to be asked first, keeps one ad
/// of each kind loaded, and shows them.
///
/// Nothing is asked or loaded before [enabled] says the ads are on. Never
/// throws: an ad that cannot be had is a missing ad, not an error.
class NetworkAds extends ChangeNotifier
    implements RewardedAds, InterstitialAds, AdConsent {
  NetworkAds(
    this._network, {
    required this.enabled,
    required this.muted,
    DateTime Function()? clock,
    this.onAdClosed,
    this.loadWait = const Duration(seconds: 5),
    this.keepFor = const Duration(minutes: 50),
    this.retryAfter = const Duration(seconds: 30),
  }) : _clock = clock ?? DateTime.now;

  /// A player who has not allowed tracking gets ads that are not chosen by
  /// what is known of them. Turning this off leaves that choice to the
  /// network, which then goes by the consent form alone.
  static const nonPersonalisedWithoutTracking = true;

  /// How often the wait between two tries to load an ad doubles.
  static const _slowestRetry = 4;

  final AdNetwork _network;

  /// Whether the ads are on: nothing is asked or loaded before.
  final bool Function() enabled;

  /// Whether the player has turned the game's sound off.
  final bool Function() muted;
  final DateTime Function() _clock;

  /// Called when a full-screen ad has gone, whatever became of it: the ad
  /// had the phone's sound to itself meanwhile.
  final void Function()? onAdClosed;

  /// How long a player who asked for an ad waits for one to load.
  final Duration loadWait;

  /// How long a loaded ad is kept. The network lets them lapse after an
  /// hour.
  final Duration keepFor;

  /// How long after a failed load the next one is tried; twice as long
  /// after every further failure.
  final Duration retryAfter;

  final _slots = {for (final kind in AdKind.values) kind: _Slot()};

  Future<void>? _preparing;
  Future<void>? _starting;
  bool _checked = false;
  bool _formDue = false;
  bool _trackingDue = false;
  bool _started = false;
  bool _personalised = false;
  bool _privacyOptions = false;
  bool _onScreen = false;
  bool _disposed = false;

  // ---- What has to be asked first -------------------------------------------

  @override
  Listenable get changes => this;

  @override
  bool get hasPrivacyOptions => _privacyOptions;

  @override
  Future<void> prepare() =>
      _preparing ??= _prepare().whenComplete(() => _preparing = null);

  Future<void> _prepare() async {
    if (_started || _checked || !enabled()) return;
    try {
      await _network.refreshConsent();
      _formDue = await _network.consentFormDue();
      _trackingDue = await _network.tracking() == TrackingChoice.notAsked;
      _checked = true;
      await _notePrivacyOptions();
      if (!_formDue && !_trackingDue) await _start();
    } on Object {
      // Tried again at the next quiet moment.
      _checked = false;
    }
  }

  @override
  Future<bool> settle(BuildContext context) async {
    if (_started || _onScreen || !enabled()) return false;
    if (!_checked || _preparing != null) {
      unawaited(prepare());
      return false;
    }
    _onScreen = true;
    try {
      await _ask(context);
    } finally {
      _onScreen = false;
    }
    return true;
  }

  /// Shows the consent form where one is due, then the phone's tracking
  /// question after a word on what it is about, and starts the ads when
  /// they may be started.
  Future<void> _ask(BuildContext context) async {
    try {
      if (_formDue) {
        await _network.showConsentForm();
        _formDue = false;
        await _notePrivacyOptions();
      }
      if (_trackingDue && context.mounted) {
        await showTrackingExplainer(context);
        await _network.askTracking();
        _trackingDue = false;
      }
      await _start();
    } on Object {
      _checked = false;
    }
  }

  Future<void> _notePrivacyOptions() async {
    final due = await _network.privacyOptionsDue();
    if (due == _privacyOptions || _disposed) return;
    _privacyOptions = due;
    notifyListeners();
  }

  Future<void> _start() =>
      _starting ??= _startOnce().whenComplete(() => _starting = null);

  Future<void> _startOnce() async {
    if (_started) return;
    if (!await _network.canRequestAds()) {
      // An answer is still missing; asked for again at the next quiet
      // moment.
      _checked = false;
      return;
    }
    await _network.start();
    await _network.setMuted(muted());
    _personalised =
        !nonPersonalisedWithoutTracking ||
        await _network.tracking() == TrackingChoice.allowed;
    if (_disposed) return;
    _started = true;
    for (final kind in AdKind.values) {
      unawaited(_load(kind));
    }
  }

  @override
  Future<void> showPrivacyOptions() async {
    if (_onScreen) return;
    _onScreen = true;
    try {
      await _network.showPrivacyOptions();
      await _notePrivacyOptions();
      // The answer may have been the one that was missing.
      if (!_started && enabled()) await _start();
    } on Object {
      // The form could not be shown; the button is still there.
    } finally {
      _onScreen = false;
    }
  }

  /// To be called when the player has turned the game's sound on or off:
  /// the ads follow.
  void soundChanged() {
    if (!_started) return;
    unawaited(_network.setMuted(muted()).catchError((Object _) {}));
  }

  // ---- Loading ---------------------------------------------------------------

  bool _lapsed(_Slot slot) =>
      _clock().difference(slot.loadedAt!).abs() > keepFor;

  Future<void> _load(AdKind kind) {
    final slot = _slots[kind]!;
    if (!_started || _disposed) return Future.value();
    if (slot.ad != null && !_lapsed(slot)) return Future.value();
    return slot.loading ??= _loadInto(
      kind,
      slot,
    ).whenComplete(() => slot.loading = null);
  }

  Future<void> _loadInto(AdKind kind, _Slot slot) async {
    slot.retry?.cancel();
    slot.retry = null;
    _drop(slot);
    LoadedAd? ad;
    try {
      ad = await _network.load(kind, personalised: _personalised);
    } on Object {
      ad = null;
    }
    if (_disposed) {
      ad?.dispose();
      return;
    }
    if (ad == null) {
      final wait = retryAfter * (1 << slot.failures);
      if (slot.failures < _slowestRetry) slot.failures++;
      slot.retry = Timer(wait, () => unawaited(_load(kind)));
      return;
    }
    slot
      ..ad = ad
      ..loadedAt = _clock()
      ..failures = 0;
    notifyListeners();
  }

  void _drop(_Slot slot) {
    final ad = slot.ad;
    if (ad == null) return;
    slot.ad = null;
    try {
      ad.dispose();
    } on Object {
      // Nothing left to do with it.
    }
  }

  /// Hands out the loaded ad, which is then no longer kept.
  LoadedAd? _take(AdKind kind) {
    final slot = _slots[kind]!;
    final ad = slot.ad;
    if (ad == null) return null;
    if (_lapsed(slot)) {
      _drop(slot);
      notifyListeners();
      return null;
    }
    slot.ad = null;
    notifyListeners();
    return ad;
  }

  Future<AdOutcome> _present(LoadedAd ad, AdKind kind) async {
    AdOutcome outcome;
    try {
      outcome = await ad.show();
    } on Object {
      outcome = AdOutcome.failed;
    }
    try {
      ad.dispose();
    } on Object {
      // Nothing left to do with it.
    }
    onAdClosed?.call();
    unawaited(_load(kind));
    return outcome;
  }

  // ---- Rewarded ads ------------------------------------------------------------

  @override
  Listenable get readiness => this;

  @override
  bool get isReady {
    final slot = _slots[AdKind.rewarded]!;
    return slot.ad != null && !_lapsed(slot);
  }

  @override
  Future<AdResult> show(
    BuildContext context, {
    required String placement,
  }) async {
    if (_onScreen || !enabled()) return AdResult.failed;
    _onScreen = true;
    try {
      final ad = _take(AdKind.rewarded) ?? await _loadOnRequest(context);
      if (ad == null) return AdResult.failed;
      return switch (await _present(ad, AdKind.rewarded)) {
        AdOutcome.rewarded => AdResult.rewarded,
        AdOutcome.closed => AdResult.dismissed,
        AdOutcome.failed => AdResult.failed,
      };
    } finally {
      _onScreen = false;
    }
  }

  /// The player asked for an ad and none is loaded: one more try, for no
  /// longer than [loadWait], with a notice on screen meanwhile. What has to
  /// be asked first is asked now.
  Future<LoadedAd?> _loadOnRequest(BuildContext context) async {
    if (!_started) {
      if (!_checked) {
        await _whileLoading(context, prepare());
      }
      if (!_started && _checked && context.mounted) await _ask(context);
      if (!_started) return null;
    }
    if (context.mounted) {
      await _whileLoading(context, _load(AdKind.rewarded));
    }
    return _take(AdKind.rewarded);
  }

  /// Waits for [work], though not for longer than [loadWait], with the
  /// "loading" notice on screen.
  Future<void> _whileLoading(BuildContext context, Future<void> work) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final notice = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _LoadingNotice(),
    );
    unawaited(navigator.push(notice));
    try {
      await work.timeout(loadWait, onTimeout: () {});
    } finally {
      if (notice.isActive) navigator.removeRoute(notice);
    }
  }

  // ---- Ads between games -------------------------------------------------------

  @override
  Future<InterstitialResult> showIfReady(BuildContext context) async {
    if (!enabled()) return InterstitialResult.off;
    if (_onScreen || !_started) return InterstitialResult.notReady;
    final ad = _take(AdKind.interstitial);
    if (ad == null) {
      unawaited(_load(AdKind.interstitial));
      return InterstitialResult.notReady;
    }
    _onScreen = true;
    try {
      return await _present(ad, AdKind.interstitial) == AdOutcome.failed
          ? InterstitialResult.notReady
          : InterstitialResult.shown;
    } finally {
      _onScreen = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final slot in _slots.values) {
      slot.retry?.cancel();
      _drop(slot);
    }
    super.dispose();
  }
}

class _Slot {
  LoadedAd? ad;
  DateTime? loadedAt;
  Future<void>? loading;
  Timer? retry;
  int failures = 0;
}

/// Says that an ad is being fetched, while a player who asked for one
/// waits.
class _LoadingNotice extends StatelessWidget {
  const _LoadingNotice();

  @override
  Widget build(BuildContext context) {
    return const PopScope(
      canPop: false,
      child: Dialog(
        key: ValueKey('ad-loading'),
        backgroundColor: WordrisColors.panel,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 22, 24, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Reklam yükleniyor…',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: WordrisColors.textPrimary,
                ),
              ),
              SizedBox(height: 18),
              LinearProgressIndicator(
                minHeight: 6,
                borderRadius: BorderRadius.all(Radius.circular(3)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A word on the question the phone is about to ask, shown before it.
///
/// It has one button and no way around it: the phone's question is the
/// place to say no, and Apple does not allow a screen of the app's own to
/// stand in for it.
Future<void> showTrackingExplainer(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (context) => PopScope(
    canPop: false,
    child: AlertDialog(
      key: const ValueKey('tracking-explainer'),
      backgroundColor: WordrisColors.panel,
      title: const Text('Reklamlar hakkında'),
      content: const SingleChildScrollView(
        child: Text(
          'Bu oyun ücretsiz; masrafını reklamlar karşılıyor.\n\n'
          'Birazdan iPhone, bu uygulamanın seni başka şirketlerin uygulama '
          've sitelerinde izlemesine izin verip vermediğini soracak. İzin '
          'verirsen ilgini çekebilecek reklamlar görürsün. Vermezsen '
          'reklam sayısı değişmez; yalnızca sana göre seçilmezler.\n\n'
          'Oyunun hiçbir özelliği bu seçime bağlı değil. Kararını sonradan '
          'iPhone ayarlarından değiştirebilirsin.',
          style: TextStyle(height: 1.35),
        ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('tracking-explainer-continue'),
          style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Devam'),
        ),
      ],
    ),
  ),
);
