import 'package:game_core/game_core.dart';
import 'package:game_core/src/ai/place_names.dart';
import 'package:test/test.dart';

GameState _game(Ruleset ruleset, {int seed = 31}) => startGame(
        newGame(GameSetup(
          humans: const [],
          reformationYear: 1020,
          ottomanYear: 1040,
          seed: seed,
          ruleset: ruleset,
        )),
        Rng(7))
    .state;

/// Names from [placeNames] that more than one town carries.
List<String> _duplicatePlaceNames(GameState s) {
  final seen = <String>{};
  final duplicates = <String>[];
  for (final realm in s.realms) {
    for (final town in realm.towns) {
      if (placeNames.contains(town.name) && !seen.add(town.name)) {
        duplicates.add(town.name);
      }
    }
  }
  return duplicates;
}

void main() {
  test('a free drawn name is kept, a taken one moves on to the next', () {
    final s = _game(Ruleset.modern);
    expect(freePlaceName(s, 5), placeNames[5]);

    s.realm(1).towns.first.name = placeNames[5];
    s.realm(2).towns.first.name = placeNames[6];
    expect(freePlaceName(s, 5), placeNames[7]);
  });

  test('the search wraps around the end of the list', () {
    final s = _game(Ruleset.modern);
    final last = placeNames.length - 1;
    s.realm(1).towns.first.name = placeNames[last];
    expect(freePlaceName(s, last), placeNames[0]);
  });

  for (final ruleset in Ruleset.values) {
    test('computer realms never found two towns of the same name '
        '($ruleset)', () {
      var s = _game(ruleset);
      var steps = 0;
      while (s.year < 1060 && steps++ < 4000) {
        final slot = s.currentPlayer;
        if (!s.realm(slot).isVacant) {
          s = runAiTurn(s, slot, Rng(s.rngSeed)).state;
        }
        s = completeTurn(s, Rng(s.rngSeed)).state;
        if (s.events.last.type == 'gameWon' ||
            s.events.last.type == 'gameDraw') {
          break;
        }
        expect(_duplicatePlaceNames(s), isEmpty, reason: 'year ${s.year}');
      }
      // The modern AI founds enough towns that random draws alone would
      // have collided (the classic one hardly founds any).
      if (ruleset == Ruleset.modern) {
        final founded = [
          for (final r in s.realms)
            for (final t in r.towns)
              if (placeNames.contains(t.name)) t.name,
        ];
        expect(founded.length, greaterThan(20));
      }
    });
  }
}
