import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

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
  const WordrisApp({super.key, this.services, this.launchOptions});

  /// Overridable for tests.
  final AppServices? services;
  final LaunchOptions? launchOptions;

  @override
  State<WordrisApp> createState() => _WordrisAppState();
}

class _WordrisAppState extends State<WordrisApp> {
  late final LaunchOptions _options =
      widget.launchOptions ?? LaunchOptions.fromUri(Uri.base);
  late final AppServices _services =
      widget.services ??
      AppServices(
        feedback: GameFeedback(settings: AppSettings(createKeyValueStore())),
        ads: FakeRewardedAds(fails: _options.adsFail),
      );
  final _safeArea = createSafeAreaInsets();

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
