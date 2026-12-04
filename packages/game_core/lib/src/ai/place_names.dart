import '../data/tables.dart';
import '../state/game_state.dart';

/// Name for a Dorf an AI founds, given the [drawn] index into [placeNames].
///
/// Walks forward from the drawn entry to the first name no town on the map
/// carries yet, so two realms never share a place name. Deliberately no
/// second draw: the RNG sequence (and with it every pinned game) stays
/// exactly as before. Once all names are taken, duplicates are unavoidable
/// and the drawn one is kept.
String freePlaceName(GameState state, int drawn) {
  final used = {
    for (final realm in state.realms)
      for (final town in realm.towns) town.name,
  };
  for (var i = 0; i < placeNames.length; i++) {
    final name = placeNames[(drawn + i) % placeNames.length];
    if (!used.contains(name)) return name;
  }
  return placeNames[drawn];
}
