import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import 'app_name.dart';
import 'feedback/game_feedback.dart';
import 'feedback/key_value_store.dart';
import 'feedback/settings.dart';
import 'l10n/texts.dart';
import 'launch_options.dart';
import 'platform/safe_area.dart';
import 'screens/home_screen.dart';
import 'services/ad_network.dart';
import 'services/app_services.dart';
import 'services/interstitial_ads.dart';
import 'services/network_ads.dart';
import 'services/rewarded_ads.dart';
import 'theme.dart';

class WordrisApp extends StatefulWidget {
  const WordrisApp({
    super.key,
    this.services,
    this.store,
    this.launchOptions,
    this.uiLanguage,
  });

  /// Overridable for tests.
  final AppServices? services;

  /// Where the settings and the save are kept when [services] is not given;
  /// see `openKeyValueStore`. Without one they last until the app is closed.
  final KeyValueStore? store;
  final LaunchOptions? launchOptions;

  /// The language the game speaks in. Without one the link decides
  /// (`arayuz`), then the device: Turkish on a Turkish device, English on
  /// any other.
  final UiLanguage? uiLanguage;

  @override
  State<WordrisApp> createState() => _WordrisAppState();
}

class _WordrisAppState extends State<WordrisApp> with WidgetsBindingObserver {
  late final LaunchOptions _options =
      widget.launchOptions ?? LaunchOptions.fromUri(Uri.base);
  late final AppServices _services = widget.services ?? _deviceServices();
  final _safeArea = createSafeAreaInsets();

  /// The services with the settings and the save kept on the device, and
  /// the ads of the platform: the network's on the iPhone, trial cards in
  /// the browser.
  AppServices _deviceServices() {
    final store = widget.store ?? MemoryKeyValueStore();
    final feedback = GameFeedback(settings: AppSettings(store));
    final vault = SaveVault(read: store.read, write: store.write);
    final network = createAdNetwork();
    if (network == null) {
      return AppServices(
        feedback: feedback,
        ads: FakeRewardedAds(fails: _options.adsFail),
        interstitials: _options.trialInterstitials
            ? const FakeInterstitialAds()
            : null,
        adPacer: _options.interstitialsAtOnce
            ? InterstitialPacer(
                clock: DateTime.now,
                firstAfter: Duration.zero,
                gap: Duration.zero,
              )
            : null,
        vault: vault,
      );
    }
    late final AppServices services;
    final ads = NetworkAds(
      network,
      enabled: () =>
          services.progress.completedLevels >= GameConfig.adsAfterLevel,
      muted: () => !feedback.settings.soundOn,
      onAdClosed: feedback.sound.restore,
    );
    feedback.settings.addListener(ads.soundChanged);
    return services = AppServices(
      feedback: feedback,
      ads: ads,
      interstitials: ads,
      adConsent: ads,
      vault: vault,
    );
  }

  // Saves are written as things change; this catches what is left when the
  // page is hidden or the app goes into the background.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onHide: () => _services.saveNow(),
    onPause: () => _services.saveNow(),
  );

  UiLanguage get _uiLanguage =>
      widget.uiLanguage ??
      _options.uiLanguage ??
      UiLanguage.forLocale(WidgetsBinding.instance.platformDispatcher.locale);

  @override
  void initState() {
    super.initState();
    // Before the services: the first screen is built in this language.
    useUiLanguage(_uiLanguage);
    _lifecycle;
    WidgetsBinding.instance.addObserver(this);
  }

  // The device can say what it is set to after the first frame, and the
  // player can change it while the game is open.
  @override
  void didChangeLocales(List<Locale>? locales) {
    final language = _uiLanguage;
    if (language == texts.language) return;
    useUiLanguage(language);
    // The texts are not an inherited widget, so every screen on the stack
    // is told to build again.
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    setState(() {});
    context.visitChildElements(rebuild);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildWordrisTheme(),
      // The map and the sheets scroll by dragging with a mouse too, for
      // trying the web build on a desktop.
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      builder: (context, child) =>
          SafeAreaInsetsScope(insets: _safeArea, child: child!),
      home: HomeScreen(services: _services, launchOptions: _options),
    );
  }
}
