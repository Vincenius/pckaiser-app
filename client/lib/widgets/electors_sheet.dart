import 'package:game_core/game_core.dart' as gc;
import 'package:material_ui/material_ui.dart';

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import 'confirm_dialog.dart';
import 'elector_gift_dialog.dart';
import 'favourites_dialog.dart';
import 'event_feed.dart' show describeEvent, showDramaPopupsFor;
import 'menu_sheet.dart';
import 'realm_shield.dart';
import 'toast_stack.dart';

/// Dynastie → "Kaiser und Kurfürsten": who reigns, who votes, what is being
/// voted on, and the electors' right to demand the Kaiser's deposition.
void showElectors(BuildContext context, GameController controller) {
  final slot = controller.currentSlot;
  final state = controller.visibleState;
  final rulerId = controller.currentRealm.rulerId;
  final election = state.activeElection;
  final deposition = gc.openDeposition(state);

  Widget person(int id, {required bool emphasized}) {
    final p = state.persons[id];
    final home = gc.realmRuledBy(state, id)?.slot ?? p?.dynasty;
    return MenuRow(
      leading: home == null
          ? null
          : RealmShield.of(home, state: state, width: 28),
      icon: home == null ? Icons.person : null,
      title: p?.name ?? '?',
      subtitle: home == null ? null : realmName(home),
      chips: [
        if (emphasized) tr('uxm.chipYou'),
        if (id == state.kaiserId) tr('menus.kaiser'),
      ],
    );
  }

  String finalist(int id) => tr('uxm.nameOfRealm', {
    'name': state.persons[id]?.name ?? '?',
    'realm': realmName(
      gc.realmRuledBy(state, id)?.slot ?? state.persons[id]?.dynasty ?? 0,
    ),
  });

  showMenuSheet<void>(
    context,
    builder: (sheetContext) => MenuSheet(
      title: tr('uxm.electorsTitle'),
      children: [
        MenuGroupHeader(tr('menus.kaiser')),
        if (state.kaiserId case final kaiserId?)
          person(kaiserId, emphasized: kaiserId == rulerId)
        else
          MenuRow(icon: Icons.chair_alt_outlined, title: tr('uxm.throneEmpty')),
        if (election != null && gc.isNegotiating(state, election)) ...[
          MenuHint(
            tr(
              election.office == gc.Office.kaiser
                  ? 'uxm.negotiationKaiser'
                  : 'uxm.negotiationSultan',
              {
                'year': election.votingYear,
                'a': finalist(election.finalistIds.first),
                'b': finalist(election.finalistIds.last),
              },
            ),
            icon: Icons.how_to_vote,
          ),
          if (election.finalistIds.contains(rulerId))
            MenuHint(tr('uxm.negotiationYou')),
        ],
        if (deposition != null)
          MenuHint(tr('uxm.depositionRunning'), icon: Icons.how_to_vote),
        // Only electors have this right, and the Kaiser does not use it
        // against himself.
        if (!state.isClassic &&
            state.kurfuerstenIds.contains(rulerId) &&
            state.kaiserId != rulerId)
          MenuRow(
            icon: Icons.gavel,
            title: tr('uxm.demandDeposition'),
            subtitle: tr('uxm.demandDepositionSubtitle'),
            destructive: true,
            disabledReason: gc.depositionBlocker(state, slot),
            onTap: () {
              Navigator.pop(sheetContext);
              _demandDeposition(context, controller);
            },
          ),
        if (!state.isClassic && state.kaiserId != null) ...[
          MenuGroupHeader(tr('uxm.favourites')),
          if (state.kaiserId == rulerId)
            MenuRow(
              icon: Icons.pie_chart_outline,
              title: tr('uxm.favouritesEdit'),
              subtitle: tr('uxm.favouritesEditSubtitle'),
              onTap: () {
                Navigator.pop(sheetContext);
                _chooseFavourites(context, controller);
              },
            ),
          ..._favouriteRows(state, slot),
          MenuGroupHeader(tr('uxm.landfrieden')),
          ..._landfriedenRows(state),
          if (state.kaiserId == rulerId)
            MenuRow(
              icon: Icons.handshake,
              title: tr('uxm.landfriedenProclaim'),
              subtitle: tr('uxm.landfriedenProclaimSubtitle', {
                'years': gc.landfriedenYears,
                'pop': gc.landfriedenPopularityCost,
              }),
              disabledReason: gc.landfriedenBlocker(
                controller.state,
                controller.currentRealm,
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _proclaimLandfrieden(context, controller);
              },
            ),
        ],
        MenuGroupHeader(
          tr('uxm.electorSeats', {
            'n': state.kurfuerstenIds.length,
            'cap': gc.World.kurfuerstSeats,
          }),
        ),
        for (final id in state.kurfuerstenIds)
          person(id, emphasized: id == rulerId),
      ],
    ),
  );
}

/// Who gets which share, this year and from the next on.
List<Widget> _favouriteRows(gc.GameState state, int slot) {
  final now = gc.currentFavourites(state)?.shares ?? const <int, int>{};
  final next = gc.decidedShares(state);
  final slots = {...now.keys, ...next.keys}.toList()
    ..sort((a, b) => (next[b] ?? 0).compareTo(next[a] ?? 0));
  return [
    if (slots.isEmpty) MenuHint(tr('uxm.favouritesNone')),
    for (final s in slots)
      MenuRow(
        leading: RealmShield.of(s, state: state, width: 28),
        title: realmName(s),
        subtitle: [
          if (now[s] != next[s])
            tr('uxm.favouriteFrom', {'year': state.year + 1}),
          if (state.realm(s).rulerId case final id?
              when gc.favouriteTaler(state, id) > 0)
            tr('uxm.favouriteReceived', {
              'years': gc.favouriteMemoryYears,
              'n': gc.favouriteTaler(state, id),
            }),
        ].join('\n'),
        value: now[s] == next[s]
            ? tr('uxm.favouriteShare', {'percent': now[s]})
            : tr('uxm.favouriteShareChange', {
                'before': now[s] ?? 0,
                'percent': next[s] ?? 0,
              }),
        chips: [if (s == slot) tr('uxm.chipYou')],
      ),
  ];
}

/// Whether the Landfrieden holds, and who is outlawed.
List<Widget> _landfriedenRows(gc.GameState state) {
  final l = gc.currentLandfrieden(state);
  return [
    MenuHint(
      l == null || state.year > l.lastYear
          ? tr('uxm.landfriedenNone')
          : tr(
              gc.landfriedenInForce(state)
                  ? 'uxm.landfriedenNow'
                  : 'uxm.landfriedenAhead',
              {'from': l.firstYear, 'until': l.lastYear},
            ),
    ),
    for (final s in l?.outlaws.keys ?? const <int>[])
      if (gc.outlawedUntil(state, s) case final until?)
        MenuRow(
          leading: RealmShield.of(s, state: state, width: 28),
          title: realmName(s),
          subtitle: tr('uxm.outlawUntil', {'year': until}),
        ),
  ];
}

Future<void> _proclaimLandfrieden(
  BuildContext context,
  GameController controller,
) async {
  final year = controller.state.year;
  final sure = await confirmAction(
    context,
    title: tr('uxm.landfriedenProclaim'),
    body: tr('uxm.landfriedenConfirm', {
      'from': year + 1,
      'until': year + gc.landfriedenYears,
      'next': year + gc.landfriedenYears + 1 + gc.landfriedenPauseYears,
      'pop': gc.landfriedenPopularityCost,
    }),
    confirmLabel: tr('uxm.landfriedenProclaim'),
  );
  if (!sure) return;
  try {
    final result = await controller.applyIrreversible(
      gc.ProclaimLandfrieden(slot: controller.currentSlot),
    );
    if (context.mounted && result.events.isNotEmpty) {
      showGameToast(context, describeEvent(result.events.first));
    }
  } on gc.ActionException catch (e) {
    if (context.mounted) showGameToast(context, e.message);
  }
}

Future<void> _chooseFavourites(
  BuildContext context,
  GameController controller,
) async {
  final shares = await FavouritesDialog(
    state: controller.visibleState,
  ).show(context);
  if (shares == null) return;
  try {
    await controller.applyUndoable(
      gc.SetFavourites(slot: controller.currentSlot, shares: shares),
    );
  } on gc.ActionException catch (e) {
    if (context.mounted) showGameToast(context, e.message);
  }
}

Future<void> _demandDeposition(
  BuildContext context,
  GameController controller,
) async {
  final slot = controller.currentSlot;
  final state = controller.visibleState;
  final kaiserId = state.kaiserId;
  if (kaiserId == null) return;
  final gifts = await ElectorGiftDialog(
    state: state,
    slot: slot,
    electorIds: gc.depositionGiftTargets(
      kaiserId,
      controller.currentRealm.rulerId,
      state.kurfuerstenIds,
    ),
    title: tr('uxm.demandDeposition'),
    intro: tr('uxm.depositionIntro', {
      'name': state.persons[kaiserId]?.name ?? '?',
      'years': gc.depositionPauseYears,
    }),
    confirmLabel: tr('uxm.demandConfirm'),
    noneLabel: tr('uxm.demandConfirmNoGifts'),
    noTargets: tr('uxm.depositionNoTargets'),
    favourites: true,
    cancellable: true,
  ).show(context);
  if (gifts == null) return;
  try {
    final result = await controller.applyIrreversible(
      gc.DemandDeposition(
        slot: slot,
        gifts: [
          for (final g in gifts)
            (electorId: g['electorId'] as int, amount: g['amount'] as int),
        ],
      ),
    );
    // Computer electors vote at once: tell the result now, and not again
    // in the next report's popups.
    controller.dramaMemory.markEvents(controller.state, slot, result.events);
    if (!context.mounted) return;
    final failed = result.events
        .where((e) => e.type == 'depositionFailed')
        .firstOrNull;
    if (failed != null) {
      showGameToast(context, describeEvent(failed));
    } else if (gc.openDeposition(controller.state) != null) {
      showGameToast(context, tr('uxm.demandSent'));
    }
    await showDramaPopupsFor(context, result.events, slot);
  } on gc.ActionException catch (e) {
    if (context.mounted) showGameToast(context, e.message);
  }
}
