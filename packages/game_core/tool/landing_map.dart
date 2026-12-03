import 'dart:convert';

import 'package:game_core/game_core.dart';

/// Prints the map of an all-AI game as JSON, for the landing page background
/// (`npm run map` in `landing/`).
/// Usage: `dart run tool/landing_map.dart [seed] [year]`
void main(List<String> args) {
  final seed = args.isNotEmpty ? int.parse(args[0]) : 777;
  final endYear = args.length > 1 ? int.parse(args[1]) : 1015;

  var state = startGame(
    newGame(GameSetup(
      humans: const [],
      reformationYear: 1020,
      ottomanYear: 1040,
      aiDifficulty: AiDifficulty.mittel,
      seed: seed,
    )),
    Rng(seed),
  ).state;
  for (var i = 0; state.year < endYear && i < 8000; i++) {
    final slot = state.currentPlayer;
    if (!state.realm(slot).isVacant &&
        state.dynasty(slot).status == DynastyStatus.ai) {
      state = runAiTurn(state, slot, Rng(state.rngSeed)).state;
    }
    final result = completeTurn(state, Rng(state.rngSeed));
    state = result.state;
    if (result.events.any((e) => e.type == 'gameWon')) break;
  }

  final map = state.map;
  print(jsonEncode({
    'width': map.width,
    'height': map.height,
    'cells': [
      for (var y = 0; y < map.height; y++)
        for (var x = 0; x < map.width; x++)
          [map.terrainAt(x, y), map.buildingAt(x, y), map.ownerAt(x, y)],
    ],
    'capitals': [
      for (var slot = 1; slot <= state.realmCount; slot++)
        [state.realm(slot).capitalX, state.realm(slot).capitalY],
    ],
  }));
}
