import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/widgets/warn_line.dart';
import 'package:pckaiser/wiki_link.dart';

gc.GameState _game({gc.Ruleset ruleset = gc.Ruleset.modern}) => gc.newGame(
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
    ruleset: ruleset,
  ),
);

/// The warn line above the dock (design 2026-12-04) shows one warning at
/// a time, the most urgent first: uprising, hunger, debt.
void main() {
  setUp(() => appLocale.value = 'de');

  test('an uprising outranks everything else (modern only)', () {
    final state = _game();
    final realm = state.realm(1)..popularity = 15;
    realm.treasury = -50;
    expect(
      warningFor(state, 1)?.text,
      tr('game.warnUprising', {'pop': 15, 'limit': gc.uprisingPopularity}),
    );

    final classic = _game(ruleset: gc.Ruleset.classic);
    classic.realm(1).popularity = 15;
    expect(
      warningFor(classic, 1)?.text,
      isNot(contains(tr('popularity'))),
      reason: 'classic has no uprising at 20',
    );
  });

  test('hunger outranks debt, debt shows when the fields suffice', () {
    final state = _game();
    final realm = state.realm(1)
      ..popularity = 60
      ..treasury = -50
      ..population = 5000;
    expect(gc.missingFields(state, realm), isNot(0));
    expect(warningFor(state, 1)?.text, startsWith('Hunger'));

    realm.population = 10;
    expect(gc.missingFields(state, realm), 0);
    expect(warningFor(state, 1)?.text, tr('game.warnDebt', {'t': -50}));

    realm.treasury = 500;
    expect(warningFor(state, 1), isNull, reason: 'a healthy realm is quiet');
  });

  testWidgets('the line fits a narrow phone with large text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: WarnLine(
              warning: (
                icon: Icons.local_fire_department_outlined,
                wiki: WikiTopics.popularity,
                text: tr('game.warnUprising', {'pop': 15, 'limit': 20}),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
