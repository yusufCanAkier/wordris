import 'package:material_ui/material_ui.dart';

import 'dictionary_repository.dart';
import 'feedback/game_feedback.dart';
import 'feedback/key_value_store.dart';
import 'feedback/settings.dart';
import 'launch_options.dart';
import 'platform/safe_area.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

class WordrisApp extends StatefulWidget {
  const WordrisApp({
    super.key,
    this.dictionaries,
    this.launchOptions,
    this.feedback,
  });

  /// Overridable for tests.
  final DictionaryRepository? dictionaries;
  final LaunchOptions? launchOptions;
  final GameFeedback? feedback;

  @override
  State<WordrisApp> createState() => _WordrisAppState();
}

class _WordrisAppState extends State<WordrisApp> {
  late final GameFeedback _feedback =
      widget.feedback ??
      GameFeedback(settings: AppSettings(createKeyValueStore()));
  late final DictionaryRepository _dictionaries =
      widget.dictionaries ?? DictionaryRepository();
  final _safeArea = createSafeAreaInsets();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'wordris',
      debugShowCheckedModeBanner: false,
      theme: buildWordrisTheme(),
      builder: (context, child) =>
          SafeAreaInsetsScope(insets: _safeArea, child: child!),
      home: HomeScreen(
        dictionaries: _dictionaries,
        feedback: _feedback,
        launchOptions: widget.launchOptions ?? LaunchOptions.fromUri(Uri.base),
      ),
    );
  }
}
