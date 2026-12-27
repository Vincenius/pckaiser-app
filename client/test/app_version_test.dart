import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/app_version.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/screens/about_screen.dart';
import 'package:pckaiser/wiki_link.dart';

void main() {
  test('appVersion constant matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync();
    final line = pubspec.firstWhere((l) => l.startsWith('version:'));
    // Strip the optional Android build number (`+N`); appVersion tracks the
    // semantic version name only, not the per-upload versionCode.
    final pubspecVersion = line
        .substring('version:'.length)
        .trim()
        .split('+')
        .first;
    expect(
      appVersion,
      pubspecVersion,
      reason: 'keep lib/app_version.dart in sync with pubspec.yaml',
    );
  });

  testWidgets('the About screen shows description, version and credits', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    expect(find.textContaining('Version $appVersion'), findsOneWidget);
    expect(find.textContaining('Martin Gelter'), findsOneWidget);
    expect(find.textContaining('Remake'), findsOneWidget);
  });

  testWidgets('the About screen links to the wiki', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    expect(find.text(tr('setup.wiki')), findsOneWidget);
  });

  test('wiki links follow the UI language', () {
    final before = appLocale.value;
    addTearDown(() => appLocale.value = before);
    appLocale.value = 'de';
    expect('${wikiPage('combat')}', 'https://wiki.pckaiser.com/combat/');
    expect('${wikiPage()}', 'https://wiki.pckaiser.com/');
    appLocale.value = 'en';
    expect('${wikiPage('combat')}', 'https://wiki.pckaiser.com/en/combat/');
  });
}
