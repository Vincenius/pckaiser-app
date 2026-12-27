import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart' as gc;
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/widgets/warn_line.dart';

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

  test('every warning is listed, the most severe first', () {
    final state = _game()..year = 1020; // past the protection window
    final realm = state.realm(1)
      ..popularity = 15
      ..population = 5000
      ..treasury = -50;
    final all = warningsFor(state, 1);
    expect(all.length, 3, reason: 'uprising, hunger and debt');
    expect(all.first.level, WarnLevel.critical);
    expect(all.skip(1).every((w) => w.level != WarnLevel.critical), isTrue);
    realm.popularity = 60;
    expect(warningsFor(state, 1).first.text, startsWith('Hunger'));
  });

  test('no bankruptcy countdown while the first decade protects', () {
    final state = _game();
    expect(gc.newPlayerProtectionActive(state), isTrue);
    final realm = state.realm(1)
      ..popularity = 60
      ..population = 10;
    realm.treasury = -gc.bankruptcyLimit(realm) - 1;
    expect(gc.bankruptAtTurnEnd(state, 1), isFalse);
    expect(
      warningFor(state, 1)?.text,
      tr('game.warnDebt', {'t': realm.treasury}),
    );
  });

  test('the last turn before the foreclosure is critical', () {
    final state = _game()..year = 1020;
    final realm = state.realm(1)
      ..popularity = 60
      ..population = 10;
    final limit = gc.bankruptcyLimit(realm);
    realm.treasury = -limit - 1;
    realm.debtTurns = 0;
    expect(gc.bankruptAtTurnEnd(state, 1), isFalse);
    expect(
      warningFor(state, 1)?.text,
      tr('ux.warnDebtCountdown', {
        't': realm.treasury,
        'n': gc.bankruptcyGraceTurns,
      }),
    );
    realm.debtTurns = gc.bankruptcyGraceTurns - 1;
    expect(gc.bankruptAtTurnEnd(state, 1), isTrue);
    expect(warningFor(state, 1)?.level, WarnLevel.critical);
    expect(
      warningFor(state, 1)?.text,
      tr('ux.warnBankruptNow', {'t': realm.treasury}),
    );

    final classic = _game(ruleset: gc.Ruleset.classic)..year = 1020;
    classic.realm(1)
      ..population = 10
      ..treasury = -limit - 1;
    expect(
      gc.bankruptAtTurnEnd(classic, 1),
      isTrue,
      reason: 'classic forecloses at once',
    );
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
                level: WarnLevel.critical,
                remedy: null,
                fix: WarnFix.none,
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
