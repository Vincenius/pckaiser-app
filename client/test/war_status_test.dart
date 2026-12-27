import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:pckaiser/l10n/labels.dart';
import 'package:pckaiser/widgets/event_feed.dart';
import 'package:pckaiser/widgets/war_status.dart';

void main() {
  final a = realmName(1), b = realmName(2);
  Map war(String phase, [Map extra = const {}]) => {
    'attackerSlot': 1,
    'defenderSlot': 2,
    'phase': phase,
    'round': 3,
    ...extra,
  };

  test('every stage names both realms', () {
    expect(warStatusLine(null), isNull);
    for (final line in [
      warStatusLine(war('preparation'), awaitedName: 'Anna'),
      warStatusLine(war('preparation')),
      warStatusLine(war('preparation', {'scheduledStartMs': 1000})),
      warStatusLine(war('rounds')),
      warStatusLine(war('rounds'), awaitedName: 'Anna'),
      warStatusLine(war('settlement', {'winnerSlot': 2})),
    ]) {
      expect(line, allOf(contains(a), contains(b), isNot(contains('{'))));
    }
    expect(
      warStatusLine(war('rounds'), awaitedName: 'Anna'),
      allOf(contains('4'), contains('Anna')),
    );
    final settlement = warStatusLine(war('settlement', {'winnerSlot': 2}))!;
    expect(
      settlement.indexOf(b),
      lessThan(settlement.indexOf(a)),
      reason: 'the winner comes first',
    );
  });

  testWidgets('the card shows players and battles, not losses', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WarStatusCard(
          war: war('rounds', {'battles': 5, 'attackerMenLost': 120}),
          playerOf: (slot) => slot == 1 ? 'Anna' : null,
        ),
      ),
    );
    expect(find.textContaining('Anna'), findsOneWidget);
    expect(find.textContaining('120'), findsNothing);
    expect(find.textContaining('5'), findsOneWidget);
  });

  test('war news: foreign wars with a human only', () {
    final state = newGame(
      GameSetup(
        humans: [
          HumanPlayerSetup(
            founderName: 'Anna',
            gender: 1,
            countrySlot: 1,
            dorfName: 'A',
          ),
        ],
        reformationYear: 1020,
        ottomanYear: 1040,
        seed: 7,
      ),
    );
    for (final d in state.dynasties) {
      d.status = DynastyStatus.ai;
    }
    GameEvent event(String type, int slot, Map<String, dynamic> payload) =>
        GameEvent(
          year: 1010,
          slot: slot,
          type: type,
          visibility: EventVisibility.public,
          payload: payload,
        );
    final declared = event('warDeclared', 1, {'targetSlot': 2});
    final draw = event('warDraw', 0, {
      'summary': {'attackerSlot': 1, 'defenderSlot': 2},
    });
    expect(isForeignWarNews(state, declared, {3}), isFalse, reason: 'AI only');
    state.dynasty(2).status = DynastyStatus.human;
    expect(isForeignWarNews(state, declared, {3}), isTrue);
    expect(isForeignWarNews(state, draw, {3}), isTrue);
    expect(isForeignWarNews(state, declared, {2}), isFalse, reason: 'own war');
    expect(describeEvent(draw), allOf(contains(a), contains(b)));
    final oldWinter = event('winterEndsWar', 0, const {});
    expect(describeEvent(oldWinter), isNot(contains('{')));
  });
}
