import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// 2026-12-04 (user request): in the modern ruleset a house without heirs
/// leaves each of its realms to a new computer house instead of handing
/// everything to a random living ruler. Classic keeps the original rule.
GameState _game(Ruleset ruleset) => startGame(
      newGame(GameSetup(
        humans: [
          HumanPlayerSetup(
              founderName: 'Anna', gender: 1, countrySlot: 1, dorfName: 'A'),
          HumanPlayerSetup(
              founderName: 'Berta', gender: 1, countrySlot: 2, dorfName: 'B'),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 2026,
        ruleset: ruleset,
      )),
      Rng(7),
    ).state;

int _ruledSlots(GameState s, int? rulerId) =>
    s.realms.where((r) => r.rulerId == rulerId).length;

void main() {
  test('modern: every realm of an extinct human house gets its own AI house',
      () {
    final s = _game(Ruleset.modern);
    final ruler = s.person(s.realm(1).rulerId)!;
    // Ruler 1 also holds slot 3 (e.g. inherited earlier).
    s.realm(3).rulerId = ruler.id;
    s.realm(1).treasury = -500;
    final otherRulers = {
      for (final r in s.realms)
        if (r.slot != 1 && r.slot != 3) r.slot: _ruledSlots(s, r.rulerId)
    };
    expect(s.dynasty(1).memberIds, [ruler.id]);

    final events = <GameEvent>[];
    handleDeath(s, ruler, Rng(1), events);

    for (final slot in [1, 3]) {
      final newRuler = s.person(s.realm(slot).rulerId)!;
      expect(newRuler.dynasty, slot);
      expect(s.dynasty(slot).status, DynastyStatus.ai);
    }
    expect(s.realm(1).treasury, 0, reason: 'the new house starts debt-free');
    // Nobody else gained a realm.
    for (final MapEntry(key: slot, value: count) in otherRulers.entries) {
      expect(_ruledSlots(s, s.realm(slot).rulerId), count);
    }
    final extinct = events.where((e) => e.type == 'dynastyExtinct').toList();
    expect(extinct.map((e) => e.slot), unorderedEquals([1, 3]));
    expect(extinct.firstWhere((e) => e.slot == 1).payload['human'], isTrue);
    expect(events.any((e) => e.type == 'realmInherited'), isFalse);
    expect(s.humanLossReason, 'dynastyExtinct');
  });

  test('classic: a random living ruler still inherits everything', () {
    final s = _game(Ruleset.classic);
    final ruler = s.person(s.realm(2).rulerId)!;
    expect(s.dynasty(2).memberIds, [ruler.id]);

    handleDeath(s, ruler, Rng(1), []);

    final heir = s.person(s.realm(2).rulerId)!;
    expect(heir.dynasty, isNot(2));
  });
}
