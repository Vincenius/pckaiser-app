import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart' show appLocale;

/// The rules wiki (`wiki/` in this repository). The app links it from one
/// place only: the About screen, reached from the main menu.
const String _wikiUrl = 'https://wiki.pckaiser.com';

/// Address of a wiki page in the UI language; German lives at the root.
Uri wikiPage([String page = '']) => Uri.parse(
  '$_wikiUrl${appLocale.value == 'de' ? '' : '/en'}/'
  '${page.isEmpty ? '' : '$page/'}',
);

/// Opens the wiki in an in-app browser where the platform has one (so the
/// player returns with one tap), else in the default browser.
Future<void> openWiki() async {
  final url = wikiPage();
  if (await supportsLaunchMode(LaunchMode.inAppBrowserView)) {
    if (await launchUrl(url, mode: LaunchMode.inAppBrowserView)) return;
  }
  await launchUrl(url, mode: LaunchMode.externalApplication);
}
