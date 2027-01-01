import 'package:game_core/game_core.dart' as gc;
import 'package:material_ui/material_ui.dart';

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import 'realm_shield.dart';

/// The Kaiser grants shares of the tribute: one slider per Christian realm,
/// electors first. Pops with realm slot → percent, or null when cancelled.
class FavouritesDialog extends StatefulWidget {
  const FavouritesDialog({super.key, required this.state});

  final gc.GameState state;

  Future<Map<int, int>?> show(BuildContext context) =>
      showDialog<Map<int, int>>(context: context, builder: (_) => this);

  @override
  State<FavouritesDialog> createState() => _FavouritesDialogState();
}

class _FavouritesDialogState extends State<FavouritesDialog> {
  late final Map<int, int> _shares = {
    for (final e in gc.decidedShares(widget.state).entries)
      if (gc.canBeFavourite(widget.state, e.key)) e.key: e.value,
  };

  int get _left => 100 - _shares.values.fold(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = widget.state;
    final yearly = gc.yearlyTribute(state);
    final slots = [
      for (final r in state.realms)
        if (gc.canBeFavourite(state, r.slot)) r.slot,
    ];
    bool votes(int s) => state.kurfuerstenIds.contains(state.realm(s).rulerId);
    final electors = slots.where(votes).toList();
    final others = slots.where((s) => !votes(s)).toList();
    return AlertDialog(
      title: Text(tr('uxm.favourites')),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Stays in view while the realms scroll.
            Text(
              yearly > 0
                  ? tr('uxm.favouritesKeepTaler', {
                      'percent': _left,
                      'n': yearly * _left ~/ 100,
                    })
                  : tr('uxm.favouritesKeep', {'percent': _left}),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  Text(
                    '${tr('uxm.favouritesIntro')} '
                    '${tr('uxm.favouritesWhen', {'from': state.year + 1, 'paid': state.year + 2})}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (electors.isNotEmpty)
                    _header(theme, tr('uxm.favouriteElectors')),
                  for (final s in electors) _row(theme, s, yearly),
                  if (others.isNotEmpty) _header(theme, tr('uxm.otherRealms')),
                  for (final s in others) _row(theme, s, yearly),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _shares),
          child: Text(tr('uxm.favouritesSave')),
        ),
      ],
    );
  }

  Widget _header(ThemeData theme, String label) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(label, style: theme.textTheme.titleMedium),
  );

  Widget _row(ThemeData theme, int slot, int yearly) {
    final percent = _shares[slot] ?? 0;
    final label = yearly > 0 && percent > 0
        ? tr('uxm.favouriteShareTaler', {
            'percent': percent,
            'n': yearly * percent ~/ 100,
          })
        : tr('uxm.favouriteShare', {'percent': percent});
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              RealmShield.of(slot, state: widget.state, width: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  realmName(slot),
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          // Below the name: side by side does not fit a phone at large text.
          Text(label, style: theme.textTheme.bodyMedium),
          Slider(
            value: percent.toDouble(),
            max: 100,
            divisions: 100 ~/ gc.favouriteShareStep,
            label: tr('uxm.favouriteShare', {'percent': percent}),
            semanticFormatterCallback: (v) =>
                tr('uxm.favouriteShare', {'percent': v.round()}),
            // Stops at what is still to give, so the sum never exceeds 100.
            onChanged: (v) => setState(() {
              final next = v.round().clamp(0, percent + _left);
              next == 0 ? _shares.remove(slot) : _shares[slot] = next;
            }),
          ),
        ],
      ),
    );
  }
}
