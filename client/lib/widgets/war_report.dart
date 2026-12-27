import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart' show tr;
import '../l10n/tile_labels.dart';
import '../theme/pk_theme.dart';
import 'report_tone.dart';

/// One rendered line of the war report popup.
class _ReportEntry {
  _ReportEntry(this.icon, this.tone, this.title, this.body, {this.where});

  final IconData icon;
  final EventTone tone;
  final String title;
  final String body;

  /// Map coordinates, shown small after the title so the place can still
  /// be found on the grid.
  final String? where;
}

/// Event types the report popup covers; everything else stays in the feed.
const _reportTypes = {
  'battle',
  'plunder',
  'rulerCaptured',
  'capitalHeld',
  'tileConquered',
  'warWon',
  'warDraw',
  'winterEndsWar',
  'claimPaidOut',
  'fieldCampBrokenUp',
  'realmOverrun',
  'peaceWish',
  'peaceDeclined',
  'peaceAgreed',
  'forcedMarriage',
  'forcedAbdication',
  'dynastyConverted',
  'execution',
  'kurfuerstStripped',
  'enemyMoved',
  'enemyHolds',
};

/// Shows battle/plunder/war-end results as a popup (like the marriage
/// dialog) instead of burying them in the event feed. [viewerSlot] is the
/// human war side — losses are phrased from their perspective. No-op when
/// [events] contains nothing report-worthy. [title] defaults to the
/// localized "Kriegsbericht"/"War report". Places are named from [state]
/// (town name or field type and owner) — pass the viewer's filtered
/// `visibleState`, never the full one.
Future<void> showWarReport(
  BuildContext context,
  List<gc.GameEvent> events, {
  required int viewerSlot,
  required gc.GameState state,
  String? title,
}) async {
  final entries = <_ReportEntry>[];
  var conquered = 0;
  int? conqueredBy;
  // A troopless side's peace wish stands, so the AI refuses it once per
  // skipped round — one line with the count instead of identical repeats.
  final declinedBy = <int, int>{};
  for (final event in events) {
    if (event.type == 'peaceDeclined' && event.slot != viewerSlot) {
      declinedBy.update(event.slot, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  for (final event in events) {
    if (!_reportTypes.contains(event.type)) continue;
    if (event.type == 'peaceDeclined') {
      final count = declinedBy.remove(event.slot);
      if (count == null) continue;
      if (count > 1) {
        entries.add(
          _ReportEntry(
            Icons.handshake,
            EventTone.danger,
            tr('war.peaceDeclinedRepeatTitle', {'count': count}),
            tr('war.peaceDeclinedRepeatBody', {
              'realm': realmName(event.slot),
              'count': count,
            }),
          ),
        );
        continue;
      }
    }
    // Tile conquests come in bursts (decisive victory, settlement) —
    // aggregated into one line below.
    if (event.type == 'tileConquered') {
      conquered++;
      conqueredBy = event.slot;
      continue;
    }
    final entry = _entryFor(event, viewerSlot, state);
    if (entry != null) entries.add(entry);
    // War-ending events carry the cumulative tally — render it as its own
    // "Kriegsbilanz" block right after the ending line.
    final summary = (event.payload['summary'] as Map?)?.cast<String, dynamic>();
    if (summary != null) entries.add(_warSummaryEntry(summary, viewerSlot));
  }

  // More than one battle in this report: lead with the round's totals so
  // the player sees both sides' losses at a glance.
  var ownLosses = 0, enemyLosses = 0, battles = 0;
  for (final event in events) {
    if (event.type != 'battle') continue;
    final p = event.payload;
    final attackerLosses = p['attackerLosses'] as int? ?? 0;
    final defenderLosses = p['defenderLosses'] as int? ?? 0;
    if (event.slot == viewerSlot) {
      ownLosses += attackerLosses;
      enemyLosses += defenderLosses;
    } else if (p['defenderSlot'] == viewerSlot) {
      ownLosses += defenderLosses;
      enemyLosses += attackerLosses;
    } else {
      continue;
    }
    battles++;
  }
  if (battles > 1) {
    entries.insert(
      0,
      _ReportEntry(
        Icons.functions,
        ownLosses > enemyLosses ? EventTone.danger : EventTone.gain,
        tr('war.totalLossesTitle'),
        tr('war.totalLossesBody', {
          'own': ownLosses,
          'enemy': enemyLosses,
          'battles': battles,
        }),
      ),
    );
  }
  if (conquered > 0 && conqueredBy != null) {
    final mine = conqueredBy == viewerSlot;
    entries.add(
      _ReportEntry(
        Icons.flag,
        mine ? EventTone.gain : EventTone.danger,
        tr('war.conquestTitle'),
        conquered == 1
            ? tr('war.conquestOne', {'realm': realmName(conqueredBy)})
            : tr('war.conquestMany', {
                'realm': realmName(conqueredBy),
                'count': conquered,
              }),
      ),
    );
  }
  if (entries.isEmpty) return;

  // On parchment like every report (design 2026-12-04), not a dark
  // dialog.
  final parchment = pkParchmentTheme(Theme.of(context));
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => Theme(
      data: parchment,
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final pk = context.pk;
          return AlertDialog(
            title: Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: pk.pergamentLinie, width: 1.5),
                ),
              ),
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(Icons.military_tech, color: pk.messingDunkel),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title ?? tr('war.reportTitle'),
                        maxLines: 1,
                        style: pkTitle(28, color: pk.tinte),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Divider(height: 12),
                itemBuilder: (context, i) {
                  final e = entries[i];
                  return MergeSemantics(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          e.icon,
                          color: toneColor(context, e.tone),
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(
                                  text: e.title,
                                  children: [
                                    if (e.where != null)
                                      TextSpan(
                                        text: '  ${e.where}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(color: pk.tinteMatt),
                                      ),
                                  ],
                                ),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: pk.tinte,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(e.body),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(tr('war.continueLabel')),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Report-only `enemyMoved`/`enemyHolds` events for the opponent's latest
/// half-round in a war between two live sides, read from the war's step
/// log. One line per unit, from its first to its last tile;
/// units that died on the way are left to their battle lines. Empty without
/// a running war.
List<gc.GameEvent> opponentMoveEvents(gc.GameState state, int ownSlot) {
  final war = state.activeWar;
  if (war == null || !war.isParticipant(ownSlot)) return const [];
  final enemySlot = war.opponentOf(ownSlot);
  final firstStep = <int, gc.WarStep>{};
  // Two live sides: the attacker opens every round, so the defender's
  // half ran in the round that just ended, the attacker's in this one.
  final round = ownSlot == war.attackerSlot ? war.round - 1 : war.round;
  for (final step in war.steps.reversed) {
    if (step.slot == ownSlot || step.round < round) break;
    if (step.round == round) firstStep[step.unitId] = step;
  }
  final events = <gc.GameEvent>[];
  for (final troop in state.realm(enemySlot).troops) {
    final first = firstStep[troop.id];
    if (first == null) continue;
    if (first.fromX == troop.x && first.fromY == troop.y) continue;
    events.add(
      gc.GameEvent(
        year: state.year,
        slot: enemySlot,
        type: 'enemyMoved',
        visibility: gc.EventVisibility.public,
        payload: {
          'unit': troop.name,
          'fromX': first.fromX,
          'fromY': first.fromY,
          'x': troop.x,
          'y': troop.y,
        },
      ),
    );
  }
  if (firstStep.isEmpty) {
    events.add(
      gc.GameEvent(
        year: state.year,
        slot: enemySlot,
        type: 'enemyHolds',
        visibility: gc.EventVisibility.public,
      ),
    );
  }
  return events;
}

/// The end-of-war overview: rounds, battles, and per side the men lost,
/// plunder loot and tiles conquered over the WHOLE war (cumulative tally
/// from `ActiveWar.summary()`).
_ReportEntry _warSummaryEntry(Map<String, dynamic> s, int viewerSlot) {
  String side(int? slot) {
    if (slot == null || slot < 1 || slot >= gc.countryNames.length) return '?';
    return slot == viewerSlot
        ? tr('war.sideYou', {'realm': realmName(slot)})
        : realmName(slot);
  }

  String? tally(String prefix, int? menLost, int loot, int tiles, int won) {
    final parts = [
      // Missing for outsiders: `visibleStateFor` hides war losses.
      if (menLost != null) tr('war.tallyMenLost', {'n': menLost}),
      // Won battles feed the war score since 2026-07-19 — worth showing.
      if (won > 0)
        tr(won == 1 ? 'war.tallyBattleWonOne' : 'war.tallyBattlesWon', {
          'n': won,
        }),
      if (loot > 0) tr('war.tallyLoot', {'n': loot}),
      if (tiles > 0)
        tr(tiles == 1 ? 'war.tallyTileOne' : 'war.tallyTilesMany', {
          'n': tiles,
        }),
    ];
    if (parts.isEmpty) return null;
    return tr('war.tallyLine', {'side': prefix, 'parts': parts.join(', ')});
  }

  final lines = [
    tr('war.summaryRounds', {
      'rounds': s['rounds'] ?? '?',
      'battles': s['battles'] ?? 0,
    }),
    ?tally(
      side(s['attackerSlot'] as int?),
      s['attackerMenLost'] as int?,
      s['attackerLoot'] as int? ?? 0,
      s['attackerTilesTaken'] as int? ?? 0,
      s['attackerBattlesWon'] as int? ?? 0,
    ),
    ?tally(
      side(s['defenderSlot'] as int?),
      s['defenderMenLost'] as int?,
      s['defenderLoot'] as int? ?? 0,
      s['defenderTilesTaken'] as int? ?? 0,
      s['defenderBattlesWon'] as int? ?? 0,
    ),
  ];
  return _ReportEntry(
    Icons.summarize,
    EventTone.neutral,
    tr('war.summaryTitle'),
    lines.join('\n'),
  );
}

_ReportEntry? _entryFor(
  gc.GameEvent event,
  int viewerSlot,
  gc.GameState state,
) {
  final p = event.payload;
  final realm = realmName(event.slot);

  switch (event.type) {
    case 'battle':
      final attacker = realm;
      final defenderSlot = p['defenderSlot'] as int?;
      final defender = defenderSlot == null
          ? tr('war.theEnemy')
          : realmName(defenderSlot);
      final attackerDestroyed = p['attackerDestroyed'] == true;
      final defenderDestroyed = p['defenderDestroyed'] == true;
      // Every clash is decided by strength (`attackerWon`); the destroyed
      // flags only say whether the loser was wiped out or retreated intact.
      // Deriving the winner from the flags alone mislabels a battle whose
      // loser survives (both flags false) — read the explicit result.
      final attackerWon = p['attackerWon'] == true;
      final lines = [
        tr(attackerDestroyed ? 'war.battleLossDestroyed' : 'war.battleLoss', {
          'realm': attacker,
          'unit': p['attackerUnit'],
          'losses': p['attackerLosses'],
        }),
        tr(defenderDestroyed ? 'war.battleLossDestroyed' : 'war.battleLoss', {
          'realm': defender,
          'unit': p['defenderUnit'],
          'losses': p['defenderLosses'],
        }),
        if (defenderDestroyed)
          tr('war.attackSucceeded')
        else if (attackerDestroyed)
          tr('war.attackRepelled')
        else if (attackerWon)
          tr('war.attackPrevailed')
        else
          tr('war.defenderPrevailed'),
      ];
      final won = event.slot == viewerSlot ? attackerWon : !attackerWon;
      final x = p['x'] as int, y = p['y'] as int;
      final town = townOnTile(state, x, y);
      return _ReportEntry(
        Icons.gavel,
        won ? EventTone.gain : EventTone.danger,
        town != null
            ? tr('war.battleAtTown', {'town': town.name})
            : tr('war.battleOnTile', {'place': tilePlace(state, x, y)}),
        lines.join('\n'),
        where: tileCoords(x, y),
      );

    case 'plunder':
      final x = p['x'] as int, y = p['y'] as int;
      // The payload keeps the field type from before the raid.
      final building = p['building'] as int? ?? 0;
      final town = townOnTile(state, x, y);
      final buildingLabel = buildingName(building, empty: tr('war.bareTile'));
      final name = town != null
          ? '${town.name} ($buildingLabel)'
          : buildingLabel;
      final victim = realmName(p['victim'] as int? ?? 0);
      final details = <String>[
        if (p['destroyed'] == true && p['lost'] == true)
          tr('war.plunderFieldLost')
        else if (p['destroyed'] == true)
          tr('war.plunderDevastated', {
            'years': p['recoversIn'] ?? gc.fieldDevastationYears,
          }),
        if ((p['loot'] as int? ?? 0) > 0)
          tr('war.plunderLoot', {'loot': p['loot']}),
        if ((p['killed'] as int? ?? 0) > 0)
          tr('war.plunderKilled', {'count': p['killed']}),
      ];
      return _ReportEntry(
        Icons.local_fire_department,
        event.slot == viewerSlot ? EventTone.gain : EventTone.danger,
        tr('war.plunderEntryTitle', {'building': name, 'victim': victim}),
        details.isEmpty
            ? tr('war.plunderNothing', {'realm': realm})
            : details.join('\n'),
        where: tileCoords(x, y),
      );

    case 'rulerCaptured':
      final loser = realmName(p['loserSlot'] as int? ?? 0);
      return _ReportEntry(
        Icons.lock,
        event.slot == viewerSlot ? EventTone.gain : EventTone.danger,
        tr('war.rulerCapturedTitle'),
        tr('war.rulerCapturedBody', {
          'realm': realm,
          'ruler': p['ruler'] ?? tr('war.theRuler'),
          'loser': loser,
        }),
      );

    case 'capitalHeld':
      final besieged = realmName(p['loserSlot'] as int? ?? 0);
      final mine = event.slot == viewerSlot;
      return _ReportEntry(
        Icons.flag,
        mine ? EventTone.gain : EventTone.danger,
        mine ? tr('war.capitalSeizedTitle') : tr('war.capitalLostTitle'),
        mine
            ? tr('war.capitalSeizedBody', {'besieged': besieged})
            : tr('war.capitalLostBody', {'realm': realm}),
      );

    case 'warWon':
      final loser = realmName(p['loserSlot'] as int? ?? 0);
      return _ReportEntry(
        Icons.emoji_events,
        event.slot == viewerSlot ? EventTone.gain : EventTone.danger,
        tr('war.warEndTitle'),
        p['conquered'] == true
            ? tr('war.warWonConquered', {'realm': realm, 'loser': loser})
            : tr('war.warWonClaim', {
                'realm': realm,
                'loser': loser,
                'claim': p['claim'],
              }),
      );

    case 'warDraw':
      return _ReportEntry(
        Icons.handshake,
        EventTone.neutral,
        tr('war.peaceTitle'),
        tr('war.warDrawBody'),
      );

    case 'peaceAgreed':
      return _ReportEntry(
        Icons.handshake,
        EventTone.gain,
        tr('war.peaceAgreedTitle'),
        tr('war.peaceAgreedBody'),
      );

    case 'winterEndsWar':
      // The original's wording: "Der Krieg mußte wegen des
      // hereinbrechenden Winters beendet werden."
      return _ReportEntry(
        Icons.ac_unit,
        EventTone.neutral,
        tr('war.winterTitle'),
        tr('war.winterBody'),
      );

    case 'claimPaidOut':
      final from = realmName(p['from'] as int? ?? 0);
      return _ReportEntry(
        Icons.account_balance_wallet,
        event.slot == viewerSlot ? EventTone.gain : EventTone.danger,
        tr('war.claimPaidTitle'),
        tr('war.claimPaidBody', {
          'realm': realm,
          'amount': p['amount'],
          'from': from,
        }),
      );

    case 'fieldCampBrokenUp':
      if (event.slot != viewerSlot) return null;
      return _ReportEntry(
        Icons.shield,
        EventTone.neutral,
        tr('war.campTitle'),
        tr('war.campBody', {'men': p['men']}),
      );

    case 'realmOverrun':
      // event.slot is the realm that lost its last tile.
      final mine = event.slot == viewerSlot;
      return _ReportEntry(
        Icons.public_off,
        mine ? EventTone.danger : EventTone.gain,
        mine ? tr('war.allLostTitle') : tr('war.totalConquestTitle'),
        mine
            ? tr('war.allLostBody')
            : tr('war.realmOverrunBody', {'realm': realm}),
      );

    case 'peaceWish':
      // Only the opponent's wish is news to the viewer.
      if (event.slot == viewerSlot) return null;
      return _ReportEntry(
        Icons.handshake,
        EventTone.neutral,
        tr('war.peaceWishTitle'),
        tr('war.peaceWishBody', {'realm': realm}),
      );

    case 'peaceDeclined':
      if (event.slot == viewerSlot) return null;
      return _ReportEntry(
        Icons.handshake,
        EventTone.danger,
        tr('war.peaceDeclinedTitle'),
        tr('war.peaceDeclinedBody', {'realm': realm}),
      );

    case 'enemyMoved':
      return _ReportEntry(
        Icons.directions_walk,
        EventTone.neutral,
        tr('war.enemyMovedTitle'),
        tr('war.enemyMovedBody', {
          'unit': p['unit'],
          'from': tilePlace(state, p['fromX'] as int, p['fromY'] as int),
          'to': tilePlace(state, p['x'] as int, p['y'] as int),
        }),
        where:
            '${tileCoords(p['fromX'] as int, p['fromY'] as int)} → '
            '${tileCoords(p['x'] as int, p['y'] as int)}',
      );

    case 'enemyHolds':
      return _ReportEntry(
        Icons.shield,
        EventTone.neutral,
        tr('war.enemyHoldsTitle'),
        tr('war.enemyHoldsBody', {'realm': realm}),
      );

    case 'forcedMarriage':
      return _ReportEntry(
        Icons.favorite,
        EventTone.info,
        tr('war.forcedMarriageTitle'),
        tr('war.forcedMarriageBody', {
          'victor': p['victor'],
          'spouse': p['spouse'],
        }),
      );

    case 'forcedAbdication':
      return _ReportEntry(
        Icons.cancel,
        EventTone.danger,
        tr('war.abdicationTitle'),
        tr('war.abdicationBody', {'name': p['name']}),
      );

    case 'dynastyConverted':
      return _ReportEntry(
        Icons.church,
        EventTone.info,
        tr('war.conversionTitle'),
        tr('war.conversionBody', {'realm': realm}),
      );

    case 'execution':
      return _ReportEntry(
        Icons.dangerous,
        EventTone.danger,
        tr('war.executionTitle'),
        tr('war.executionBody', {'name': p['name']}),
      );

    case 'kurfuerstStripped':
      return _ReportEntry(
        Icons.remove_circle,
        EventTone.danger,
        tr('war.electorStrippedTitle'),
        tr('war.electorStrippedBody', {'name': p['name']}),
      );
  }
  return null;
}
