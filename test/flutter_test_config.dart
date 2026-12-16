import 'dart:async';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:wordris/app/l10n/texts.dart';

/// Runs around every test file of this folder.
///
/// The tests read the screens in Turkish. The test device says it is set to
/// English, which would make the app speak English, so every test starts on
/// a Turkish device. A test of the English texts changes this itself.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.localeTestValue = const Locale('tr', 'TR');
    binding.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
    useUiLanguage(UiLanguage.turkish);
  });
  await testMain();
}
