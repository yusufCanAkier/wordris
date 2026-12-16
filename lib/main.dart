import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/feedback/key_value_store.dart';
import 'app/wordris_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerThirdPartyLicenses();
  // The save and the settings are read before the first screen is built.
  runApp(WordrisApp(store: await openKeyValueStore()));
}

/// Makes the notices of the bundled font and word list sources show up on the
/// licence page next to the package licences.
void registerThirdPartyLicenses() {
  const notices = {
    'Poppins (font)': 'assets/fonts/OFL.txt',
    'Nunito (font)': 'assets/fonts/Nunito-OFL.txt',
    'SCOWL (English word list)': 'third_party/dict/SCOWL-Copyright.txt',
    'Zemberek-NLP (Turkish word list)':
        'third_party/dict/zemberek-nlp-LICENSE.txt',
  };
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(key: name, value: asset) in notices.entries) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(asset));
    }
    yield const LicenseEntryWithLineBreaks([
      'ENABLE (English word list)',
    ], 'The ENABLE word list is in the public domain.');
  });
}
