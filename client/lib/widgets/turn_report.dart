import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import '../wiki_link.dart';
import 'event_feed.dart' show dramaRows, recapRows, recapSections;
import 'toast_stack.dart' show showGameToast;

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
  List<gc.GameEvent> drama = const [],
}) async {
  final state = controller.state;
  final realm = state.realm(slot);
  if (realm.isVacant) return;
  // Yes/no proposals are answered right in the report (design
  // 2026-12-04); one left open is asked again after it, as before.
  final consents = [
    for (final d in state.pendingDecisions)
      if (d.type == 'marriageConsent' && d.decidingSlot == slot) d,
  ];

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
  // A game saved before the previous snapshot existed falls back to growth.
  final populationChange = delta('population') ?? n('populationDelta');

  final ruler = state.person(realm.rulerId);
  // Stores plus harvest against the mouths they had to feed this year. A
  // game saved before these keys existed has no upkeep to judge yet.
  final foodStock = n('foodStock');
  final foodNeed = n('foodNeed');
  final foodShort = foodStock < foodNeed;
  final missing = foodShort ? gc.missingFields(state, realm) : 0;
  final sections = recapSections(state, recap, slot, skip: {...upkeepNews});
  // Reports are read on parchment (design 2026-12-04).
  final theme = pkParchmentTheme(Theme.of(context));
  final pk = context.pk;

  Widget row(IconData icon, String text, {Color? color, FontWeight? weight}) =>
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
          ],
        ),
      );

  final lowPopularity = realm.popularity < lowPopularityLimit;
  await showDialog<void>(
    context: context,
    builder: (context) => Theme(
      data: theme,
      // Builder: the recap rows read the theme from this context, so they
      // must sit below the parchment Theme.
      child: Builder(
        builder: (context) => AlertDialog(
          // Ledger head: the year large, the realm small on the right above a
          // line of ink. One help link for the whole report — a button on
          // every row was noise.
          title: Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: pk.tinte, width: 2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // The year never wraps: on a narrow screen it scales down.
                Flexible(
                  flex: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      tr('game.anno', {'year': state.year}),
                      maxLines: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      realmName(slot),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: pk.tinteMatt,
                      ),
                    ),
                  ),
                ),
                const WikiButton('turn'),
              ],
            ),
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
                        'ruler': rulerLabelOf(state, slot) ?? ruler.name,
                      }),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                // What happened to the player since their last turn: one
                // block here instead of one popup per event.
                if (drama.isNotEmpty) ...[
                  ...dramaRows(context, drama, slot),
                  const Divider(height: 24),
                ],
                for (final d in consents) ...[
                  _MarriageConsent(controller: controller, decision: d),
                  const Divider(height: 24),
                ],
                for (final e in upkeepNews)
                  if (e.type == 'titlePromoted')
                    row(
                      Icons.military_tech,
                      tr('game.titlePromotedLine', {
                        'title': titleName(realm.titleClass),
                      }),
                      color: pk.moosAufPergament,
                      weight: FontWeight.w600,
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
                      color:
                          (e.payload['returned'] as int) <
                              (e.payload['invested'] as int)
                          ? theme.colorScheme.error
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
                      'pop':
                          '${n('taxPopularity') > 0 ? '+' : ''}'
                          '${n('taxPopularity')}',
                    }),
                    color: n('taxPopularity') < 0
                        ? theme.colorScheme.error
                        : null,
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
                    color: pk.moosAufPergament,
                  ),
                if (!state.isClassic &&
                    state.sultanId != null &&
                    realm.rulerId == state.sultanId &&
                    state.sultanPot > 0)
                  row(
                    Icons.account_balance_wallet,
                    tr('game.sultanPotLine', {'amount': state.sultanPot}),
                    color: pk.moosAufPergament,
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
                  ),
                row(
                  Icons.account_balance,
                  '${tr('treasury')}: ${realm.treasury} T'
                  '${treasuryDelta != null && treasuryDelta != 0 ? tr('game.vsLastYear', {'delta': _signed(treasuryDelta)}) : ''}',
                  weight: FontWeight.w600,
                ),
                // Food is only worth a line when it runs short.
                if (foodShort)
                  row(
                    Icons.agriculture,
                    tr('game.foodShortLine', {
                      'fed': foodStock,
                      'need': foodNeed,
                      'percent': foodStock * 100 ~/ foodNeed,
                    }),
                    color: theme.colorScheme.error,
                  ),
                if (foodShort && missing != 0)
                  row(Icons.warning_amber, switch (missing) {
                    null => tr('game.foodTooManySoldiers'),
                    1 => tr('game.foodMissingOne'),
                    _ => tr('game.foodMissingMany', {'n': missing}),
                  }, color: theme.colorScheme.error),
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
                      (populationChange != 0
                          ? tr('game.vsLastYear', {
                              'delta': _signed(populationChange),
                            })
                          : ''),
                ),
                row(
                  lowPopularity ? Icons.heart_broken : Icons.favorite,
                  '${tr('popularity')}: ${realm.popularity} — '
                  '${popularityTier(realm.popularity)}',
                  color: lowPopularity ? theme.colorScheme.error : null,
                ),
                if (lowPopularity && !state.isClassic)
                  row(
                    Icons.local_fire_department,
                    tr('game.uprisingRisk', {'limit': gc.uprisingPopularity}),
                    color: theme.colorScheme.error,
                  ),
                row(
                  Icons.construction,
                  tr(
                    realm.movementPoints == 1
                        ? 'game.buildsThisRoundOne'
                        : 'game.buildsThisRoundMany',
                    {'moves': realm.movementPoints},
                  ),
                ),
                if (!sections.isEmpty) ...[
                  const Divider(height: 24),
                  ...recapRows(context, sections, slot, state: state),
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
      ),
    ),
  );
}

/// "Bernd von Böhmen (21) hält um Adelheid an" — the text of a marriage
/// proposal awaiting [decision]'s answer, shared by the turn report and
/// the stand-alone dialog.
String marriageConsentText(gc.GameState state, gc.PendingDecision decision) {
  final p = decision.payload;
  final proposer = state.persons[p['proposerId'] as int];
  final target = state.persons[p['targetId'] as int];
  // Name the proposer's land and age: a marriage is the main peaceful
  // path to inheriting realms (§14), so the target must know which
  // realm they are tying their line to before accepting.
  final proposerLine = proposer == null
      ? '?'
      : tr('dec.proposerLine', {
          'name': proposer.name,
          'realm': realmName(proposer.dynasty),
          'age': proposer.age,
        });
  return tr('dec.marriageProposalBody', {
    'proposer': proposerLine,
    'target': target?.name ?? '?',
  });
}

/// A marriage proposal inside the turn report: one sentence and the two
/// answers; after answering, the answer stays in place of the buttons.
class _MarriageConsent extends StatefulWidget {
  const _MarriageConsent({required this.controller, required this.decision});

  final GameController controller;
  final gc.PendingDecision decision;

  @override
  State<_MarriageConsent> createState() => _MarriageConsentState();
}

class _MarriageConsentState extends State<_MarriageConsent> {
  bool? _answer;
  bool _busy = false;

  Future<void> _answerWith(bool accept) async {
    setState(() => _busy = true);
    try {
      await widget.controller.resolveDecision(
        widget.decision.id,
        widget.decision.decidingSlot,
        {'accept': accept},
      );
      if (mounted) setState(() => _answer = accept);
    } on gc.ActionException catch (e) {
      if (mounted) showGameToast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('dec.marriageProposalTitle'),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(marriageConsentText(widget.controller.state, widget.decision)),
        const SizedBox(height: 8),
        if (_answer != null)
          Text(
            tr(_answer! ? 'menus.accepted' : 'menus.rejected'),
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: _busy ? null : () => _answerWith(false),
                child: Text(tr('dec.decline')),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _answerWith(true),
                child: Text(tr('dec.accept')),
              ),
            ],
          ),
      ],
    );
  }
}
