import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/strings.dart';

/// The rules wiki (`wiki/` in this repository).
const String _wikiUrl = 'https://wiki.pckaiser.com';

/// A wiki page, optionally one section of it. Section ids are the
/// headings' slugs and differ per language, so each topic names both.
@immutable
class WikiTopic {
  const WikiTopic(this.page, {this.de, this.en});

  final String page;

  /// Heading slug on the German page (e.g. `steuern`), null = page top.
  final String? de;

  /// Heading slug on the English page (e.g. `taxes`).
  final String? en;

  String? get anchor => appLocale.value == 'de' ? de : en;
}

/// The sections the UI links to (design handover 2026-12-04: one "?" per
/// group, at the end of a heading or value). Slugs follow the headings in
/// `wiki/src/content/docs` — rename a heading there, update it here.
abstract final class WikiTopics {
  static const taxes = WikiTopic('economy', de: 'steuern', en: 'taxes');
  static const market = WikiTopic('economy', de: 'markt', en: 'market');
  static const buildCost = WikiTopic(
    'moves',
    de: 'was-ein-gebäude-kostet',
    en: 'what-buildings-cost',
  );
  static const marriage = WikiTopic('dynasty', de: 'heirat', en: 'marriage');
  static const espionage = WikiTopic('espionage');
  static const assassination = WikiTopic(
    'espionage',
    de: 'attentat',
    en: 'assassination',
  );
  static const troops = WikiTopic('troops');
  static const electors = WikiTopic(
    'emperor',
    de: 'kurfürsten',
    en: 'electors',
  );
  static const famine = WikiTopic('food', de: 'hunger', en: 'famine');
  static const popularity = WikiTopic('popularity');
  static const economy = WikiTopic('economy');
  static const warRounds = WikiTopic('war', de: 'runden', en: 'rounds');
  static const warBetweenPeople = WikiTopic(
    'war',
    de: 'krieg-zwischen-zwei-menschen',
    en: 'war-between-two-people',
  );

  /// The changelog section of one release (heading `## 1.0.0` on
  /// `versions.mdx`, slug `100` in both languages).
  static WikiTopic release(String version) {
    final slug = version.replaceAll('.', '');
    return WikiTopic('versions', de: slug, en: slug);
  }
}

/// Address of a wiki page (and section) in the UI language; German lives
/// at the root.
Uri wikiPage([String page = '', String? anchor]) {
  final uri = Uri.parse(
    '$_wikiUrl${appLocale.value == 'de' ? '' : '/en'}/'
    '${page.isEmpty ? '' : '$page/'}',
  );
  return anchor == null ? uri : uri.replace(fragment: anchor);
}

/// Opens the wiki in an in-app browser where the platform has one (so the
/// player returns with one tap), else in the default browser.
Future<void> openWiki([String page = '', String? anchor]) async {
  final url = wikiPage(page, anchor);
  if (await supportsLaunchMode(LaunchMode.inAppBrowserView)) {
    if (await launchUrl(url, mode: LaunchMode.inAppBrowserView)) return;
  }
  await launchUrl(url, mode: LaunchMode.externalApplication);
}

/// Help button that opens the wiki page (or section) explaining what is on
/// screen: an 18 pt "?" in a 48 pt touch target, in the muted text color.
class WikiButton extends StatelessWidget {
  const WikiButton(this.page, {super.key}) : topic = null;

  /// A button for one section ([WikiTopics]).
  WikiButton.topic(WikiTopic this.topic, {super.key}) : page = topic.page;

  final String page;
  final WikiTopic? topic;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(
      Icons.help_outline,
      size: 18,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    tooltip: tr('wikiRules'),
    onPressed: () => openWiki(page, topic?.anchor),
  );
}
