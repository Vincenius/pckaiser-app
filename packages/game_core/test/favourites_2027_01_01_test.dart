import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The Kaiser's favourites: yearly shares of the tribute (2027-01-01).
void main() {
  /// Year 1020; electors are the rulers of slots 1–5, slot 5 is Kaiser.
  GameState world({Ruleset ruleset = Ruleset.modern}) {
    final state = startGame(
            newGame(GameSetup(
              humans: [
                for (final slot in [1, 5])
                  HumanPlayerSetup(
                      founderName: 'Mensch$slot',
                      gender: 0,
                      countrySlot: slot,
                      dorfName: 'Dorf$slot'),
              ],
              reformationYear: 1050,
              ottomanYear: 1060,
              seed: 7,
              ruleset: ruleset,
            )),
            Rng(1))
        .state;
    state
      ..year = 1020
      ..currentPlayer = 5;
    state.kurfuerstenIds
      ..clear()
      ..addAll([for (var s = 1; s <= 5; s++) state.realm(s).rulerId!]);
    for (var s = 1; s <= 5; s++) {
      state.persons[state.realm(s).rulerId]!.age = 30;
      state.realm(s).treasury = 1000;
    }
    state.kaiserId = state.realm(5).rulerId;
    state.realm(5).popularity = 90;
    return state;
  }

  GameState grant(GameState s, Map<int, int> shares, {int slot = 5}) =>
      applyAction(s, SetFavourites(slot: slot, shares: shares), Rng(1)).state;

  /// Grants [shares] and lets the year change, so that they are in force.
  GameState inForce(Map<int, int> shares) {
    final s = grant(world(), shares);
    s.year++;
    advanceFavourites(s, []);
    return s;
  }

  test('a decision applies from the next year and is public', () {
    final r = applyAction(
        world(), SetFavourites(slot: 5, shares: {1: 20, 2: 10}), Rng(1));
    final s = r.state;
    expect(r.events.single.type, 'favouritesSet');
    expect(r.events.single.visibility, EventVisibility.public);
    expect(currentFavourites(s)!.shares, isEmpty);
    expect(decidedShares(s), {1: 20, 2: 10});
    expect(reserveFavouriteShares(s, 1000), 1000);
    s.year++;
    advanceFavourites(s, []);
    expect(reserveFavouriteShares(s, 1000), 700);
    expect(currentFavourites(s)!.reserved, {1: 200, 2: 100});
    advanceFavourites(s, []);
    expect(yearlyTribute(s), 1000);
  });

  test('tribute is split as it comes in; the year change pays out', () {
    final s = inForce({1: 20});
    s.kaiserPot = 0;
    final tribute = runEconomy(s, s.realm(3), Rng(5)).tribute;
    expect(tribute, greaterThan(0));
    final share = tribute * 20 ~/ 100;
    expect(s.kaiserPot, tribute - share);
    // The Kaiser empties his pot: the share is safe.
    final after = applyAction(s, CollectTribute(slot: 5), Rng(1)).state;
    final before = after.realm(1).treasury;
    after.year++;
    final events = <GameEvent>[];
    advanceFavourites(after, events);
    expect(after.realm(1).treasury, before + share);
    expect(events.single.type, 'favouritePaid');
    expect(events.single.slot, 1);
    expect(events.single.visibility, EventVisibility.owner);
  });

  test('steps, total, and who can be a favourite', () {
    final s = world();
    void refused(Map<int, int> shares, {int slot = 5}) => expect(
        () => grant(s, shares, slot: slot), throwsA(isA<ActionException>()),
        reason: '$shares');
    refused({1: 1});
    refused({1: 0});
    refused({1: -5});
    refused({1: 105});
    refused({1: 60, 2: 45});
    refused({5: 10}); // himself
    refused({99: 10});
    s.dynasty(4).religion = Religion.moslemisch;
    refused({4: 10});
    s.currentPlayer = 1;
    refused({2: 10}, slot: 1); // not the Kaiser
    s.currentPlayer = 5;
    expect(decidedShares(grant(s, {1: 50, 2: 50})), {1: 50, 2: 50});
  });

  test('the same decision again is no news, taking it back clears it', () {
    final s = inForce({1: 20});
    expect(
        applyAction(s, SetFavourites(slot: 5, shares: {1: 20}), Rng(1)).events,
        isEmpty);
    final cut = grant(s, const {});
    expect(decidedShares(cut), isEmpty);
    expect(currentFavourites(cut)!.shares, {1: 20});
    expect(currentFavourites(grant(cut, {1: 20}))!.nextShares, isNull);
  });

  test('a fallen Kaiser: earned shares are paid, then it ends', () {
    final s = inForce({1: 20});
    reserveFavouriteShares(s, 1000);
    s.kaiserId = null;
    expect(currentFavourites(s), isNull);
    final before = s.realm(1).treasury;
    s.year++;
    advanceFavourites(s, []);
    expect(s.realm(1).treasury, before + 200);
    expect(s.favourites, isNull);
  });

  test('a new Kaiser does not swallow what was set aside', () {
    final s = inForce({1: 20});
    reserveFavouriteShares(s, 1000);
    s.kaiserId = s.realm(1).rulerId;
    final before = s.realm(1).treasury;
    s.currentPlayer = 1;
    final next = grant(s, {2: 10}, slot: 1);
    expect(next.realm(1).treasury, before + 200);
    expect(next.favourites!.kaiserId, s.kaiserId);
    expect(next.favourites!.paid, isEmpty);
  });

  test('a favourite turned Muslim drops out, the Kaiser keeps the money', () {
    final s = inForce({1: 20});
    s.kaiserPot = 0;
    reserveFavouriteShares(s, 1000);
    s.dynasty(1).religion = Religion.moslemisch;
    s.year++;
    advanceFavourites(s, []);
    expect(s.kaiserPot, 200);
    expect(currentFavourites(s)!.shares, isEmpty);
  });

  group('deposition', () {
    /// Slot 2 got 200 Taler as a favourite; slot 1 demands the vote.
    GameState paid() {
      final s = inForce({2: 20});
      reserveFavouriteShares(s, 1000);
      s.year++;
      advanceFavourites(s, []);
      s.currentPlayer = 1;
      return s;
    }

    bool? voteOf(GameState s, int gift) {
      final id = s.realm(2).rulerId!;
      final vote = DepositionVote(
          kaiserId: s.kaiserId!,
          challengerId: s.realm(1).rulerId!,
          electorIds: [id])
        ..addGift(id, s.realm(1).rulerId!, gift);
      return defaultDepositionVote(s, vote, id);
    }

    test('the share counts as a gift and can be outbid', () {
      final s = paid();
      expect(favouriteTaler(s, s.realm(2).rulerId!), 200);
      expect(voteOf(s, 200), isFalse);
      expect(voteOf(s, 201), isTrue);
      s.realm(5).popularity = 10;
      expect(voteOf(s, 0), isFalse, reason: 'loyal although he is unpopular');
    });

    test('it is forgotten after favouriteMemoryYears', () {
      final s = paid();
      s.year += favouriteMemoryYears - 1;
      expect(favouriteTaler(s, s.realm(2).rulerId!), 200);
      s.year++;
      expect(favouriteTaler(s, s.realm(2).rulerId!), 0);
      advanceFavourites(s, []);
      expect(s.favourites!.paid, isEmpty);
    });
  });

  test('a computer Kaiser keeps two electors, never itself', () {
    final s = world();
    final shares = aiFavourites(s, Rng(3))!;
    expect(shares.length, aiFavouriteCount);
    expect(shares.values.toSet(), {aiFavouriteShare});
    expect(shares.keys, isNot(contains(5)));
    expect(favouritesBlocker(s, s.realm(5), shares), isNull);
    final next = grant(s, shares);
    expect(aiFavourites(next, Rng(4)), isNull, reason: 'keeps its choice');
    final full = grant(s, {1: 95});
    expect(aiFavourites(full, Rng(4)), isNull, reason: 'over 100 %');
  });

  test('survives a save; action, old saves and classic', () {
    final s = inForce({1: 20, 2: 5});
    reserveFavouriteShares(s, 1000);
    s.year++;
    advanceFavourites(s, []);
    s.favourites!.nextShares = {3: 10};
    reserveFavouriteShares(s, 500);
    final back = GameState.fromJson(s.toJson());
    expect(back.favourites!.toJson(), s.favourites!.toJson());
    expect(back.favourites!.paid, s.favourites!.paid);
    expect(s.copy().favourites!.toJson(), s.favourites!.toJson());

    final action =
        PlayerAction.fromJson(SetFavourites(slot: 5, shares: {1: 20}).toJson())
            as SetFavourites;
    expect(action.shares, {1: 20});

    expect(GameState.fromJson(s.toJson()..remove('favourites')).favourites,
        isNull);
    expect(() => grant(world(ruleset: Ruleset.classic), {1: 20}),
        throwsA(isA<ActionException>()));
  });
}
