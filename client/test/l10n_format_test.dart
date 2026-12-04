import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/realm_palette.dart';
import 'package:pckaiser/l10n/strings.dart';

void main() {
  tearDown(() => appLocale.value = 'de');

  group('plural blocks', () {
    test('pick the singular only for exactly one', () {
      const template = '{n} {n|Mitglied|Mitglieder}';
      expect(applyPlurals(template, {'n': 1}), '{n} Mitglied');
      expect(applyPlurals(template, {'n': 0}), '{n} Mitglieder');
      expect(applyPlurals(template, {'n': 2}), '{n} Mitglieder');
      expect(applyPlurals(template, {'n': '1'}), '{n} Mitglied');
      // A missing count falls back to the plural.
      expect(applyPlurals(template, null), '{n} Mitglieder');
    });

    test('handle several counts in one template', () {
      appLocale.value = 'de';
      expect(
        tr('menus.familyTreeStats', {'n': 1, 'g': 1}),
        '1 Mitglied — 1 Generation',
      );
      expect(
        tr('menus.realmSizeLine', {'tiles': 5, 'towns': 1}),
        '5 Felder — 1 Siedlung',
      );
      appLocale.value = 'en';
      expect(
        tr('menus.familyTreeStats', {'n': 3, 'g': 1}),
        '3 members — 1 generation',
      );
    });

    test('fix the reported cases in both languages', () {
      appLocale.value = 'de';
      expect(tr('menus.ageYears', {'n': 1}), '1 Jahr');
      expect(tr('menus.dynastySubtitle', {'n': 1}), startsWith('1 Mitglied '));
      expect(
        tr('game.tileHeaderTrailing', {'treasury': 5, 'moves': 1}),
        endsWith('noch 1 Zug'),
      );
      appLocale.value = 'en';
      expect(tr('menus.ageYears', {'n': 1}), '1 year');
      expect(tr('slotSubtitlePlayers', {'n': 1}), '1 player');
      expect(tr('slotSubtitlePlayers', {'n': 2}), '2 players');
    });
  });

  test('decimals follow the language', () {
    appLocale.value = 'de';
    expect(formatDecimal(1.4), '1,4');
    appLocale.value = 'en';
    expect(formatDecimal(1.4), '1.4');
  });

  test('German "!" never wraps onto its own line', () {
    appLocale.value = 'de';
    // Every German " !" uses a non-breaking space (original spelling kept).
    expect(tr('onlineYourTurn'), 'Du bist am Zug !');
  });

  group('realm colors', () {
    gc.GameState game({List<int?> picks = const []}) {
      final state = gc.newGame(
        gc.GameSetup(
          humans: [
            for (var i = 0; i < picks.length; i++)
              gc.HumanPlayerSetup(
                founderName: 'P$i',
                gender: 0,
                countrySlot: i + 1,
                dorfName: gc.cityNames[i],
                color: picks[i],
              ),
          ],
          reformationYear: gc.defaultReformationYear,
          ottomanYear: gc.defaultOttomanYear,
          seed: 3,
        ),
      );
      return state;
    }

    test('are unique and keep a minimum distance', () {
      final state = game();
      final colors = [
        for (var s = 1; s <= state.realmCount; s++)
          RealmPalette.colorFor(s, state: state),
      ];
      expect(colors.toSet(), hasLength(state.realmCount));
      var nearest = double.infinity;
      for (var a = 0; a < colors.length; a++) {
        for (var b = a + 1; b < colors.length; b++) {
          final d = RealmPalette.distance(colors[a], colors[b]);
          if (d < nearest) nearest = d;
        }
      }
      // The old hue stride put neighbors about 9° apart; this keeps every
      // pair clearly apart, even with red-green color blindness.
      expect(nearest, greaterThan(9));
    });

    test('computer realms keep clear of the players\' picked colors', () {
      final red = RealmPalette.setupChoices.first;
      final blue = RealmPalette.setupChoices[8];
      final state = game(picks: [red.toARGB32(), blue.toARGB32()]);
      expect(RealmPalette.colorFor(1, state: state), red);
      expect(RealmPalette.colorFor(2, state: state), blue);
      for (var s = 3; s <= state.realmCount; s++) {
        final c = RealmPalette.colorFor(s, state: state);
        expect(RealmPalette.distance(c, red), greaterThan(8));
        expect(RealmPalette.distance(c, blue), greaterThan(8));
      }
    });

    test('every setup swatch has a name in both languages', () {
      expect(
        RealmPalette.setupChoiceNames,
        hasLength(RealmPalette.setupChoices.length),
      );
      for (final lang in ['de', 'en']) {
        appLocale.value = lang;
        for (final name in RealmPalette.setupChoiceNames) {
          expect(tr('game.color.$name'), isNot(startsWith('game.')));
        }
      }
    });

    test('are the same on every call (deterministic)', () {
      final a = game();
      final b = game();
      for (var s = 1; s <= a.realmCount; s++) {
        expect(
          RealmPalette.colorFor(s, state: a),
          RealmPalette.colorFor(s, state: b),
        );
      }
      expect(RealmPalette.colorFor(1), isA<Color>());
    });
  });
}
