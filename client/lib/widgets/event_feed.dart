import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../l10n/tile_labels.dart';
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import 'report_tone.dart';

const _warTypes = {
  'warDeclared',
  'battle',
  'rulerCaptured',
  'capitalHeld',
  'warWon',
  'warDraw',
  'tileConquered',
  'plunder',
  'peaceWish',
  'peaceDeclined',
  'peaceAgreed',
  'winterEndsWar',
  'claimPaidOut',
  'realmOverrun',
  'forcedMarriage',
  'forcedAbdication',
  'execution',
};
const _dynastyTypes = {
  'wedding',
  'birth',
  'personDied',
  'succession',
  'divorce',
  'marriageRejected',
  'titlePromoted',
  'assassination',
  'assassinationSucceeded',
  'assassinationFailed',
  'islamicSuccessionCrisis',
  'dynastyExtinct',
  'realmInherited',
  'seatLost',
  'dynastyConverted',
  'internalStrife',
  'peasantRevolt',
  'religionChanged',
};
const _worldTypes = {
  'earthquake',
  'disease',
  'reformation',
  'ottomanInvasion',
  'janissariesDisbanded',
  'merchantFounder',
  'crowned',
  'electionStarted',
  'electionTie',
  'depositionDemanded',
  'depositionFailed',
  'kaiserDeposed',
  'interregnum',
  'newKurfuerst',
  'kurfuerstStripped',
  'officeHolderDied',
  'tributeCollected',
  'favouritesSet',
  'landfriedenProclaimed',
  'landfriedenEnded',
  'landfriedenBroken',
  'outlawed',
  'breachPardoned',
  'favouritePaid',
  'bribeReceived',
  'gameWon',
  'gameDraw',
  'totalExtinction',
  'humansDefeated',
};

/// Human-readable line for an event. Falls back to the type name so new
/// event types never break the feed. Places are named from [state] (town
/// or field type) — pass the viewer's filtered `visibleState`; without it
/// they fall back to map coordinates.
String describeEvent(gc.GameEvent e, {gc.GameState? state}) {
  final p = e.payload;
  final realm = e.slot >= 1 && e.slot <= 30 ? realmName(e.slot) : worldLabel();
  // The place of a tile event; the acting realm's own name is left out
  // ("Weide", not "Weide von Bayern" in "Bayern erobert …").
  String at([int? owner]) =>
      _eventPlace(state, p['x'] as int, p['y'] as int, owner ?? e.slot);
  return switch (e.type) {
    'turnUpkeep' => tr('ev.turnUpkeep', {
      'realm': realm,
      'tax': p['tax'],
      'grainYield': p['grainYield'],
      'livestockYield': p['livestockYield'],
      'wages': p['wages'],
    }),
    'tileClaimed' => tr('ev.tileClaimed', {'realm': realm, 'place': at()}),
    'shipBought' => tr('ev.shipBought', {'realm': realm, 'place': at()}),
    'shipColonized' => tr('ev.shipColonized', {'realm': realm, 'place': at()}),
    'buildingBuilt' => tr('ev.buildingBuilt', {
      'realm': realm,
      'place': _builtPlace(state, p),
    }),
    'townFounded' => tr('ev.townFounded', {'realm': realm, 'name': p['name']}),
    'townPromoted' => tr(
      p['building'] == gc.Building.markt
          ? 'ev.townPromotedMarket'
          : 'ev.townPromotedTown',
      {'name': p['name'], 'realm': realm},
    ),
    'townDied' => tr('ev.townDied', {'name': p['name'], 'realm': realm}),
    'goodsSold' => tr('ev.goodsSold', {
      'realm': realm,
      'amount': p['amount'],
      'proceeds': p['proceeds'],
    }),
    'shipsSent' => tr('ev.shipsSent', {
      'realm': realm,
      'invested': p['invested'],
    }),
    'shipsReturned' => tr('ev.shipsReturned', {
      'realm': realm,
      'returned': p['returned'],
      'invested': p['invested'],
    }),
    'moneySent' => tr('ev.moneySent', {
      'realm': realm,
      'amount': p['amount'],
      'target': realmName(p['targetSlot'] as int),
    }),
    'capitalRelocated' => tr('ev.capitalRelocated', {
      'realm': realm,
      'place': at(),
    }),
    'capitalReseated' => tr('ev.capitalReseated', {
      'realm': realm,
      'place': at(),
    }),
    'capitalLost' => tr('ev.capitalLost', {'realm': realm}),
    'wedding' => tr('ev.wedding', {
      'realm': realm,
      'a': p['a'],
      'b': _spouseLabel(p, e.slot, state),
    }),
    // The slot is the proposer's house or the refusing one depending on
    // who answered, so newer events name both partners.
    'marriageRejected'
        when p['reason'] != 'invalid' &&
            p['target'] != null &&
            p['proposerSlot'] != null &&
            p['targetSlot'] != null =>
      tr('ev.marriageRejectedNamed', {
        'proposer': p['proposer'],
        'from': realmName(p['proposerSlot'] as int),
        'target': p['target'],
        'to': realmName(p['targetSlot'] as int),
      }),
    'marriageRejected' when p['reason'] == null && p['proposer'] != null => tr(
      'ev.marriageRejectedCommoner',
      {'realm': realm, 'proposer': p['proposer']},
    ),
    'marriageRejected' => tr(
      p['reason'] == 'invalid'
          ? 'ev.marriageRejectedInvalid'
          : 'ev.marriageRejected',
      {'realm': realm},
    ),
    'divorce' => tr('ev.divorce', {'a': p['a'], 'b': p['b']}),
    'birth' => tr(
      switch ((p['twin'], p['gender'])) {
        (!= null, _) => 'ev.birthTwins',
        (_, 0) => 'ev.birthSon',
        (_, 1) => 'ev.birthDaughter',
        _ => 'ev.birth',
      },
      {
        'realm': realm,
        'parent': p['partner'] == null
            ? p['parent']
            : tr('ev.parents', {'a': p['parent'], 'b': p['partner']}),
        'child': p['child'],
        'twin': p['twin'],
      },
    ),
    'personDied' => tr('ev.personDied', {
      'realm': realm,
      'name': p['name'],
      'age': p['age'],
      'cause': deathCauseName(p['cause'] as String? ?? '?'),
    }),
    'succession' => tr('ev.succession', {'realm': realm, 'heir': p['heir']}),
    // Old events carry only the stored (German) 'title'; newer ones also
    // the language-neutral 'titleClass' — prefer the localized lookup.
    'titlePromoted' => tr('ev.titlePromoted', {
      'realm': realm,
      'title': p['titleClass'] != null
          ? titleName(p['titleClass'] as int)
          : p['title'],
    }),
    'troopsRecruited' => tr('ev.troopsRecruited', {
      'realm': realm,
      'men': p['men'],
    }),
    'soeldnerHired' => tr('ev.soeldnerHired', {
      'realm': realm,
      'men': p['men'],
    }),
    'troopsTransferred' => tr('ev.troopsTransferred', {
      'realm': realm,
      'target': realmName(p['targetSlot'] as int),
      'men': p['men'],
    }),
    'troopsReceived' => tr('ev.troopsReceived', {
      'realm': realm,
      'source': realmName(p['sourceSlot'] as int),
      'name': p['name'],
      'men': p['men'],
    }),
    'troopsReturned' =>
      tr(p['declined'] == true ? 'ev.troopsDeclined' : 'ev.troopsReturned', {
        'target': realmName(p['targetSlot'] as int),
        'name': p['name'],
        'men': p['men'],
      }),
    'fieldCampBrokenUp' => tr('ev.fieldCampBrokenUp', {
      'realm': realm,
      'men': p['men'],
    }),
    'warDeclared' => tr('ev.warDeclared', {
      'realm': realm,
      'target': realmName(p['targetSlot'] as int),
    }),
    'battle' => tr('ev.battle', {
      'attackerUnit': p['attackerUnit'],
      'attackerLosses': p['attackerLosses'],
      'defenderUnit': p['defenderUnit'],
      'defenderLosses': p['defenderLosses'],
    }),
    'rulerCaptured' => tr('ev.rulerCaptured', {
      'realm': realm,
      'loser': realmName(p['loserSlot'] as int),
    }),
    'capitalHeld' => tr('ev.capitalHeld', {
      'realm': realm,
      'loser': realmName(p['loserSlot'] as int),
    }),
    'warWon' => tr(
      p['conquered'] == true ? 'ev.warWonConquered' : 'ev.warWon',
      {'realm': realm, 'loser': realmName(p['loserSlot'] as int)},
    ),
    'warDraw' => _warEndText('ev.warDraw', e),
    'peaceAgreed' => _warEndText('ev.peaceAgreed', e),
    'winterEndsWar' => _warEndText('ev.winterEndsWar', e),
    'peaceWish' => tr('ev.peaceWish', {'realm': realm}),
    'peaceDeclined' => tr('ev.peaceDeclined', {'realm': realm}),
    'tileConquered' => tr('ev.tileConquered', {
      'realm': realm,
      'place': at(),
      'from': realmName(p['from'] as int),
    }),
    'plunder' => tr('ev.plunder', {
      'realm': realm,
      'place': at(p['victim'] as int),
      'victim': realmName(p['victim'] as int),
    }),
    'claimPaidOut' => tr('ev.claimPaidOut', {
      'realm': realm,
      'amount': p['amount'],
      'from': realmName(p['from'] as int),
    }),
    'realmOverrun' => tr('ev.realmOverrun', {'realm': realm}),
    'humansDefeated' => tr('ev.humansDefeated'),
    'playerLeft' => tr('ev.playerLeft', {'realm': realm}),
    'playerKicked' => tr('ev.playerKicked', {'realm': realm}),
    'forcedMarriage' => tr('ev.forcedMarriage', {
      'victor': p['victor'],
      'spouse': p['spouse'],
    }),
    'forcedAbdication' => tr('ev.forcedAbdication', {'name': p['name']}),
    'execution' => tr('ev.execution', {'name': p['name']}),
    'realmsMerged' => tr('ev.realmsMerged', {
      'realm': realm,
      'source': realmName(p['sourceSlot'] as int),
    }),
    'realmTransferred' => tr('ev.realmTransferred', {
      'realm': realm,
      'source': realmName(p['sourceSlot'] as int),
    }),
    'tileTransferred' => tr('ev.tileTransferred', {
      'realm': realm,
      'place': at(),
      'from': realmName(p['from'] as int),
    }),
    'crowned' =>
      tr('ev.crowned', {
            'realm': realm,
            'name': p['name'],
            'office': _officeName(p['office']),
          }) +
          _votesSuffix(p),
    'electionStarted' when p['votingYear'] != null => tr(
      p['office'] == 'kaiser'
          ? 'ev.electionAheadKaiser'
          : 'ev.electionAheadSultan',
      {
        'year': p['votingYear'],
        for (final (i, key) in const ['a', 'b'].indexed) ...{
          key: (p['finalists'] as List)[i],
          '${key}Realm': realmName((p['finalistSlots'] as List)[i] as int),
        },
      },
    ),
    'depositionDemanded' => tr('ev.depositionDemanded', {
      'name': p['name'],
      'realm': realm,
      'kaiser': p['kaiser'],
    }),
    'depositionFailed' =>
      tr('ev.depositionFailed', {'name': p['name']}) + _votesSuffix(p),
    'kaiserDeposed' =>
      tr('ev.kaiserDeposed', {'name': p['name'], 'realm': realm}) +
          _votesSuffix(p),
    'electionStarted' => tr(
      p['office'] == 'kaiser'
          ? 'ev.electionStartedKaiser'
          : 'ev.electionStartedSultan',
    ),
    'electionTie' => tr('ev.electionTie', {
      'votes': p['votes'] == null ? '' : tr('ev.votesTie', {'n': p['votes']}),
    }),
    'interregnum' => tr('ev.interregnum'),
    'bribeReceived' => tr(
      switch (p['deposition']) {
        'depose' => 'ev.bribeReceivedDepose',
        'keep' => 'ev.bribeReceivedKeep',
        _ => 'ev.bribeReceived',
      },
      {'name': p['name'], 'amount': p['amount']},
    ),
    'favouritesSet' => switch ((p['shares'] as Map).entries.toList()) {
      [] => tr('ev.favouritesCleared', {'name': p['name']}),
      final shares => tr('ev.favouritesSet', {
        'name': p['name'],
        'shares': [
          for (final e in shares)
            tr('ev.favouriteShare', {
              'realm': realmName(int.parse(e.key as String)),
              'percent': e.value,
            }),
        ].join(', '),
      }),
    },
    'landfriedenProclaimed' => tr('ev.landfriedenProclaimed', {
      'name': p['name'],
      'from': p['from'],
      'until': p['until'],
    }),
    'landfriedenEnded' => tr('ev.landfriedenEnded'),
    'landfriedenBroken' => tr(
      p['byKaiser'] == true
          ? 'ev.landfriedenBrokenKaiser'
          : 'ev.landfriedenBroken',
      {
        'name': p['name'],
        'realm': realm,
        'target': realmName(p['targetSlot'] as int),
      },
    ),
    'outlawed' => tr('ev.outlawed', {
      'name': p['name'],
      'realm': realm,
      'until': p['until'],
    }),
    'breachPardoned' => tr('ev.breachPardoned', {
      'name': p['name'],
      'realm': realm,
    }),
    'favouritePaid' => tr('ev.favouritePaid', {
      'name': p['name'],
      'amount': p['amount'],
    }),
    'tributeCollected' => tr(
      p['office'] == 'sultan'
          ? 'ev.tributeCollectedSultan'
          : 'ev.tributeCollectedKaiser',
      {'realm': realm, 'amount': p['amount']},
    ),
    'newKurfuerst' => tr('ev.newKurfuerst', {
      'name': p['name'],
      'realm': realm,
    }),
    'kurfuerstStripped' => tr('ev.kurfuerstStripped', {'name': p['name']}),
    'officeHolderDied' => tr('ev.officeHolderDied'),
    'assassination' => tr('ev.assassination', {
      'realm': realm,
      'victim': p['victim'],
    }),
    'assassinationSucceeded' => tr('ev.assassinationSucceeded', {
      'victim': p['victim'],
      'target': realmName(p['targetSlot'] as int? ?? 0),
    }),
    'assassinationFailed' => tr('ev.assassinationFailed', {
      'victim': p['victim'],
      'sponsor': realmName(p['sponsorSlot'] as int),
    }),
    'assassinsDispatched' => tr('ev.assassinsDispatched', {
      'realm': realm,
      'agents': p['agents'],
      'target': realmName(p['targetSlot'] as int),
    }),
    'intelGathered' => tr('ev.intelGathered', {
      'realm': realm,
      'target': realmName(p['targetSlot'] as int),
    }),
    'missionFailed' => tr(
      (p['caught'] as int? ?? 0) > 0
          ? 'ev.missionFailedCaught'
          : 'ev.missionFailed',
      {'realm': realm, 'target': realmName(p['targetSlot'] as int)},
    ),
    'religionChanged' =>
      (p['popularityLost'] as int? ?? 0) > 0
          ? tr('ev.religionChangedPopularity', {
              'realm': realm,
              'popularityLost': p['popularityLost'],
            })
          : tr('ev.religionChanged', {'realm': realm}),
    'dynastyConverted' => tr('ev.dynastyConverted', {'realm': realm}),
    'dynastyExtinct' =>
      p['newRuler'] == null
          ? tr('ev.dynastyExtinct', {'realm': realm})
          : tr(
              p['human'] == true
                  ? 'ev.dynastyExtinctNewHouseHuman'
                  : 'ev.dynastyExtinctNewHouse',
              {'realm': realm, 'newRuler': p['newRuler']},
            ),
    'realmInherited' => tr('ev.realmInherited', {
      'realm': realm,
      'heir': p['heir'],
      'realms': ((p['slots'] as List?) ?? const [])
          .map((s) => realmName(s as int))
          .join(', '),
    }),
    'islamicSuccessionCrisis' => tr(
      p['human'] == true
          ? 'ev.islamicSuccessionCrisisHuman'
          : 'ev.islamicSuccessionCrisis',
      {'realm': realm, 'heir': p['heir']},
    ),
    'internalStrife' => tr(
      p['human'] == true ? 'ev.internalStrifeHuman' : 'ev.internalStrife',
      {'realm': realm, 'newRuler': p['newRuler']},
    ),
    'peasantRevolt' => tr('ev.peasantRevolt', {
      'realm': realm,
      'men': p['men'],
      'people': p['people'],
      'taler': p['taler'],
    }),
    'seatLost' => tr(p['heir'] != null ? 'ev.seatLostHeir' : 'ev.seatLost', {
      'realm': realm,
      'heir': p['heir'],
    }),
    'bankruptcy' => tr(
      p['human'] == true ? 'ev.bankruptcyHuman' : 'ev.bankruptcy',
      {'realm': realm, 'debt': p['debt']},
    ),
    'debtWarning' => tr(
      (p['turnsLeft'] as int) == 1 ? 'ev.debtWarningOne' : 'ev.debtWarning',
      {'realm': realm, 'debt': p['debt'], 'turnsLeft': p['turnsLeft']},
    ),
    'merchantFounder' => tr('ev.merchantFounder', {'name': p['name']}),
    'totalExtinction' => tr('ev.totalExtinction'),
    'earthquake' => tr('ev.earthquake'),
    'disease' => tr('ev.disease', {
      'name': diseaseName(p['name'] as String? ?? '?'),
    }),
    'reformation' => tr('ev.reformation'),
    'ottomanInvasion' => tr('ev.ottomanInvasion', {
      'realm': realm,
      'men': p['men'] ?? 1000,
    }),
    'janissariesDisbanded' => tr('ev.janissariesDisbanded', {'realm': realm}),
    'buildingDemolished' => tr('ev.buildingDemolished', {
      'realm': realm,
      'place': _builtPlace(state, p),
    }),
    'gameWon' => tr('ev.gameWon', {'realm': realm}),
    'gameDraw' => tr('ev.gameDraw'),
    _ => '$realm: ${e.type}',
  };
}

/// The second partner of a wedding with their house in brackets — the
/// realm, or "bürgerlich" for a commoner. Older events lack 'bCommoner':
/// the person in [state] decides then.
String _spouseLabel(Map<String, dynamic> p, int slot, gc.GameState? state) {
  final name = p['b'] as String? ?? '?';
  final spouse = state?.person(p['bId'] as int?);
  if (p['bCommoner'] == true || spouse?.commoner == true) {
    return tr('ev.spouseCommoner', {'name': name});
  }
  final house = p['bHouse'] as int? ?? spouse?.dynasty;
  if (house == null || house < 1 || house > 30 || house == slot) return name;
  return tr('ev.spouseOf', {'name': name, 'realm': realmName(house)});
}

/// A tile event's place: the town on it, else its building or terrain —
/// with the owner when that is not [actor]. Coordinates without a state.
String _eventPlace(gc.GameState? state, int x, int y, int actor) {
  if (state == null || !state.map.inBounds(x, y)) return tileCoords(x, y);
  final owner = state.map.ownerAt(x, y);
  if (owner != actor) return tilePlace(state, x, y);
  final town = townOnTile(state, x, y);
  if (town != null) return town.name;
  final building = state.map.buildingAt(x, y);
  return building != gc.Building.none
      ? buildingName(building)
      : terrainName(state.map.terrainAt(x, y));
}

/// What was built or torn down, from the event itself (the tile may have
/// changed since): "Weide (Ebene)", or the town's name with its building.
String _builtPlace(gc.GameState? state, Map<String, dynamic> p) {
  final x = p['x'] as int, y = p['y'] as int;
  final building = p['building'] as int?;
  if (state == null || building == null || !state.map.inBounds(x, y)) {
    return state == null ? tileCoords(x, y) : _eventPlace(state, x, y, -1);
  }
  final town = townOnTile(state, x, y);
  if (town != null) {
    return '${town.name} (${buildingName(building)})';
  }
  return '${buildingName(building)} (${terrainName(state.map.terrainAt(x, y))})';
}

/// The vote count as its own line under a coronation popup.
String _votesLine(Map<String, dynamic> p) => p['votes'] == null
    ? ''
    : '\n\n${tr('ev.votesLine', {'for': p['votes'], 'against': p['votesAgainst'] ?? 0})}';

/// " (3:2 Stimmen)" after an elected winner; empty when acclaimed or for
/// events from before the count was recorded.
String _votesSuffix(Map<String, dynamic> p) => p['votes'] == null
    ? ''
    : tr('ev.votesSuffix', {
        'for': p['votes'],
        'against': p['votesAgainst'] ?? 0,
      });

/// The two sides a war event names, or null: events of older games do not
/// always carry them.
(int, int)? _warSides(gc.GameEvent e) {
  final p = e.payload;
  final from = p['summary'] as Map? ?? p;
  final (a, b) = switch (e.type) {
    'warDeclared' => (e.slot, p['targetSlot'] as int?),
    'warWon' => (e.slot, p['loserSlot'] as int?),
    _ => (from['attackerSlot'] as int?, from['defenderSlot'] as int?),
  };
  return a == null || b == null ? null : (a, b);
}

String _warEndText(String key, gc.GameEvent e) {
  final sides = _warSides(e);
  return sides == null
      ? tr(key)
      : tr('${key}Between', {
          'a': realmName(sides.$1),
          'b': realmName(sides.$2),
        });
}

/// Start or end of a war that involves a human but none of [mySlots].
bool isForeignWarNews(gc.GameState state, gc.GameEvent e, Set<int> mySlots) {
  // Winter is left out: the result follows as its own event.
  const types = {'warDeclared', 'warWon', 'warDraw', 'peaceAgreed'};
  if (!types.contains(e.type)) return false;
  final sides = _warSides(e);
  if (sides == null) return false;
  final slots = {sides.$1, sides.$2};
  return slots.intersection(mySlots).isEmpty &&
      slots.any((s) => state.dynasty(s).status == gc.DynastyStatus.human);
}

/// All [events] in one dialog, so a player who returns after a while does
/// not have to close one per war.
Future<void> showWarNews(
  BuildContext context,
  List<gc.GameEvent> events,
) async {
  if (events.isEmpty) return;
  await _showDramaDialog(context, (
    Icons.gavel,
    EventTone.danger,
    tr('ev.warNewsTitle'),
    events.map(describeEvent).join('\n\n'),
  ));
}

/// Localized office noun ('Kaiser'/'Sultan') inserted as `{office}` into
/// coronation templates — the noun is identical in German and English.
String _officeName(Object? office) =>
    tr(office == 'kaiser' ? 'ev.officeKaiser' : 'ev.officeSultan');

/// Scrolling event feed with filters (my realm / wars / dynasty / world).
Future<void> showEventFeed(
  BuildContext context,
  GameController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _EventFeedSheet(controller: controller),
  );
}

class _EventFeedSheet extends StatefulWidget {
  const _EventFeedSheet({required this.controller});

  final GameController controller;

  @override
  State<_EventFeedSheet> createState() => _EventFeedSheetState();
}

/// Routine bookkeeping of OTHER realms — noise in the "Wichtig" filter.
const _routineTypes = {
  'tileClaimed',
  'buildingBuilt',
  'buildingDemolished',
  'goodsSold',
  'shipsSent',
  'shipsReturned',
  'shipBought',
  'shipColonized',
  'troopsRecruited',
  'soeldnerHired',
  'moneySent',
};

/// The default "Wichtig" filter: what the seated player actually cares
/// about. Drops the upkeep number wall (now the turn-start report),
/// other realms' routine map/economy management, and blow-by-blow war
/// detail that doesn't involve the player.
bool _isRelevant(gc.GameEvent e, int slot) {
  if (e.type == 'turnUpkeep') return false;
  if (e.slot != slot && _routineTypes.contains(e.type)) return false;
  if (e.type == 'battle' || e.type == 'peaceWish') return false;
  if (e.type == 'tileConquered' ||
      e.type == 'plunder' ||
      e.type == 'tileTransferred') {
    return e.slot == slot ||
        e.payload['from'] == slot ||
        e.payload['victim'] == slot;
  }
  return true;
}

class _EventFeedSheetState extends State<_EventFeedSheet> {
  String _filter = 'relevant';

  /// Empty filter: an icon and one sentence on what would appear here.
  Widget _empty(BuildContext context) {
    final (_, _, text, icon) = _filters.firstWhere((f) => f.$1 == _filter);
    final muted = context.pk.leinenSchwach;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: muted),
            const SizedBox(height: 12),
            Text(
              tr(text),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }

  // (filter value, label key, empty-state key, empty icon) — labels are
  // translated at build time. One word per filter, the same everywhere
  // ("Wichtig" … "Alle"; design review 2026-12-04).
  static const _filters = [
    (
      'relevant',
      'uxm.filterRelevant',
      'uxm.feedEmptyRelevant',
      Icons.star_outline,
    ),
    ('mine', 'uxm.filterMine', 'uxm.feedEmptyMine', Icons.home_outlined),
    ('wars', 'uxm.filterWars', 'uxm.feedEmptyWars', Icons.gavel),
    (
      'dynasty',
      'uxm.filterDynasty',
      'uxm.feedEmptyDynasty',
      Icons.people_outline,
    ),
    ('world', 'uxm.filterWorld', 'uxm.feedEmptyWorld', Icons.public),
    ('all', 'uxm.filterAll', 'uxm.feedEmptyAll', Icons.article_outlined),
  ];

  bool _matches(gc.GameEvent e, int slot) => switch (_filter) {
    'relevant' => _isRelevant(e, slot),
    'mine' => e.slot == slot,
    'wars' => _warTypes.contains(e.type),
    'dynasty' => _dynastyTypes.contains(e.type),
    'world' => _worldTypes.contains(e.type),
    _ => e.type != 'turnUpkeep',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slot = widget.controller.currentSlot;
    // Realms played by a human (the seated player or — online — a rival):
    // their events are highlighted so real players' moves stand out from the
    // AI's routine bookkeeping.
    final humanSlots = {
      for (final d in widget.controller.state.dynasties)
        if (d.status == gc.DynastyStatus.human) d.index,
    };
    final events = [
      for (final e in widget.controller.state.events)
        if (e.visibleTo(slot) && _matches(e, slot)) e,
    ];
    // Bounded, newest years first — but top-down WITHIN a year, so a
    // sequence (war declared → battle → war won) reads chronologically.
    final visible = events.length > 300
        ? events.sublist(events.length - 300)
        : events;
    final byYear = <int, List<gc.GameEvent>>{};
    for (final e in visible) {
      byYear.putIfAbsent(e.year, () => []).add(e);
    }
    final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            // Wrap, not a sideways scroll: every filter stays in sight.
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (value, label, _, _) in _filters)
                    ChoiceChip(
                      label: Text(tr(label)),
                      selected: _filter == value,
                      onSelected: (_) => setState(() => _filter = value),
                    ),
                ],
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? _empty(context)
                  : ListView(
                      children: [
                        for (final year in years) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                            child: Row(
                              children: [
                                Text(
                                  tr('ev.anno', {'year': year}),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Expanded(child: Divider()),
                              ],
                            ),
                          ),
                          for (final e in byYear[year]!)
                            EventRow(
                              event: e,
                              mine: {slot},
                              humanSlots: humanSlots,
                              state: widget.controller.visibleState,
                            ),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One feed line: type icon (colored for drama), the description, bold
/// text when the event concerns one of [mine], and a small person badge
/// highlighting events of OTHER human players (so real rivals' moves stand
/// out from the AI's bookkeeping, especially online).
class EventRow extends StatelessWidget {
  const EventRow({
    super.key,
    required this.event,
    required this.mine,
    required this.humanSlots,
    this.sideBar = true,
    this.state,
  });

  final gc.GameEvent event;
  final Set<int> mine;
  final Set<int> humanSlots;

  /// Names places in the line (the viewer's filtered state).
  final gc.GameState? state;

  /// Marks other human players with a bar too; off inside cards.
  final bool sideBar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, tone) = _eventStyle(event);
    final isMine = mine.contains(event.slot);
    final otherHuman =
        !isMine && event.slot >= 1 && humanSlots.contains(event.slot);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: otherHuman && sideBar
          ? BoxDecoration(
              border: Border(
                left: BorderSide(color: theme.colorScheme.primary, width: 3),
              ),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: toneColor(context, tone)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              describeEvent(event, state: state),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: (isMine || otherHuman) ? FontWeight.w600 : null,
              ),
            ),
          ),
          if (otherHuman)
            Padding(
              padding: const EdgeInsets.only(left: 6, top: 1),
              child: Icon(
                Icons.person,
                size: 14,
                color: theme.colorScheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}

/// The [limit] most important events since the last turn of the player
/// holding [mine], oldest first. News about the own realms outranks news
/// about other players, and those outrank the computer realms.
List<gc.GameEvent> importantEvents(
  gc.GameState state,
  Set<int> mine, {
  required int limit,
}) {
  // A player with several realms plays them one after another: the latest
  // end of turn counts.
  var baseline = 0;
  for (final slot in mine) {
    final seen = state.recapBaselines[slot] ?? 0;
    if (seen > baseline) baseline = seen;
  }
  int rank(gc.GameEvent e) {
    final sides = _warSides(e);
    final involved = {
      e.slot,
      ?sides?.$1,
      ?sides?.$2,
      ?(e.payload['targetSlot'] as int?),
    };
    final own = involved.any(mine.contains);
    final human = involved.any(
      (s) =>
          s >= 1 &&
          s <= state.realmCount &&
          state.dynasty(s).status == gc.DynastyStatus.human,
    );
    final big = mine.any((s) => _isHeadline(e, s) || _popupWorthy(e, s));
    return (big ? 4 : 0) + (own ? 2 : 0) + (human ? 1 : 0);
  }

  final fresh = <(int, gc.GameEvent)>[];
  for (var i = 0; i < state.events.length; i++) {
    final e = state.events[i];
    if (state.prunedEventCount + i < baseline) continue;
    if (!mine.any(e.visibleTo)) continue;
    if (_warDetailTypes.contains(e.type)) continue;
    if (!mine.any((s) => _isRelevant(e, s))) continue;
    fresh.add((i, e));
  }
  // Equal rank: the newest first.
  fresh.sort((a, b) {
    final byRank = rank(b.$2).compareTo(rank(a.$2));
    return byRank != 0 ? byRank : b.$1.compareTo(a.$1);
  });
  final top = fresh.take(limit).toList()..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, e) in top) e];
}

/// Blow-by-blow war detail — the recap only shows the result
/// (warWon/warDraw/winterEndsWar/rulerCaptured); the full feed keeps all.
const _warDetailTypes = {
  'battle',
  'tileConquered',
  'plunder',
  'peaceWish',
  'capitalHeld',
};

/// Rare, personal drama that gets its own popup at turn start (the recap
/// card then skips it): an assassination hitting your dynasty, the fate
/// of assassins YOU sent, your coronation.
bool _popupWorthy(gc.GameEvent e, int slot) => switch (e.type) {
  'assassination' => e.slot == slot,
  // The sponsor's own confirmation (owner-visible only anyway).
  'assassinationSucceeded' => e.slot == slot,
  'assassinationFailed' => e.slot == slot || e.payload['sponsorSlot'] == slot,
  // A coronation is table-wide news: EVERY player gets the popup (the
  // reported gap: observers learned a Kaiserwahl's outcome only from the
  // dynasty screen), the winner a personal one.
  'crowned' => true,
  // So is his fall.
  'kaiserDeposed' => true,
  'outlawed' => e.slot == slot,
  // Your house inherited whole realms — easy to miss as a feed line.
  'realmInherited' => e.slot == slot,
  // A human player losing their whole realm (or their ruler captured) is a
  // story-worthy event the whole table should see as a strong popup — and
  // the victim themselves above all.
  'realmOverrun' => e.payload['human'] == true,
  'rulerCaptured' => e.payload['loserHuman'] == true,
  // A human player voluntarily handing their whole realm to a foreign
  // ruler reshapes the map — the whole table should be told.
  'realmTransferred' => e.payload['human'] == true,
  // A human player losing CONTROL of a realm without losing the land —
  // popularity coup, foreclosure, succession crisis, inheritance to a
  // foreign house. Reported gap (2026-07-13): a player's realm silently
  // flipped to the AI and they "never got told why" — these popups are
  // that answer, for the victim above all.
  'internalStrife' => e.payload['human'] == true,
  // Removed from the rules on 2026-12-03; running games still hold such events.
  'peasantRevolt' => e.slot == slot,
  'bankruptcy' => e.payload['human'] == true,
  'islamicSuccessionCrisis' => e.payload['human'] == true,
  'dynastyExtinct' => e.payload['human'] == true,
  'seatLost' => true, // only ever emitted for a human seat's loss
  // An idle player replaced by the AI — the whole table should be told.
  'playerKicked' => true,
  // The answer of a player to the own marriage proposal (an AI answers on
  // the spot): proposals to people wait out of sight otherwise.
  'wedding' => e.payload['consented'] == true && e.slot == slot,
  'marriageRejected' => e.payload['proposerSlot'] == slot && e.slot != slot,
  _ => false,
};

/// Big news rendered as styled headline rows at the top of the recap.
bool _isHeadline(gc.GameEvent e, int slot) => switch (e.type) {
  'warDeclared' ||
  'rulerCaptured' ||
  'warWon' ||
  'warDraw' ||
  'peaceAgreed' ||
  'crowned' ||
  'kaiserDeposed' ||
  'depositionDemanded' ||
  'depositionFailed' ||
  'landfriedenProclaimed' ||
  'landfriedenBroken' ||
  'outlawed' ||
  'reformation' ||
  'ottomanInvasion' ||
  'assassination' ||
  'assassinationFailed' ||
  'totalExtinction' ||
  'realmInherited' ||
  'realmTransferred' ||
  'playerKicked' => true,
  // The finalists of the coming election, a year ahead: time to negotiate.
  'electionStarted' => e.payload['votingYear'] != null,
  // Only for whoever gains or loses by it.
  'favouritesSet' =>
    (e.payload['shares'] as Map)['$slot'] !=
        (e.payload['before'] as Map)['$slot'],
  'realmOverrun' => e.slot == slot,
  // Caught foreign spies confessed the sponsor — big news for the realm
  // they were caught in.
  'missionFailed' =>
    e.payload['targetSlot'] == slot && (e.payload['caught'] as int? ?? 0) > 0,
  'earthquake' ||
  'disease' ||
  'bankruptcy' ||
  'debtWarning' ||
  'internalStrife' ||
  'peasantRevolt' ||
  'realmsMerged' ||
  'dynastyExtinct' ||
  'seatLost' ||
  'islamicSuccessionCrisis' => e.slot == slot,
  _ => false,
};

/// Icon + signal tone per event type — drama gets a token color, routine
/// events the muted text color ([EventTone.neutral]).
(IconData, EventTone) _eventStyle(gc.GameEvent e) => switch (e.type) {
  'warDeclared' => (Icons.gavel, EventTone.danger),
  'rulerCaptured' => (Icons.lock, EventTone.danger),
  'capitalHeld' => (Icons.flag, EventTone.danger),
  'warWon' => (Icons.emoji_events, EventTone.dignity),
  'warDraw' ||
  'peaceAgreed' ||
  'winterEndsWar' => (Icons.handshake, EventTone.gain),
  'peaceWish' => (Icons.handshake, EventTone.neutral),
  'peaceDeclined' => (Icons.handshake, EventTone.danger),
  'battle' => (Icons.shield, EventTone.neutral),
  'tileConquered' => (Icons.flag_circle, EventTone.danger),
  'plunder' => (Icons.local_fire_department, EventTone.danger),
  'claimPaidOut' => (Icons.payments, EventTone.dignity),
  'realmOverrun' => (Icons.public_off, EventTone.danger),
  'crowned' => (Icons.emoji_events, EventTone.dignity),
  'electionStarted' ||
  'depositionDemanded' ||
  'depositionFailed' ||
  'electionTie' ||
  'interregnum' ||
  'newKurfuerst' ||
  'kurfuerstStripped' => (Icons.how_to_vote, EventTone.info),
  'landfriedenProclaimed' ||
  'landfriedenEnded' ||
  'breachPardoned' => (Icons.handshake, EventTone.info),
  'landfriedenBroken' || 'outlawed' => (Icons.gavel, EventTone.danger),
  'favouritesSet' => (Icons.pie_chart_outline, EventTone.info),
  'favouritePaid' => (Icons.payments, EventTone.gain),
  'bribeReceived' => (Icons.payments, EventTone.info),
  'reformation' ||
  'religionChanged' ||
  'dynastyConverted' => (Icons.church, EventTone.info),
  'ottomanInvasion' => (Icons.warning, EventTone.danger),
  'janissariesDisbanded' => (Icons.group_off, EventTone.neutral),
  'assassination' => (Icons.dangerous, EventTone.danger),
  'assassinationSucceeded' => (Icons.dangerous, EventTone.gain),
  'assassinationFailed' => (Icons.report, EventTone.danger),
  'assassinsDispatched' => (Icons.visibility_off, EventTone.neutral),
  'intelGathered' || 'missionFailed' => (Icons.visibility, EventTone.info),
  'earthquake' => (Icons.warning_amber, EventTone.danger),
  'disease' => (Icons.coronavirus, EventTone.danger),
  'bankruptcy' => (Icons.money_off, EventTone.danger),
  'debtWarning' => (Icons.warning_amber, EventTone.danger),
  'internalStrife' => (Icons.local_fire_department, EventTone.danger),
  'peasantRevolt' => (Icons.local_fire_department, EventTone.danger),
  'realmsMerged' => (Icons.merge_type, EventTone.gain),
  'realmTransferred' => (Icons.card_giftcard, EventTone.gain),
  'tileTransferred' => (Icons.swap_horiz, EventTone.gain),
  'dynastyExtinct' ||
  'totalExtinction' => (Icons.heart_broken, EventTone.neutral),
  'realmInherited' => (Icons.account_balance, EventTone.dignity),
  'seatLost' => (Icons.account_balance, EventTone.danger),
  'wedding' => (Icons.favorite, EventTone.gain),
  'forcedMarriage' => (Icons.favorite, EventTone.danger),
  'marriageRejected' || 'divorce' => (Icons.heart_broken, EventTone.neutral),
  'birth' => (Icons.child_care, EventTone.gain),
  'personDied' || 'officeHolderDied' => (Icons.church, EventTone.neutral),
  'execution' ||
  'forcedAbdication' ||
  'kaiserDeposed' => (Icons.dangerous, EventTone.danger),
  'succession' ||
  'islamicSuccessionCrisis' => (Icons.account_balance, EventTone.info),
  'titlePromoted' => (Icons.military_tech, EventTone.dignity),
  'capitalRelocated' ||
  'capitalReseated' => (Icons.location_city, EventTone.neutral),
  'capitalLost' => (Icons.location_off, EventTone.danger),
  'townFounded' || 'townPromoted' => (Icons.home_work, EventTone.gain),
  'townDied' => (Icons.home_work, EventTone.neutral),
  'troopsRecruited' ||
  'soeldnerHired' ||
  'troopsTransferred' ||
  'troopsReceived' ||
  'troopsReturned' ||
  'fieldCampBrokenUp' => (Icons.shield, EventTone.neutral),
  'goodsSold' ||
  'moneySent' ||
  'shipsReturned' ||
  'merchantFounder' => (Icons.storefront, EventTone.neutral),
  'shipBought' ||
  'shipColonized' ||
  'shipsSent' => (Icons.sailing, EventTone.neutral),
  'gameWon' => (Icons.emoji_events, EventTone.dignity),
  'gameDraw' || 'humansDefeated' => (Icons.history_edu, EventTone.neutral),
  'playerLeft' || 'playerKicked' => (Icons.person_off, EventTone.neutral),
  _ => (Icons.campaign, EventTone.neutral),
};

/// Title/body/style for a drama popup, or null when the event is not
/// popup-worthy for [slot]. Shared by the turn-start popups and the online
/// out-of-turn surfacing (both via [showDramaPopupsFor]).
(IconData, EventTone, String, String)? _dramaContent(gc.GameEvent e, int slot) {
  if (!_popupWorthy(e, slot)) return null;
  final p = e.payload;
  return switch (e.type) {
    'assassination' => (
      Icons.dangerous,
      EventTone.danger,
      tr('ev.dramaAssassinationTitle'),
      tr('ev.dramaAssassinationBody', {'victim': p['victim']}),
    ),
    'assassinationSucceeded' => (
      Icons.dangerous,
      EventTone.gain,
      tr('ev.dramaAssassinationSucceededTitle'),
      tr('ev.dramaAssassinationSucceededBody', {
        'victim': p['victim'],
        'target': realmName(p['targetSlot'] as int? ?? 0),
      }),
    ),
    'assassinationFailed' when e.slot == slot => (
      Icons.report,
      EventTone.danger,
      tr('ev.dramaAssassinationFoiledTitle'),
      (p['caught'] as int? ?? 0) > 0
          ? tr('ev.dramaAssassinationFoiledBodyCaught', {
              'victim': p['victim'],
              'sponsor': realmName(p['sponsorSlot'] as int),
            })
          : tr('ev.dramaAssassinationFoiledBody', {'victim': p['victim']}),
    ),
    'assassinationFailed' => (
      Icons.report,
      EventTone.danger,
      tr('ev.dramaAssassinationFailedTitle'),
      tr(
        (p['caught'] as int? ?? 0) > 0
            ? 'ev.dramaAssassinationFailedBodyCaught'
            : 'ev.dramaAssassinationFailedBody',
        {'victim': p['victim']},
      ),
    ),
    'crowned' when e.slot == slot => (
      Icons.emoji_events,
      EventTone.dignity,
      tr('ev.dramaCrownedYouTitle', {'office': _officeName(p['office'])}),
      tr(
            p['acclaimed'] == true
                ? 'ev.dramaCrownedYouBodyAcclaimed'
                : 'ev.dramaCrownedYouBody',
            {'name': p['name'], 'office': _officeName(p['office'])},
          ) +
          _votesLine(p),
    ),
    'crowned' => (
      Icons.emoji_events,
      EventTone.dignity,
      tr('ev.dramaCrownedOtherTitle', {'office': _officeName(p['office'])}),
      tr(
            p['acclaimed'] == true
                ? 'ev.dramaCrownedOtherBodyAcclaimed'
                : 'ev.dramaCrownedOtherBody',
            {
              'name': p['name'],
              'realm': realmName(e.slot),
              'office': _officeName(p['office']),
            },
          ) +
          _votesLine(p),
    ),
    'kaiserDeposed' => (
      Icons.gavel,
      EventTone.danger,
      tr(
        e.slot == slot
            ? 'ev.dramaDeposedYouTitle'
            : 'ev.dramaDeposedOtherTitle',
      ),
      tr(
            e.slot == slot
                ? 'ev.dramaDeposedYouBody'
                : 'ev.dramaDeposedOtherBody',
            {'name': p['name'], 'realm': realmName(e.slot)},
          ) +
          _votesLine(p),
    ),
    'outlawed' => (
      Icons.gavel,
      EventTone.danger,
      tr('ev.dramaOutlawedTitle'),
      tr('ev.dramaOutlawedBody', {'name': p['name'], 'until': p['until']}),
    ),
    'wedding' => (
      Icons.favorite,
      EventTone.gain,
      tr('ev.dramaProposalAcceptedTitle'),
      tr('ev.dramaProposalAcceptedBody', {'a': p['a'], 'b': p['b']}),
    ),
    'marriageRejected' when p['reason'] != 'invalid' && p['target'] != null => (
      Icons.heart_broken,
      EventTone.neutral,
      tr('ev.dramaProposalRejectedTitle'),
      tr('ev.dramaProposalRejectedBody', {
        'proposer': p['proposer'],
        'target': p['target'],
        'realm': realmName(e.slot),
      }),
    ),
    'marriageRejected' => (
      Icons.heart_broken,
      EventTone.neutral,
      tr('ev.dramaProposalRejectedTitle'),
      describeEvent(e),
    ),
    'realmInherited' => (
      Icons.account_balance,
      EventTone.dignity,
      tr('ev.dramaInheritanceTitle'),
      tr('ev.dramaInheritanceBody', {
        'deceased': p['deceased'],
        'heir': p['heir'],
        'realms': ((p['slots'] as List?) ?? const [])
            .map((s) => realmName(s as int))
            .join(', '),
      }),
    ),
    'realmOverrun' when e.slot == slot => (
      Icons.public_off,
      EventTone.danger,
      tr('ev.dramaRealmLostTitle'),
      tr('ev.dramaRealmOverrunYouBody'),
    ),
    'realmOverrun' => (
      Icons.public_off,
      EventTone.danger,
      tr('ev.dramaRealmFallenTitle'),
      tr('ev.dramaRealmOverrunOtherBody', {'realm': realmName(e.slot)}),
    ),
    'rulerCaptured' => (
      Icons.lock,
      EventTone.danger,
      tr('ev.dramaRulerCapturedTitle'),
      tr(
        p['ruler'] == null
            ? 'ev.dramaRulerCapturedBody'
            : 'ev.dramaRulerCapturedBodyNamed',
        {
          'realm': realmName(e.slot),
          'loser': realmName(p['loserSlot'] as int),
          'ruler': p['ruler'],
        },
      ),
    ),
    'internalStrife' when e.slot == slot => (
      Icons.local_fire_department,
      EventTone.danger,
      tr('ev.dramaRealmLostTitle'),
      tr('ev.dramaInternalStrifeYouBody', {
        'realm': realmName(e.slot),
        'newRuler': p['newRuler'],
      }),
    ),
    'internalStrife' => (
      Icons.local_fire_department,
      EventTone.danger,
      tr('ev.dramaInternalStrifeTitle'),
      tr('ev.dramaInternalStrifeOtherBody', {
        'realm': realmName(e.slot),
        'newRuler': p['newRuler'],
      }),
    ),
    'peasantRevolt' => (
      Icons.local_fire_department,
      EventTone.danger,
      tr('ev.dramaPeasantRevoltTitle'),
      tr('ev.dramaPeasantRevoltBody', {
        'men': p['men'],
        'people': p['people'],
        'taler': p['taler'],
      }),
    ),
    'bankruptcy' when e.slot == slot => (
      Icons.money_off,
      EventTone.danger,
      tr('ev.dramaRealmLostTitle'),
      tr('ev.dramaBankruptcyYouBody', {
        'realm': realmName(e.slot),
        'debt': p['debt'],
      }),
    ),
    'bankruptcy' => (
      Icons.money_off,
      EventTone.danger,
      tr('ev.dramaBankruptcyTitle'),
      tr('ev.dramaBankruptcyOtherBody', {
        'realm': realmName(e.slot),
        'debt': p['debt'],
      }),
    ),
    'islamicSuccessionCrisis' when e.slot == slot => (
      Icons.account_balance,
      EventTone.danger,
      tr('ev.dramaRealmLostTitle'),
      tr('ev.dramaIslamicCrisisYouBody', {
        'realm': realmName(e.slot),
        'heir': p['heir'],
      }),
    ),
    'islamicSuccessionCrisis' => (
      Icons.account_balance,
      EventTone.danger,
      tr('ev.dramaIslamicCrisisTitle'),
      tr('ev.dramaIslamicCrisisOtherBody', {
        'realm': realmName(e.slot),
        'heir': p['heir'],
      }),
    ),
    'seatLost' when e.slot == slot => (
      Icons.account_balance,
      EventTone.danger,
      tr('ev.dramaRealmLostTitle'),
      tr(
        p['heir'] == null
            ? 'ev.dramaSeatLostYouBody'
            : 'ev.dramaSeatLostYouBodyHeir',
        {'realm': realmName(e.slot), 'heir': p['heir']},
      ),
    ),
    'seatLost' => (
      Icons.account_balance,
      EventTone.danger,
      tr('ev.dramaSeatLostOtherTitle'),
      tr(
        p['heir'] == null
            ? 'ev.dramaSeatLostOtherBody'
            : 'ev.dramaSeatLostOtherBodyHeir',
        {'realm': realmName(e.slot), 'heir': p['heir']},
      ),
    ),
    'playerKicked' => (
      Icons.person_off,
      EventTone.neutral,
      tr('ev.dramaPlayerKickedTitle'),
      tr('ev.dramaPlayerKickedBody', {'realm': realmName(e.slot)}),
    ),
    _ => (
      Icons.campaign,
      EventTone.neutral,
      tr('ev.dramaDefaultTitle'),
      describeEvent(e),
    ),
  };
}

Future<void> _showDramaDialog(
  BuildContext context,
  (IconData, EventTone, String, String) c,
) async {
  final (icon, tone, title, body) = c;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Row(
        children: [
          Icon(icon, color: toneColor(context, tone)),
          const SizedBox(width: 8),
          Expanded(child: Text(title)),
        ],
      ),
      content: Text(body),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('ev.continue')),
        ),
      ],
    ),
  );
}

/// Whether [e] is drama for [slot] (a popup on its own, or a row in the
/// turn report's drama section).
bool isDrama(gc.GameEvent e, int slot) => _dramaContent(e, slot) != null;

/// The drama of [events] as report rows (design 2026-12-04: the turn
/// report carries them instead of one popup each): symbol, title, body.
List<Widget> dramaRows(
  BuildContext context,
  Iterable<gc.GameEvent> events,
  int slot,
) {
  final theme = Theme.of(context);
  return [
    for (final e in events)
      if (_dramaContent(e, slot) case (
        final icon,
        final tone,
        final title,
        final body,
      ))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: toneColor(context, tone), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(body, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
  ];
}

/// Shows drama popups for an explicit event list — used by the online
/// waiting screen to surface strong events (a coronation, a player losing
/// their land) as they happen, even out of the player's own turn.
Future<void> showDramaPopupsFor(
  BuildContext context,
  Iterable<gc.GameEvent> events,
  int slot,
) async {
  for (final e in events) {
    if (!context.mounted) return;
    final content = _dramaContent(e, slot);
    if (content == null) continue;
    await _showDramaDialog(context, content);
  }
}

/// Computer houses' family news: one plain line each, below the world's
/// other news — with 30 dynasties they would otherwise bury it.
const _familyTypes = {'wedding', 'birth'};

/// The turn-start recap, sorted for reading: the player's own news first,
/// then the other human players' news, then the world's headlines and
/// remaining lines (oldest first), and computer houses' weddings and
/// births last.
class RecapSections {
  const RecapSections({
    required this.own,
    this.players = const [],
    required this.headlines,
    required this.rest,
    this.family = const [],
  });

  final List<gc.GameEvent> own;

  /// News of the other human seats (hot-seat or online).
  final List<gc.GameEvent> players;
  final List<gc.GameEvent> headlines;
  final List<gc.GameEvent> rest;

  /// Weddings and births of computer houses.
  final List<gc.GameEvent> family;

  bool get isEmpty =>
      own.isEmpty &&
      players.isEmpty &&
      headlines.isEmpty &&
      rest.isEmpty &&
      family.isEmpty;
}

/// Splits [events] (the unseen recap of [slot]) into [RecapSections].
/// Upkeep lines, war details, other realms' routine management and
/// popup-worthy drama (shown as its own dialog) are left out, as are the
/// events in [skip] — the turn report already gives them their own row.
RecapSections recapSections(
  gc.GameState state,
  Iterable<gc.GameEvent> events,
  int slot, {
  Set<gc.GameEvent> skip = const {},
}) {
  final recap = [
    for (final e in events)
      if (!skip.contains(e) &&
          !_warDetailTypes.contains(e.type) &&
          !_popupWorthy(e, slot) &&
          _isRelevant(e, slot))
        e,
  ];
  // A wedding belongs to a house when either partner is from it, a war's
  // end to the realms that fought it (world-level event naming its sides,
  // online test 2026-12-04).
  bool involves(gc.GameEvent e, bool Function(int? slot) test) {
    if (test(e.slot) || e.participants.any(test)) return true;
    for (final key in const ['aId', 'bId']) {
      final id = e.payload[key] as int?;
      if (id != null && test(state.person(id)?.dynasty)) return true;
    }
    return false;
  }

  bool otherHuman(int? s) =>
      s != null &&
      s != slot &&
      s >= 1 &&
      s <= state.realmCount &&
      state.dynasty(s).status == gc.DynastyStatus.human;

  // Keeps the newest N when the recap overflows, still oldest first —
  // "A erklärt Krieg → A gewinnt" must read downward.
  List<gc.GameEvent> newest(Iterable<gc.GameEvent> list, int n) {
    final all = list.toList();
    return all.length <= n ? all : all.sublist(all.length - n);
  }

  final own = recap.where((e) => involves(e, (s) => s == slot));
  final notOwn = recap.where((e) => !involves(e, (s) => s == slot));
  final players = notOwn.where((e) => involves(e, otherHuman));
  final world = notOwn.where((e) => !involves(e, otherHuman));
  final news = world.where((e) => !_familyTypes.contains(e.type));
  return RecapSections(
    own: newest(own, 30),
    players: newest(players, 30),
    headlines: newest(news.where((e) => _isHeadline(e, slot)), 10),
    rest: newest(news.where((e) => !_isHeadline(e, slot)), 30),
    family: newest(world.where((e) => _familyTypes.contains(e.type)), 30),
  );
}

/// Whether [e] is big news for [slot] — a styled headline row.
bool isHeadlineFor(gc.GameEvent e, int slot) => _isHeadline(e, slot);

/// Event types that cost a realm, its ruler or its throne.
const _lossTypes = {
  'realmOverrun',
  'internalStrife',
  'bankruptcy',
  'islamicSuccessionCrisis',
  'seatLost',
  'dynastyExtinct',
  'rulerCaptured',
  'assassination',
  'peasantRevolt',
  'capitalLost',
  'execution',
  'forcedAbdication',
  'kaiserDeposed',
  'disease',
  'earthquake',
};

/// How grave [e] is for [slot], for the turn report's "Wichtig" block
/// (design 2026-12-04: at most three, gravest first). 0 = routine,
/// 1 = big news of others, 2 = big news of the own realm, 3 = a loss of
/// the own realm.
int reportSeverity(gc.GameEvent e, int slot) {
  if (!_popupWorthy(e, slot) && !_isHeadline(e, slot)) return 0;
  final own =
      e.slot == slot ||
      e.participants.contains(slot) ||
      e.payload['loserSlot'] == slot ||
      e.payload['targetSlot'] == slot ||
      e.payload['victim'] == slot;
  if (!own) return 1;
  return _lossTypes.contains(e.type) ? 3 : 2;
}

/// One recap line: big news with its icon and in bold, the rest plain.
Widget recapEventRow(
  BuildContext context,
  gc.GameEvent e,
  int slot, {
  gc.GameState? state,
}) {
  final theme = Theme.of(context);
  final text = '${e.year}: ${describeEvent(e, state: state)}';
  if (!_isHeadline(e, slot)) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(text),
    );
  }
  final (icon, tone) = _eventStyle(e);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: toneColor(context, tone), size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium!.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

/// How many lines "Aus aller Welt" holds.
int worldNewsCount(RecapSections sections) =>
    sections.headlines.length + sections.rest.length + sections.family.length;

/// The rows of "Aus aller Welt": headlines, then the remaining lines, then
/// computer houses' weddings and births under a small heading of their own.
List<Widget> worldNewsRows(
  BuildContext context,
  RecapSections sections,
  int slot, {
  gc.GameState? state,
}) {
  final theme = Theme.of(context);
  final muted = theme.textTheme.bodyMedium?.copyWith(
    color: theme.colorScheme.onSurfaceVariant,
  );
  return [
    for (final e in sections.headlines)
      recapEventRow(context, e, slot, state: state),
    if (sections.headlines.isNotEmpty && sections.rest.isNotEmpty)
      const Divider(height: 16),
    for (final e in sections.rest)
      recapEventRow(context, e, slot, state: state),
    if (sections.family.isNotEmpty) ...[
      Padding(
        padding: EdgeInsets.only(
          top: sections.headlines.isEmpty && sections.rest.isEmpty ? 0 : 8,
          bottom: 2,
        ),
        child: Text(
          tr('ev.recapOtherHouses'),
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      for (final e in sections.family)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            '${e.year}: ${describeEvent(e, state: state)}',
            style: muted,
          ),
        ),
    ],
  ];
}

/// The rows of the other human players' news.
List<Widget> playerNewsRows(
  BuildContext context,
  RecapSections sections,
  int slot, {
  gc.GameState? state,
}) => [
  for (final e in sections.players)
    recapEventRow(context, e, slot, state: state),
];

/// The rows of [sections] for a dialog list: a heading per section, big
/// news as styled headline rows, routine lines plain.
List<Widget> recapRows(
  BuildContext context,
  RecapSections sections,
  int slot, {
  gc.GameState? state,
}) {
  final theme = Theme.of(context);
  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 2),
    child: Text(text, style: theme.textTheme.titleSmall),
  );
  return [
    if (sections.own.isNotEmpty) ...[
      heading(tr('ev.recapOwn')),
      for (final e in sections.own)
        recapEventRow(context, e, slot, state: state),
    ],
    if (sections.players.isNotEmpty) ...[
      heading(tr('ev.recapPlayers')),
      ...playerNewsRows(context, sections, slot, state: state),
    ],
    if (worldNewsCount(sections) > 0) heading(tr('ev.recapWorld')),
    ...worldNewsRows(context, sections, slot, state: state),
  ];
}

/// The "since your last turn" recap card on its own, for a turn without a
/// turn report — [showRecapAndDecisions] normally folds the recap into the
/// report. On parchment like every report.
Future<void> showRecapCard(
  BuildContext context,
  GameController controller,
  int slot,
) async {
  final sections = recapSections(
    controller.state,
    controller.recapFor(slot),
    slot,
  );
  controller.markRecapSeen(slot);
  if (sections.isEmpty) return;
  final parchment = pkParchmentTheme(Theme.of(context));
  await showDialog<void>(
    context: context,
    builder: (context) => Theme(
      data: parchment,
      child: Builder(
        builder: (context) => AlertDialog(
          title: Text(tr('eventFeed')),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: recapRows(
                context,
                sections,
                slot,
                state: controller.visibleState,
              ),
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
