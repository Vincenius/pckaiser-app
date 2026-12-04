import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/game/map_game.dart';

gc.Troop _troop(int men, int x, int y) => gc.Troop(
  name: 'T',
  men: men,
  troopClass: gc.TroopClass.infanterie,
  quality: gc.TroopQuality.regular,
  garrisonCounted: false,
  x: x,
  y: y,
);

/// The men badge on army markers (design 2026-12-04, user decision): the
/// viewer sees their own head count; a foreign army's stays hidden.
void main() {
  final state = gc.newGame(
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
      seed: 4,
    ),
  );
  state.realm(1).troops
    ..add(_troop(20, 3, 4))
    ..add(_troop(15, 3, 4))
    ..add(_troop(7, 9, 9));
  state.realm(2).troops.add(_troop(300, 5, 5));

  test('own troops on a field are summed', () {
    expect(MapGame.menBadgeCount(state, 1, 1, 3, 4), 35);
    expect(MapGame.menBadgeCount(state, 1, 1, 9, 9), 7);
  });

  test('a foreign army shows no count', () {
    expect(MapGame.menBadgeCount(state, 1, 2, 5, 5), isNull);
  });

  test('another seat sees no count on my troops', () {
    expect(MapGame.menBadgeCount(state, 2, 1, 3, 4), isNull);
  });

  test('a second realm the player holds shows its count too', () {
    final held = state.copy();
    held.dynasty(2)
      ..status = gc.DynastyStatus.human
      ..humanPlayer = held.dynasty(1).humanPlayer;
    expect(MapGame.menBadgeCount(held, 1, 2, 5, 5), 300);
  });
}
