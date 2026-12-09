import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:wordris_core/wordris_core.dart';

import 'feedback/game_feedback.dart';
import 'feedback/key_value_store.dart';
import 'feedback/settings.dart';
import 'launch_options.dart';
import 'platform/safe_area.dart';
import 'screens/home_screen.dart';
import 'services/app_services.dart';
import 'services/rewarded_ads.dart';
import 'theme.dart';

class WordrisApp extends StatefulWidget {
  const WordrisApp({super.key, this.services, this.store, this.launchOptions});

  /// Overridable for tests.
  final AppServices? services;

  /// Where the settings and the save are kept when [services] is not given;
  /// see `openKeyValueStore`. Without one they last until the app is closed.
  final KeyValueStore? store;
  final LaunchOptions? launchOptions;

  @override
  State<WordrisApp> createState() => _WordrisAppState();
}

class _WordrisAppState extends State<WordrisApp> {
  late final LaunchOptions _options =
      widget.launchOptions ?? LaunchOptions.fromUri(Uri.base);
  late final AppServices _services = widget.services ?? _deviceServices();
  final _safeArea = createSafeAreaInsets();

  /// The services with the settings and the save kept on the device.
  AppServices _deviceServices() {
    final store = widget.store ?? MemoryKeyValueStore();
    return AppServices(
      feedback: GameFeedback(settings: AppSettings(store)),
      ads: FakeRewardedAds(fails: _options.adsFail),
      vault: SaveVault(read: store.read, write: store.write),
    );
  }

  // Saves are written as things change; this catches what is left when the
  // page is hidden or the app goes into the background.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onHide: () => _services.saveNow(),
    onPause: () => _services.saveNow(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'wordris',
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
