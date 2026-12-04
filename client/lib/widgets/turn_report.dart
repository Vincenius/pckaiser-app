import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import '../wiki_link.dart';
import 'event_feed.dart' show recapRows, recapSections;

/// The combat-morale bonus a realm's Beliebtheit currently buys, as whole
/// percent for display — the same [gc.moraleFactor] the engine fights
/// with, so the number shown is the number applied.
({int attack, int defence}) moraleBonus(gc.GameState state, int slot) => (
      attack:
          ((gc.moraleFactor(state, slot, defending: false) - 1) * 100).round(),
      defence:
          ((gc.moraleFactor(state, slot, defending: true) - 1) * 100).round(),
    );

/// §21.2 popularity tier text for the turn report.
String popularityTier(int value) => switch (value) {
  <= 10 => tr('game.popularityTierRevolt'),
  <= 25 => tr('game.popularityTierUprisings'),
  <= 40 => tr('game.popularityTierUnpopular'),
  <= 60 => tr('game.popularityTierAverage'),
  <= 75 => tr('game.popularityTierDecent'),
  <= 90 => tr('game.popularityTierHigh'),
  _ => tr('game.popularityTierVeryHigh'),
};

/// Below this popularity the UI warns the player.
const int lowPopularityLimit = 30;

/// A change with its sign, minus as "−" like the report's other lines.
String _signed(int v) => v > 0 ? '+$v' : (v < 0 ? '−${-v}' : '±0');

/// Turn-start status report (the original's §21.1 "Sie sind am Zug!"
/// screen): income/expenses of the upkeep, food stock, population,
/// popularity with tier text, and the buildable fields of this round.
/// Shown right after the handoff, before decisions. [recap] — the events
/// since the player's last turn — is listed below the numbers, so the
/// turn starts with one summary instead of two dialogs in a row.
Future<void> showTurnReport(
  BuildContext context,
  GameController controller,
  int slot, {
  List<gc.GameEvent> recap = const [],
}) async {
  final state = controller.state;
  final realm = state.realm(slot);
  if (realm.isVacant) return;

  // The §21.1 numbers live in the slot's latest turnUpkeep event; the
  // one before it holds last year's for the deltas.
  final upkeepAt = state.events.lastIndexWhere(
    (e) => e.type == 'turnUpkeep' && e.slot == slot,
  );
  final upkeep = upkeepAt < 0 ? null : state.events[upkeepAt];
  final p = upkeep?.payload ?? const <String, dynamic>{};
  int n(String key) => (p[key] as num?)?.toInt() ?? 0;
  Map<String, dynamic>? previous;
  // Ship returns and a promotion are posted by the same upkeep, just
  // before its summary event — they get rows of their own.
  final upkeepNews = <gc.GameEvent>[];
  for (var i = upkeepAt - 1; i >= 0; i--) {
    final e = state.events[i];
    if (e.slot != slot) continue;
    if (e.type == 'turnUpkeep' && e.year < upkeep!.year) {
      previous = e.payload;
      break;
    }
    if (e.year == upkeep!.year &&
        (e.type == 'shipsReturned' || e.type == 'titlePromoted')) {
      upkeepNews.insert(0, e);
    }
  }
  // A delta needs the key on both events — saves from before 2026-12-04
  // lack it and show none.
  int? delta(String key) {
    final now = p[key] as num?;
    final before = previous?[key] as num?;
    return now == null || before == null ? null : (now - before).toInt();
  }

  final taxDelta = delta('tax');
  final treasuryDelta = delta('treasury');
  final populationDelta = delta('population');
  final growth = n('populationDelta');

  final ruler = state.person(realm.rulerId);
  // Stores plus harvest against the mouths they had to feed this year. A
  // game saved before these keys existed has no upkeep to judge yet.
  final foodStock = n('foodStock');
  final foodNeed = n('foodNeed');
  final foodShort = foodStock < foodNeed;
  final missing = foodShort ? gc.missingFields(state, realm) : 0;
  final sections = recapSections(state, recap, slot, skip: {...upkeepNews});
  final morale = moraleBonus(state, slot);
  final theme = Theme.of(context);

  Widget row(
    IconData icon,
    String text, {
    Color? color,
    FontWeight? weight,
    Widget? trailing,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: color,
                  fontWeight: weight,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      );

  final lowPopularity = realm.popularity < lowPopularityLimit;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        tr('game.annoRealm', {'year': state.year, 'realm': realmName(slot)}),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (ruler != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  tr('game.yourTurnGreeting', {
                    'title': titleName(realm.titleClass),
                    'name': ruler.name,
                  }),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            for (final e in upkeepNews)
              if (e.type == 'titlePromoted')
                row(
                  Icons.military_tech,
                  tr('game.titlePromotedLine', {
                    'title': titleName(realm.titleClass),
                  }),
                  color: Colors.amber.shade800,
                  weight: FontWeight.w600,
                  trailing: const WikiButton('titles'),
                ),
            row(
              Icons.account_balance_wallet,
              tr('game.taxesLine', {'tax': n('tax')}) +
                  (taxDelta != null && taxDelta != 0
                      ? tr('game.vsLastYear', {'delta': _signed(taxDelta)})
                      : '') +
                  (n('harborIncome') > 0
                      ? tr('game.harborIncomeSuffix', {
                          'income': n('harborIncome'),
                        })
                      : ''),
              trailing: const WikiButton('economy'),
            ),
            for (final e in upkeepNews)
              if (e.type == 'shipsReturned')
                row(
                  Icons.sailing,
                  tr('game.shipsReturnedLine', {
                    'returned': e.payload['returned'],
                    'invested': e.payload['invested'],
                    'diff': _signed(
                      (e.payload['returned'] as int) -
                          (e.payload['invested'] as int),
                    ),
                  }),
                  color: (e.payload['returned'] as int) <
                          (e.payload['invested'] as int)
                      ? Colors.red.shade700
                      : null,
                ),
            // The tax RATE's yearly popularity swing (§7.1 tuning). Only a
            // rate away from 100 % produces one, and it is silent
            // otherwise — without this line a realm at 200 % would bleed
            // popularity every year with nothing naming the cause.
            if (n('taxPopularity') != 0)
              row(
                Icons.sentiment_satisfied_alt,
                tr('game.taxPopularityLine', {
                  'rate': realm.taxRate,
                  'pop': '${n('taxPopularity') > 0 ? '+' : ''}'
                      '${n('taxPopularity')}',
                }),
                color: n('taxPopularity') < 0 ? Colors.red.shade700 : null,
              ),
            // The office holder's pot waits for the explicit "Staatskasse
            // plündern" action (Dynastie-Menü) — remind them here.
            // Classic pays it out automatically.
            if (!state.isClassic &&
                state.kaiserId != null &&
                realm.rulerId == state.kaiserId &&
                state.kaiserPot > 0)
              row(
                Icons.account_balance_wallet,
                tr('game.kaiserPotLine', {'amount': state.kaiserPot}),
                color: Colors.amber.shade800,
              ),
            if (!state.isClassic &&
                state.sultanId != null &&
                realm.rulerId == state.sultanId &&
                state.sultanPot > 0)
              row(
                Icons.account_balance_wallet,
                tr('game.sultanPotLine', {'amount': state.sultanPot}),
                color: Colors.amber.shade800,
              ),
            // A part that is zero is left out — "Tribut: −0 T" read as
            // a mystery charge.
            if (n('tribute') > 0 || n('wages') > 0)
              row(
                Icons.money_off,
                n('tribute') > 0 && n('wages') > 0
                    ? tr('game.tributeWagesLine', {
                        'tribute': n('tribute'),
                        'wages': n('wages'),
                      })
                    : n('tribute') > 0
                    ? tr('game.tributeLine', {'tribute': n('tribute')})
                    : tr('game.wagesLine', {'wages': n('wages')}),
                trailing: const WikiButton('economy'),
              ),
            row(
              Icons.account_balance,
              '${tr('treasury')}: ${realm.treasury} T'
              '${treasuryDelta != null && treasuryDelta != 0 ? tr('game.vsLastYear', {'delta': _signed(treasuryDelta)}) : ''}',
              weight: FontWeight.w600,
            ),
            if (foodNeed > 0)
              row(
                Icons.agriculture,
                foodShort
                    ? tr('game.foodShortLine', {
                        'fed': foodStock,
                        'need': foodNeed,
                        'percent': foodStock * 100 ~/ foodNeed,
                      })
                    : tr('game.foodOkLine', {
                        'stock': foodStock,
                        'need': foodNeed,
                        'left': realm.grainHarvest + realm.livestockHarvest,
                      }),
                color: foodShort ? theme.colorScheme.error : null,
                trailing: const WikiButton('food'),
              ),
            if (foodShort)
              row(
                Icons.warning_amber,
                switch (missing) {
                  null => tr('game.foodTooManySoldiers'),
                  0 => tr('game.foodBadHarvest'),
                  1 => tr('game.foodMissingOne'),
                  _ => tr('game.foodMissingMany', {'n': missing}),
                },
                color: theme.colorScheme.error,
              ),
            if (n('hungerTaxLoss') > 0)
              row(
                Icons.money_off,
                tr('game.foodTaxLoss', {'tax': n('hungerTaxLoss')}),
                color: theme.colorScheme.error,
              ),
            if (foodShort && n('foodPopularity') < 0)
              row(
                Icons.heart_broken,
                tr('game.foodPopularityLoss', {'pop': n('foodPopularity')}),
                color: theme.colorScheme.error,
              ),
            if (n('famineLoss') > 0)
              row(
                Icons.warning_amber,
                tr('game.famineLine', {'loss': n('famineLoss')}),
                color: theme.colorScheme.error,
              ),
            // The year-on-year change includes settlements founded and
            // land won or lost since — growth alone left new villages'
            // inhabitants out of the "+N".
            row(
              Icons.people,
              tr('game.populationLine', {'population': realm.population}) +
                  (populationDelta != null && populationDelta != growth
                      ? (growth != 0
                            ? tr('game.populationChange', {
                                'delta': _signed(populationDelta),
                                'growth': _signed(growth),
                              })
                            : tr('game.vsLastYear', {
                                'delta': _signed(populationDelta),
                              }))
                      : (growth != 0 ? ' (${_signed(growth)})' : '')),
            ),
            row(
              lowPopularity ? Icons.heart_broken : Icons.favorite,
              '${tr('popularity')}: ${realm.popularity} — '
              '${popularityTier(realm.popularity)}',
              color: lowPopularity ? theme.colorScheme.error : null,
              trailing: const WikiButton('popularity'),
            ),
            if (lowPopularity && !state.isClassic)
              row(
                Icons.local_fire_department,
                tr('game.uprisingRisk', {'limit': gc.uprisingPopularity}),
                color: theme.colorScheme.error,
              ),
            // The combat morale a high mood buys (2026-08-24). Only shown
            // once there IS a bonus — at or below 50 the line would be a
            // row of zeroes every single turn.
            if (morale.attack > 0)
              row(
                Icons.military_tech,
                tr('game.popularityMorale', {
                  'attack': morale.attack,
                  'defence': morale.defence,
                }),
              ),
            row(
              Icons.construction,
              tr(
                realm.movementPoints == 1
                    ? 'game.buildsThisRoundOne'
                    : 'game.buildsThisRoundMany',
                {'moves': realm.movementPoints},
              ),
              trailing: const WikiButton('moves'),
            ),
            if (!sections.isEmpty) ...[
              const Divider(height: 24),
              ...recapRows(context, sections, slot),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('game.continueButton')),
        ),
      ],
    ),
  );
}
