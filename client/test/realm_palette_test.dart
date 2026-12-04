import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/realm_palette.dart';

gc.GameState _game(int seed, gc.MapSize size) => gc.newGame(
  gc.GameSetup(
    humans: [
      gc.HumanPlayerSetup(
        founderName: 'A',
        gender: 0,
        countrySlot: 1,
        dorfName: 'D',
      ),
    ],
    reformationYear: 1020,
    ottomanYear: 1040,
    seed: seed,
    mapSize: size,
  ),
);

List<int> _colors(gc.GameState s) => [
  for (var slot = 1; slot <= s.realms.length; slot++)
    RealmPalette.colorFor(slot, state: s).toARGB32(),
];

/// UX test 2026-12: two neighbors looked the same blue. Colors are now
/// spread by start position, so realms that start close differ most.
void main() {
  test('realms starting within 10 tiles differ clearly on every map size', () {
    for (final size in gc.MapSize.values) {
      for (var seed = 1; seed <= 12; seed++) {
        final state = _game(seed, size);
        // CIEDE2000 (stricter than the CIE76 used before, which let two
        // blues pass as far apart).
        expect(
          RealmPalette.closestNeighborDistance(state, 10),
          greaterThan(13),
          reason: '$size seed $seed',
        );
        // Realms far apart may look closer, never alike.
        expect(
          RealmPalette.closestNeighborDistance(state, double.infinity),
          greaterThan(2.5),
          reason: '$size seed $seed',
        );
      }
    }
  });

  test('colors stay put when a royal seat moves', () {
    final s = _game(3, gc.MapSize.gross);
    final before = _colors(s);
    final moved = s.copy();
    for (final realm in moved.realms) {
      realm.capitalX = (realm.capitalX + 7) % moved.map.width;
      realm.capitalY = (realm.capitalY + 5) % moved.map.height;
    }
    expect(_colors(moved), before);
  });

  test('an old save without home positions takes the royal seat once', () {
    final s = _game(4, gc.MapSize.mittel);
    final json = s.toJson();
    for (final realm in json['realms'] as List) {
      (realm as Map).remove('homeX');
      realm.remove('homeY');
    }
    final loaded = gc.GameState.fromJson(json);
    for (final realm in loaded.realms) {
      expect((realm.homeX, realm.homeY), (realm.capitalX, realm.capitalY));
    }
    expect(loaded.toJson()['realms'][0]['homeX'], loaded.realms[0].capitalX);
  });

  test('two shades that both read as blue are not "far apart"', () {
    // UX test 2026-12: an auto blue next to a picked blue looked alike while
    // CIE76 rated them ΔE 47.
    expect(
      RealmPalette.distance(
        const Color(0xFF1D1DED),
        const Color(0xFF1E88E5),
      ),
      lessThan(20),
    );
  });
}
