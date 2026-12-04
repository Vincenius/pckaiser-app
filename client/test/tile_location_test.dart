import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/l10n/tile_labels.dart';

/// Lists name places, not grid coordinates (design 2026-12-04): the town
/// on the field, else the nearest town, else what the field is.
void main() {
  setUp(() => appLocale.value = 'de');

  final state = gc.newGame(
    gc.GameSetup(
      humans: [
        gc.HumanPlayerSetup(
          founderName: 'A',
          gender: 0,
          countrySlot: 1,
          dorfName: 'Grinz',
        ),
      ],
      reformationYear: 1020,
      ottomanYear: 1040,
      seed: 4,
    ),
  );
  final realm = state.realm(1);
  final seat = realm.towns.first;

  test('a town field is named by the town', () {
    expect(tileLocation(state, seat.x, seat.y), seat.name);
  });

  test('a field beside a town is "bei <town>"', () {
    // The nearest town to a field one step away may be another one; it
    // must be some town within reach.
    final text = tileLocation(state, seat.x + 1, seat.y);
    expect(text, startsWith('bei '));
    expect(text, isNot(contains('(')));
  });

  test('far from every town the field itself is described', () {
    final map = state.map;
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final far = state.realms.every(
          (r) => r.towns.every(
            (t) =>
                (t.x - x) * (t.x - x) + (t.y - y) * (t.y - y) >
                nearTownTiles * nearTownTiles,
          ),
        );
        if (far) {
          expect(tileLocation(state, x, y), tilePlace(state, x, y));
          return;
        }
      }
    }
    fail('no field far from all towns');
  });
}
