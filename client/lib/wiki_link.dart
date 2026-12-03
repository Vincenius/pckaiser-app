import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart';

/// The rules wiki (`wiki/` in this repository).
const String _wikiUrl = 'https://wiki.pckaiser.com';

/// Address of a wiki page in the UI language; German lives at the root.
Uri wikiPage([String page = '']) => Uri.parse(
  '$_wikiUrl${appLocale.value == 'de' ? '' : '/en'}/'
  '${page.isEmpty ? '' : '$page/'}',
);

Future<void> openWiki([String page = '']) =>
    launchUrl(wikiPage(page), mode: LaunchMode.externalApplication);

/// Help button that opens the wiki page explaining what is on screen.
class WikiButton extends StatelessWidget {
  const WikiButton(this.page, {super.key});

  final String page;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.help_outline, size: 20),
    tooltip: tr('wikiRules'),
    visualDensity: VisualDensity.compact,
    onPressed: () => openWiki(page),
  );
}
