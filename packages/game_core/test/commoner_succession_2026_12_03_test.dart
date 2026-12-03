import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

GameState _game({
  Ruleset ruleset = Ruleset.modern,
  bool equal = true,
  int gender = 0,
}) =>
    startGame(
      newGame(GameSetup(
        humans: [
          HumanPlayerSetup(
            founderName: 'Otto',
            gender: gender,
            countrySlot: 1,
            dorfName: 'Burg',
          ),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 2026,
        ruleset: ruleset,
        genderEqualSuccession: equal,
      )),
      Rng(1),
    ).state;

Person _ruler(GameState s) => s.persons[s.realm(1).rulerId]!;

Person _wedCommoner(GameState s, Person p) {
  final spouse = createCommonerSpouse(s, p, Rng(3));
  marry(s, p, spouse, []);
  return spouse;
}

Person _child(GameState s, Person parent, Person other) {
  final child = Person(
      id: s.nextPersonId++, name: 'Kind', age: 3, dynasty: 1, gender: 1);
  s.persons[child.id] = child;
  s.dynasty(1).memberIds.add(child.id);
  parent.childrenIds.add(child.id);
  other.childrenIds.add(child.id);
  return child;
}

void main() {
  for (final equal in [true, false]) {
    for (final gender in [0, 1]) {
      test('a commoner spouse never inherits (equal $equal, ruler $gender)',
          () {
        final s = _game(equal: equal, gender: gender);
        final ruler = _ruler(s);
        _wedCommoner(s, ruler);
        expect(presumptiveHeir(s, 1), isNull);
        final events = <GameEvent>[];
        handleDeath(s, ruler, Rng(1), events);
        expect(_ruler(s).dynasty, isNot(1));
        expect(events.map((e) => e.type), contains('dynastyExtinct'));
        expect(s.dynasty(1).status, DynastyStatus.ai);
      });
    }
  }

  test('a child of the marriage inherits, the commoner is no heir choice', () {
    final s = _game();
    final ruler = _ruler(s);
    final spouse = _wedCommoner(s, ruler);
    final first = _child(s, ruler, spouse);
    final second = _child(s, ruler, spouse);
    handleDeath(s, ruler, Rng(1), []);
    expect(_ruler(s).id, first.id);
    final choice = s.pendingDecisions.singleWhere((d) => d.type == 'heirChoice');
    expect(choice.payload['candidateIds'], [first.id, second.id]);
  });

  test('a widowed commoner cannot remarry', () {
    final s = _game();
    final ruler = _ruler(s);
    final spouse = _wedCommoner(s, ruler);
    _child(s, ruler, spouse);
    handleDeath(s, ruler, Rng(1), []);
    s.currentPlayer = 1;
    expect(
        () => applyAction(
            s, MarryCommoner(slot: 1, personId: spouse.id), Rng(1)),
        throwsA(isA<ActionException>()));
    expect(
        s.persons.values.any((p) =>
            marriageEligible(s, spouse, p) || marriageEligible(s, p, spouse)),
        isFalse);
  });

  test('classic commoners still inherit', () {
    final s = _game(ruleset: Ruleset.classic);
    final ruler = _ruler(s);
    final spouse = _wedCommoner(s, ruler);
    handleDeath(s, ruler, Rng(1), []);
    expect(_ruler(s).id, spouse.id);
  });

  test('the mark survives copy and JSON, older saves keep their commoners', () {
    final s = _game();
    final spouse = _wedCommoner(s, _ruler(s));
    expect(spouse.copy().commoner, isTrue);
    expect(Person.fromJson(spouse.toJson()).commoner, isTrue);
    final old = Person.fromJson(spouse.toJson()..remove('commoner'));
    expect(old.commoner, isFalse);
    s.persons[old.id] = old;
    expect(presumptiveHeir(s, 1)?.id, old.id);
  });

  test('couples have a child in 33 % of years, classic 25 %', () {
    int births(Ruleset ruleset) {
      var n = 0;
      for (var seed = 0; seed < 2000; seed++) {
        final s = _game(ruleset: ruleset);
        _wedCommoner(s, _ruler(s));
        final before = s.persons.length;
        runDynastyPhase(s, 1, Rng(seed * 7919), []);
        if (s.persons.length > before) n++;
      }
      return n;
    }

    expect(births(Ruleset.modern), inInclusiveRange(590, 730));
    expect(births(Ruleset.classic), inInclusiveRange(430, 570));
  });
}
