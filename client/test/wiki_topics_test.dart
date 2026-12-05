import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/app_version.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/wiki_link.dart';

/// Heading slug as Starlight builds section ids (github-slugger):
/// lower case, punctuation dropped, spaces to hyphens, umlauts kept.
String _slug(String heading) => heading
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), '')
    .trim()
    .replaceAll(RegExp(r'\s'), '-');

Set<String> _anchors(String file) => {
  for (final line in File(file).readAsLinesSync())
    if (RegExp(r'^#{2,3} ').hasMatch(line))
      _slug(line.replaceFirst(RegExp(r'^#+ '), '')),
};

/// The "?" buttons jump to wiki sections (design 2026-12-04). A renamed
/// heading would silently land on the page top, so every linked section
/// must exist on both language versions of its page.
void main() {
  final topics = [
    WikiTopics.taxes,
    WikiTopics.market,
    WikiTopics.buildCost,
    WikiTopics.marriage,
    WikiTopics.espionage,
    WikiTopics.assassination,
    WikiTopics.troops,
    WikiTopics.electors,
    WikiTopics.famine,
    WikiTopics.popularity,
    WikiTopics.economy,
    WikiTopics.warRounds,
    WikiTopics.warBetweenPeople,
    // "What's new" links the running version's changelog section.
    WikiTopics.release(appVersion),
  ];
  const docs = '../wiki/src/content/docs';

  for (final topic in topics) {
    test('${topic.page}#${topic.de} exists in de and en', () {
      expect(File('$docs/${topic.page}.mdx').existsSync(), isTrue);
      expect(File('$docs/en/${topic.page}.mdx').existsSync(), isTrue);
      if (topic.de != null) {
        expect(_anchors('$docs/${topic.page}.mdx'), contains(topic.de));
      }
      if (topic.en != null) {
        expect(_anchors('$docs/en/${topic.page}.mdx'), contains(topic.en));
      }
    });
  }

  test('a section link carries the anchor of the UI language', () {
    final before = appLocale.value;
    addTearDown(() => appLocale.value = before);
    appLocale.value = 'de';
    expect(
      '${wikiPage('economy', WikiTopics.taxes.anchor)}',
      'https://wiki.pckaiser.com/economy/#steuern',
    );
    appLocale.value = 'en';
    expect(
      '${wikiPage('economy', WikiTopics.taxes.anchor)}',
      'https://wiki.pckaiser.com/en/economy/#taxes',
    );
  });
}
