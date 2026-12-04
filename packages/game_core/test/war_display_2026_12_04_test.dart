import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Online test 2026-12-04: display data and message order around wars.
/// None of it changes a rule — the war plays exactly as before.
void main() {
  GameState build() {
    final state = startGame(
      newGame(GameSetup(
        humans: [
          HumanPlayerSetup(
              founderName: 'Anna', gender: 1, countrySlot: 1, dorfName: 'A'),
          HumanPlayerSetup(
              founderName: 'Berta', gender: 1, countrySlot: 2, dorfName: 'B'),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 42,
      )),
      Rng(42),
    ).state;
    state.year = 1010;
    for (final slot in [1, 2]) {
      final realm = state.realm(slot);
      realm.troops.add(Troop(
        name: 'Heer$slot',
        men: 40,
        troopClass: TroopClass.infanterie,
        quality: TroopQuality.regular,
        garrisonCounted: false,
        x: realm.capitalX,
        y: realm.capitalY,
      ));
    }
    return state;
  }

  void answerPlan(GameState state, int slot, {required bool auto}) {
    final d = state.pendingDecisions
        .firstWhere((d) => d.type == 'warPlan' && d.decidingSlot == slot);
    applyActionInPlace(
        state,
        ResolveDecision(slot: slot, decisionId: d.id, choice: {'auto': auto}),
        Rng(1));
  }

  group('O8 noShowSlots', () {
    test('a side defaulted by the preparation deadline counts as no-show',
        () {
      final state = build();
      startWar(state, 1, 2, Rng(1), events: <GameEvent>[]);
      answerPlan(state, 1, auto: false);
      resolveWarPreparation(state, Rng(1), <GameEvent>[], force: true);
      final war = state.activeWar!;
      expect(war.autoSlots, contains(2));
      expect(war.noShowSlots, {2});
    });

    test('a side that handed the war over itself is not a no-show', () {
      final state = build();
      startWar(state, 1, 2, Rng(1), events: <GameEvent>[]);
      answerPlan(state, 1, auto: false);
      answerPlan(state, 2, auto: true);
      final war = state.activeWar!;
      expect(war.autoSlots, contains(2));
      expect(war.noShowSlots, isEmpty);
    });

    test('round-trips through JSON; older saves default to empty', () {
      final war = ActiveWar(attackerSlot: 1, defenderSlot: 2)
        ..noShowSlots.add(2)
        ..peaceWishedLastRound.add(1);
      final back = ActiveWar.fromJson(war.toJson());
      expect(back.noShowSlots, {2});
      expect(back.peaceWishedLastRound, {1});
      final legacy = war.toJson()
        ..remove('noShowSlots')
        ..remove('peaceWishedLastRound');
      final old = ActiveWar.fromJson(legacy);
      expect(old.noShowSlots, isEmpty);
      expect(old.peaceWishedLastRound, isEmpty);
      expect(war.copy().noShowSlots, {2});
      expect(war.copy().peaceWishedLastRound, {1});
    });
  });

  group('O10 peaceWishedLastRound', () {
    test('keeps the wish of the round that just ended, then forgets it', () {
      final state = build();
      startWar(state, 1, 2, Rng(1), events: <GameEvent>[]);
      answerPlan(state, 1, auto: false);
      answerPlan(state, 2, auto: false);
      resolveWarPreparation(state, Rng(1), <GameEvent>[], force: true);
      final war = state.activeWar!;
      expect(war.phase, WarPhase.rounds);

      war.defenderWantsPeace = true;
      endWarRound(state, Rng(2), <GameEvent>[]);
      expect(state.activeWar, same(war), reason: 'one wish is no peace');
      expect(war.wantsPeace(2), isFalse, reason: 'the rule is unchanged');
      expect(war.peaceWishedLastRound, {2});

      endWarRound(state, Rng(3), <GameEvent>[]);
      expect(war.peaceWishedLastRound, isEmpty);
    });
  });

  group('O11 war declaration message order', () {
    test('a running war is named before "already waged war this year"', () {
      final state = build();
      startWar(state, 1, 2, Rng(1), events: <GameEvent>[]);
      state.realm(1).warThisYear = true;
      expect(warDeclarationBlocker(state, state.realm(1)),
          coreMessage('notDuringWar'));
      final outsider = state.realm(3);
      outsider.warThisYear = true;
      expect(warDeclarationBlocker(state, outsider),
          coreMessage('anotherWarActive'));
    });

    test('without a war the old order holds', () {
      final state = build();
      state.realm(1).warThisYear = true;
      expect(warDeclarationBlocker(state, state.realm(1)),
          coreMessage('warAlreadyThisYear'));
    });
  });
}
