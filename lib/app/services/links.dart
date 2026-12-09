import 'package:url_launcher/url_launcher.dart';

/// Where the privacy policy is published. App Review asks for it to be
/// reachable from inside the app (guideline 5.1.1(i)); the same address goes
/// into the store listing.
final Uri privacyPolicyAddress = Uri.parse(
  'https://yusufcanakier.github.io/wordris/privacy/',
);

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
