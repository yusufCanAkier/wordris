import 'package:material_ui/material_ui.dart';

import 'dictionary_repository.dart';
import 'launch_options.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

class WordrisApp extends StatelessWidget {
  const WordrisApp({super.key, this.dictionaries, this.launchOptions});

  /// Overridable for tests.
  final DictionaryRepository? dictionaries;
  final LaunchOptions? launchOptions;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'wordris prototip',
      debugShowCheckedModeBanner: false,
      theme: buildWordrisTheme(),
      home: HomeScreen(
        dictionaries: dictionaries ?? DictionaryRepository(),
        launchOptions: launchOptions ?? LaunchOptions.fromUri(Uri.base),
      ),
    );
  }
}
