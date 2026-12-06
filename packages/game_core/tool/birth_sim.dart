import 'package:game_core/game_core.dart';

/// Birth-rate calibration probe (modern rules).
///
/// Usage: `dart tool/birth_sim.dart [seeds] [endYear] [firstSeed]`
///        `dart tool/birth_sim.dart family [runs] [years] [marryAge] [heir]`
///
/// Runs N all-AI worlds and reports how the age-dependent birth chance
/// ([birthChancePercentFor]) and the twin chance ([twinChancePercentFor])
/// play out: births and twins per game, the observed birth rate per year of
/// marriage by the mother's age, the mother's age at birth, and whether
/// houses still last — extinct houses and the share of rulers without an
/// heir. Compare against the previous constants before changing them.
///
/// `family` follows one human house alone instead: its ruler weds a
/// commoner from `marryAge` on (and again when widowed); with `heir` the
/// presumptive heir as well, nobody else; no assassins. It reports how often the realm is lost for want
/// of an heir — the risk a player who marries late takes.
void main(List<String> args) {
  if (args.isNotEmpty && args.first == 'family') {
    int arg(int i, int fallback) =>
        int.tryParse(args.length > i ? args[i] : '') ?? fallback;
    _family(arg(1, 4000), arg(2, 100), arg(3, 20),
        marryHeir: args.length > 4 && args[4] == 'heir');
    return;
  }
  final seeds = int.tryParse(args.isNotEmpty ? args.first : '') ?? 20;
  final endYear = int.tryParse(args.length > 1 ? args[1] : '') ?? 1200;
  final firstSeed = int.tryParse(args.length > 2 ? args[2] : '') ?? 2000;

  const buckets = [
    (14, 19),
    (20, 24),
    (25, 29),
    (30, 34),
    (35, 39),
    (40, 44),
    (45, 49),
    (50, 200)
  ];
  int bucketOf(int age) =>
      buckets.indexWhere((b) => age >= b.$1 && age <= b.$2);

  final exposure = List.filled(buckets.length, 0); // married-woman years
  final bornTo = List.filled(buckets.length, 0); // births by mother's age
  final twinsTo = List.filled(buckets.length, 0);
  var births = 0;
  var twins = 0;
  var orphanBirths = 0; // no mother found (should stay 0 in modern)
  var motherAgeSum = 0;
  var extinct = 0;
  var successions = 0;
  var rulerYears = 0;
  var noHeirYears = 0;
  var childHeirYears = 0;
  var personsAtEnd = 0;
  var livingAtEnd = 0;

  for (var s = 0; s < seeds; s++) {
    final seed = firstSeed + s * 53;
    final start = startGame(
        newGame(GameSetup(
          humans: const [],
          reformationYear: 1020,
          ottomanYear: 1040,
          seed: seed,
        )),
        Rng(seed));
    var state = start.state;
    var safety = 0;
    var lastYear = -1;

    void sampleYear() {
      if (state.year == lastYear) return;
      lastYear = state.year;
      for (final p in state.persons.values) {
        if (p.isMale || p.spouseId == null) continue;
        final husband = state.persons[p.spouseId!];
        if (husband == null) continue;
        if (state.realm(husband.dynasty).isVacant) continue;
        final b = bucketOf(p.age);
        if (b >= 0) exposure[b]++;
      }
      for (final r in state.realms) {
        if (r.isVacant) continue;
        final ruler = state.persons[r.rulerId];
        if (ruler == null) continue;
        rulerYears++;
        final heir = presumptiveHeir(state, r.slot);
        if (heir == null) {
          noHeirYears++;
        } else if (ruler.childrenIds.contains(heir.id)) {
          childHeirYears++;
        }
      }
    }

    void scanBirths(int fromId) {
      final byMother = <int, int>{};
      for (var id = fromId; id < state.nextPersonId; id++) {
        final child = state.persons[id];
        if (child == null || child.age != 0 || child.commoner) continue;
        Person? mother;
        for (final p in state.persons.values) {
          if (!p.isMale && p.childrenIds.contains(id)) {
            mother = p;
            break;
          }
        }
        births++;
        if (mother == null) {
          orphanBirths++;
          continue;
        }
        motherAgeSum += mother.age;
        final b = bucketOf(mother.age);
        if (b >= 0) bornTo[b]++;
        byMother[mother.id] = (byMother[mother.id] ?? 0) + 1;
        if (byMother[mother.id] == 2) {
          twins++;
          if (b >= 0) twinsTo[b]++;
        }
      }
    }

    void tally(Iterable<GameEvent> events) {
      for (final e in events) {
        if (e.type == 'dynastyExtinct') extinct++;
        if (e.type == 'succession') successions++;
      }
    }

    tally(start.events);
    sampleYear();
    while (state.year < endYear && safety++ < 12000) {
      final slot = state.currentPlayer;
      if (!state.realm(slot).isVacant &&
          state.dynasty(slot).status == DynastyStatus.ai) {
        final r = runAiTurn(state, slot, Rng(state.rngSeed));
        state = r.state;
        tally(r.events);
      }
      final before = state.nextPersonId;
      final r = completeTurn(state, Rng(state.rngSeed));
      state = r.state;
      tally(r.events);
      scanBirths(before);
      sampleYear();
      if (r.events.any((e) => e.type == 'gameWon')) break;
    }
    personsAtEnd += state.persons.length;
    livingAtEnd += state.realms.where((r) => !r.isVacant).length;
  }

  String f(num v, [int d = 1]) => v.toStringAsFixed(d);
  print('seeds: $seeds, years 1000-$endYear (modern, all AI)');
  print('births/game: ${f(births / seeds)}  twins/game: ${f(twins / seeds, 2)}'
      '  (1 in ${twins == 0 ? '-' : f(births / twins, 0)} births)'
      '  orphan births: $orphanBirths');
  print('mother age at birth: ${f(motherAgeSum / (births - orphanBirths))}');
  print('extinct houses/game: ${f(extinct / seeds, 2)}'
      '  successions/game: ${f(successions / seeds)}');
  print('ruler-years without heir: ${f(100 * noHeirYears / rulerYears)} %'
      '  heir is own child: ${f(100 * childHeirYears / rulerYears)} %');
  print('persons in state at end: ${f(personsAtEnd / seeds, 0)}'
      '  living realms at end: ${f(livingAtEnd / seeds)}');
  print('');
  print('mother age | married-woman years | births | rate/yr | twins');
  for (var i = 0; i < buckets.length; i++) {
    final (lo, hi) = buckets[i];
    final label = hi >= 200 ? '$lo+' : '$lo-$hi';
    final rate = exposure[i] == 0 ? 0 : 100 * bornTo[i] / exposure[i];
    print(
        '${label.padLeft(10)} | ${(exposure[i] ~/ seeds).toString().padLeft(19)}'
        ' | ${(bornTo[i] / seeds).toStringAsFixed(1).padLeft(6)}'
        ' | ${f(rate).padLeft(6)} % | ${f(twinsTo[i] / seeds, 2)}');
  }
}

void _family(int runs, int years, int marryAge, {bool marryHeir = false}) {
  final lostBy = List.filled(years ~/ 25, 0);
  var lost = 0;
  var children = 0;
  for (var run = 0; run < runs; run++) {
    final state = startGame(
            newGame(GameSetup(
              humans: [
                HumanPlayerSetup(
                    founderName: 'Otto',
                    gender: 0,
                    countrySlot: 1,
                    dorfName: ''),
              ],
              reformationYear: 1020,
              ottomanYear: 1040,
              seed: 4000 + run,
            )),
            Rng(4000 + run))
        .state;
    final rng = Rng(run * 7919 + 1);
    for (var y = 0; y < years; y++) {
      // An extinct house is replaced by a new computer house in the same
      // slot, so the slot's status tells whether the family still rules.
      final ruler = state.persons[state.realm(1).rulerId];
      if (ruler == null ||
          ruler.dynasty != 1 ||
          state.dynasty(1).status != DynastyStatus.human) {
        lost++;
        for (var b = y ~/ 25; b < lostBy.length; b++) {
          lostBy[b]++;
        }
        break;
      }
      final heir = marryHeir ? presumptiveHeir(state, 1) : null;
      for (final p in [ruler, if (heir?.dynasty == 1) heir!]) {
        if (p.spouseId == null && !p.commoner && p.age >= marryAge) {
          marry(state, p, createCommonerSpouse(state, p, rng), []);
        }
      }
      final before = state.nextPersonId;
      runDynastyPhase(state, 1, rng, []);
      for (var id = before; id < state.nextPersonId; id++) {
        if (state.persons[id]?.age == 0) children++;
      }
      state.pendingDecisions.clear();
      state.year++;
    }
  }
  String pct(int n) => (100 * n / runs).toStringAsFixed(1);
  print('family: $runs runs, $years years, ruler${marryHeir ? ' and heir' : ''}'
      ' wed from age $marryAge');
  print('children per run: ${(children / runs).toStringAsFixed(1)}');
  for (var b = 0; b < lostBy.length; b++) {
    print('realm lost within ${(b + 1) * 25} years: ${pct(lostBy[b])} %');
  }
  print('lost overall: ${pct(lost)} %');
}
