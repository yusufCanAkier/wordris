import 'package:url_launcher/url_launcher.dart';

import '../l10n/texts.dart';

/// Where the privacy policy is published. App Review asks for it to be
/// reachable from inside the app (guideline 5.1.1(i)); the same address goes
/// into the store listing. The site is served from its own domain
/// (`web/CNAME`), so the address a reviewer sees carries the store name.
final Uri privacyPolicyAddress = Uri.parse(
  'https://lettiko.diagrun.com/privacy/',
);

/// The same policy in the language the game speaks: the Turkish page is the
/// one above, the English one lies under it (`web/privacy/en/`).
Uri privacyPolicyFor(UiLanguage language) => switch (language) {
  UiLanguage.turkish => privacyPolicyAddress,
  UiLanguage.english => privacyPolicyAddress.resolve('en/'),
};

/// Opens a web page outside the game; false when it could not be opened.
typedef LinkOpener = Future<bool> Function(Uri address);

/// Opens [address] in the device's browser (a new tab on the web), so the
/// player leaves the game knowingly and comes back to it as it was.
Future<bool> openInBrowser(Uri address) async {
  try {
    return await launchUrl(address, mode: LaunchMode.externalApplication);
  } on Exception {
    return false;
  }
}
