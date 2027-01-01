import '../l10n/messages.dart';
import '../rng/rng.dart';
import '../state/constants.dart';
import '../state/favourites.dart';
import '../state/game_event.dart';
import '../state/game_state.dart';
import '../state/realm.dart';
import 'landfrieden.dart';
import 'offices.dart';

/// `[DESIGNED 2027-01-01, user request]` The Kaiser grants realms a yearly
/// share of the tribute. They lose it with his crown, so they have a reason
/// to keep him on the throne. Modern ruleset only.

/// The reigning Kaiser's favourites, or null when he has granted nothing.
Favourites? currentFavourites(GameState state) {
  final f = state.favourites;
  return f != null && f.kaiserId == state.kaiserId ? f : null;
}

/// The shares the Kaiser last decided on: in force now or from next year.
Map<int, int> decidedShares(GameState state) {
  final f = currentFavourites(state);
  return f?.nextShares ?? f?.shares ?? const {};
}

/// Whether the realm of [slot] can be a favourite: a living Christian realm
/// the Kaiser neither rules himself nor has outlawed.
bool canBeFavourite(GameState state, int slot) {
  if (slot < 1 || slot > state.realmCount) return false;
  final realm = state.realm(slot);
  return !realm.isVacant &&
      realm.rulerId != null &&
      realm.rulerId != state.kaiserId &&
      state.dynasty(slot).religion != Religion.moslemisch &&
      outlawedUntil(state, slot) == null;
}

/// Why [shares] cannot be granted by the ruler of [realm], or null.
String? favouritesBlocker(GameState state, Realm realm, Map<int, int> shares) {
  if (state.isClassic) return coreMessage('modernRulesOnly');
  if (state.kaiserId == null || realm.rulerId != state.kaiserId) {
    return coreMessage('onlyKaiser');
  }
  var total = 0;
  for (final MapEntry(key: slot, value: percent) in shares.entries) {
    if (!canBeFavourite(state, slot)) return coreMessage('noFavourite');
    if (percent < favouriteShareStep ||
        percent > 100 ||
        percent % favouriteShareStep != 0) {
      return coreMessage('favouriteShareStep', {'step': favouriteShareStep});
    }
    total += percent;
  }
  return total > 100 ? coreMessage('favouriteShareTotal') : null;
}

/// Stores the Kaiser's decision for the next year. The caller has checked
/// [favouritesBlocker].
List<GameEvent> setFavourites(
    GameState state, Realm realm, Map<int, int> shares) {
  final before = decidedShares(state);
  if (_same(before, shares)) return const [];
  final old = state.favourites;
  final events = <GameEvent>[];
  // A predecessor's favourites still get what was set aside for them.
  if (old != null && old.kaiserId != state.kaiserId) {
    _payReserved(state, old, events);
    state.favourites = null;
  }
  final f = state.favourites ??= Favourites(kaiserId: state.kaiserId!);
  f.nextShares = _same(f.shares, shares) ? null : Map.of(shares);
  events.add(GameEvent(
    year: state.year,
    slot: realm.slot,
    type: 'favouritesSet',
    visibility: EventVisibility.public,
    payload: {
      'name': state.persons[state.kaiserId]?.name ?? '?',
      'shares': {for (final e in shares.entries) '${e.key}': e.value},
      'before': {for (final e in before.entries) '${e.key}': e.value},
    },
  ));
  return events;
}

/// Roughly the tribute of one year, or 0 while nobody can know yet (a new
/// Kaiser before the first payments).
int yearlyTribute(GameState state) => state.tributeLastYear > 0
    ? state.tributeLastYear
    : state.tributeThisYear;

/// Splits a tribute payment: sets the favourites' shares aside and returns
/// what goes into the Kaiser's own pot.
int reserveFavouriteShares(GameState state, int tribute) {
  state.tributeThisYear += tribute;
  final f = currentFavourites(state);
  if (f == null) return tribute;
  var rest = tribute;
  for (final MapEntry(key: slot, value: percent) in f.shares.entries) {
    final part = tribute * percent ~/ 100;
    f.reserved[slot] = (f.reserved[slot] ?? 0) + part;
    rest -= part;
  }
  return rest;
}

/// Year change, before the offices are filled: pays out last year's shares
/// and puts the Kaiser's new decision into force.
void advanceFavourites(GameState state, List<GameEvent> events) {
  state
    ..tributeLastYear = state.tributeThisYear
    ..tributeThisYear = 0;
  final f = state.favourites;
  if (f == null) return;
  _payReserved(state, f, events);
  if (f.kaiserId != state.kaiserId) {
    state.favourites = null;
    return;
  }
  if (f.nextShares case final next?) {
    f.shares
      ..clear()
      ..addAll(next);
    f.nextShares = null;
  }
  f.shares.removeWhere((slot, _) => !canBeFavourite(state, slot));
  for (final years in f.paid.values) {
    years.removeWhere((year, _) => year <= state.year - favouriteMemoryYears);
  }
  f.paid.removeWhere((_, years) => years.isEmpty);
}

/// What the ruler [personId] received as a favourite in the last
/// [favouriteMemoryYears] years.
int favouriteTaler(GameState state, int personId) =>
    (currentFavourites(state)?.paid[personId]?.entries ?? const [])
        .where((e) => e.key > state.year - favouriteMemoryYears)
        .fold(0, (sum, e) => sum + e.value);

void _payReserved(GameState state, Favourites f, List<GameEvent> events) {
  final kaiserReigns = f.kaiserId == state.kaiserId;
  for (final MapEntry(key: slot, value: amount) in f.reserved.entries) {
    if (amount <= 0) continue;
    final realm = state.realm(slot);
    if (realm.isVacant ||
        realm.rulerId == null ||
        kaiserReigns && !canBeFavourite(state, slot)) {
      if (kaiserReigns) state.kaiserPot += amount;
      continue;
    }
    realm.treasury += amount;
    final years = f.paid.putIfAbsent(realm.rulerId!, () => {});
    years[state.year] = (years[state.year] ?? 0) + amount;
    events.add(GameEvent(
      year: state.year,
      slot: slot,
      type: 'favouritePaid',
      visibility: EventVisibility.owner,
      payload: {
        'amount': amount,
        'name': state.persons[f.kaiserId]?.name ?? '?',
      },
    ));
  }
  f.reserved.clear();
}

bool _same(Map<int, int> a, Map<int, int> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

/// The computer as Kaiser: keeps [aiFavouriteCount] electors on its side.
/// Null = nothing to change.
Map<int, int>? aiFavourites(GameState state, Rng rng) {
  final shares = {
    for (final e in decidedShares(state).entries)
      if (canBeFavourite(state, e.key)) e.key: e.value,
  };
  final open = [
    for (final id in state.kurfuerstenIds)
      if (realmRuledBy(state, id)?.slot case final slot?)
        if (canBeFavourite(state, slot) && !shares.containsKey(slot)) slot,
  ];
  var changed = false;
  while (shares.length < aiFavouriteCount &&
      open.isNotEmpty &&
      shares.values.fold(0, (a, b) => a + b) + aiFavouriteShare <= 100) {
    shares[open.removeAt(rng.nextInt(open.length))] = aiFavouriteShare;
    changed = true;
  }
  return changed ? shares : null;
}
