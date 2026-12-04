import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/realm_arms.dart';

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

/// Generated arms (design 2026-12-04): the pattern is the second channel
/// next to the realm color, so realms that start close must never share
/// one, and every device must draw the same arms for the same game.
void main() {
  test('nearby realms never share a pattern', () {
    for (final size in gc.MapSize.values) {
      for (var seed = 1; seed <= 12; seed++) {
        final state = _game(seed, size);
        final realms = state.realms;
        var closest = double.infinity;
        for (var a = 0; a < realms.length; a++) {
          for (var b = a + 1; b < realms.length; b++) {
            if (RealmArms.patternFor(a + 1, state: state) !=
                RealmArms.patternFor(b + 1, state: state)) {
              continue;
            }
            final dx = realms[a].homeX - realms[b].homeX;
            final dy = realms[a].homeY - realms[b].homeY;
            closest = math.min(closest, math.sqrt(dx * dx + dy * dy));
          }
        }
        expect(closest, greaterThan(10), reason: '$size seed $seed');
      }
    }
  });

  test('up to 16 realms all wear different patterns', () {
    final state = _game(3, gc.MapSize.klein);
    final patterns = {
      for (var slot = 1; slot <= state.realms.length; slot++)
        RealmArms.patternFor(slot, state: state),
    };
    expect(patterns.length, state.realms.length);
  });

  test('the same game always gets the same arms', () {
    final homes = [for (var i = 0; i < 30; i++) (i * 7 % 80, i * 13 % 44)];
    expect(RealmArms.assign(homes), RealmArms.assign([...homes]));
  });

  test('the pattern contrasts with the field', () {
    expect(
      const RealmArms(Color(0xFFE5B634), ArmsPattern.sparren).metal,
      RealmArms.sable,
    );
    expect(
      const RealmArms(Color(0xFF1F2E6B), ArmsPattern.balken).metal,
      RealmArms.silver,
    );
  });
}
