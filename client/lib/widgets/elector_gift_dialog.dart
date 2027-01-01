import 'package:game_core/game_core.dart' as gc;
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Gifts to the Kurfürsten: one slider per elector, bounded by the
/// treasury. Used for an election (§17.3) and by both sides of a vote on
/// deposing the Kaiser. Pops with the gifts in wire form, or null when
/// cancelled.
class ElectorGiftDialog extends StatefulWidget {
  const ElectorGiftDialog({
    super.key,
    required this.state,
    required this.slot,
    required this.electorIds,
    required this.title,
    this.intro,
    this.given = const {},
    this.favourites = false,
    this.confirmLabel,
    this.noneLabel,
    this.noTargets,
    this.cancellable = false,
  });

  final gc.GameState state;

  /// The realm whose treasury pays.
  final int slot;
  final List<int> electorIds;
  final String title;

  /// What is at stake, above the budget (e.g. the rival's name).
  final String? intro;

  /// What an elector already got during the negotiation.
  final Map<int, int> given;

  /// Whether to show what the electors got as the Kaiser's favourites: it
  /// counts for him when they vote on his deposition.
  final bool favourites;

  /// Button texts with and without gifts.
  final String? confirmLabel;
  final String? noneLabel;
  final String? noTargets;
  final bool cancellable;

  Future<List<Map<String, dynamic>>?> show(BuildContext context) =>
      showDialog<List<Map<String, dynamic>>>(
        context: context,
        barrierDismissible: cancellable,
        builder: (_) => PopScope(canPop: cancellable, child: this),
      );

  @override
  State<ElectorGiftDialog> createState() => _ElectorGiftDialogState();
}

class _ElectorGiftDialogState extends State<ElectorGiftDialog> {
  late final Map<int, int> _amounts = {
    for (final id in widget.electorIds) id: 0,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final treasury = widget.state.realm(widget.slot).treasury;
    // You can only ever spend what you actually have — a treasury in the red
    // (e.g. after a lost war's reparations) affords no gift, but the dialog
    // must stay confirmable (with zero) so the vote can proceed instead of
    // soft-locking the player with a permanently disabled button.
    final affordable = treasury > 0 ? treasury : 0;
    final spent = _amounts.values.fold(0, (a, b) => a + b);
    final remaining = affordable - spent;
    final broke = affordable <= 0;
    final intro = widget.intro;
    return AlertDialog(
      title: Text(widget.title),
      // A per-elector slider stacked over its own row so nothing is crammed
      // side by side (long names + six-digit amounts used to overflow narrow
      // phones); the amount can never exceed the budget, so the confirm button
      // is always enabled.
      // One scrolling ListView (the budget line is its first item): a single
      // viewport keeps the layout bounded on any screen and scrolls when many
      // electors don't fit.
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (intro != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(intro, style: theme.textTheme.titleSmall),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                broke
                    ? tr('dec.bribeBroke')
                    : tr('dec.bribeBudget', {
                        'spent': spent,
                        'remaining': remaining,
                      }),
                style: theme.textTheme.bodyMedium,
              ),
            ),
            if (widget.electorIds.isEmpty)
              Text(
                widget.noTargets ?? tr('dec.bribeNoTargets'),
                style: theme.textTheme.bodyMedium,
              ),
            for (final id in widget.electorIds) _elector(theme, id, affordable),
          ],
        ),
      ),
      actions: [
        if (widget.cancellable)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('cancel')),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context, [
            for (final e in _amounts.entries)
              if (e.value > 0) {'electorId': e.key, 'amount': e.value},
          ]),
          child: Text(
            spent == 0
                ? widget.noneLabel ?? tr('dec.bribeNone')
                : widget.confirmLabel ?? tr('dec.confirm'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _elector(ThemeData theme, int id, int affordable) {
    final person = widget.state.persons[id];
    final remaining = affordable - _amounts.values.fold(0, (a, b) => a + b);
    final broke = affordable <= 0;
    final given = widget.given[id] ?? 0;
    final share = widget.favourites ? gc.favouriteTaler(widget.state, id) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                person == null
                    ? Icons.person
                    : (person.isMale ? Icons.male : Icons.female),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  person?.name ?? '?',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                tr('game.talerAmount', {'n': _amounts[id]}),
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          if (given > 0)
            Text(
              tr('dec.bribeGiven', {'n': given}),
              style: theme.textTheme.bodySmall,
            ),
          if (share > 0)
            Text(
              tr('dec.favouriteTaler', {
                'years': gc.favouriteMemoryYears,
                'n': share,
              }),
              style: theme.textTheme.bodySmall,
            ),
          Slider(
            value: _amounts[id]!.clamp(0, affordable).toDouble(),
            // Cap this elector at whatever is still unspent, so the total can
            // never exceed the treasury.
            max: broke
                ? 1
                : (_amounts[id]! + remaining).clamp(1, affordable).toDouble(),
            onChanged: broke
                ? null
                : (v) => setState(
                    () => _amounts[id] = v
                        .round()
                        // Never exceed this elector's share of the remaining
                        // budget (guards the max=1 floor when the treasury is
                        // fully committed).
                        .clamp(0, _amounts[id]! + remaining)
                        .toInt(),
                  ),
          ),
        ],
      ),
    );
  }
}
