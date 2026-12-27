import 'package:material_ui/material_ui.dart';

import '../theme/pk_theme.dart';

/// What an event icon signals (design 2026-12-04): the color comes from
/// the theme tokens, never from an ad-hoc palette, and depends on the
/// surface — the signal colors differ on parchment and on wood.
enum EventTone {
  /// War, loss, danger: vermilion.
  danger,

  /// Peace, gain, growth: moss.
  gain,

  /// Elections, faith, espionage: cobalt.
  info,

  /// Titles, crowns, victories: brass.
  dignity,

  /// Routine: the muted text color.
  neutral,
}

/// Whether [context] sits on the parchment report theme.
bool onParchment(BuildContext context) =>
    Theme.of(context).colorScheme.surface == context.pk.pergament;

/// The icon color of [tone] on the surface of [context].
Color toneColor(BuildContext context, EventTone tone) {
  final pk = context.pk;
  final parchment = onParchment(context);
  return switch (tone) {
    EventTone.danger => parchment ? pk.zinnoberAufPergament : pk.zinnober,
    EventTone.gain => parchment ? pk.moosAufPergament : pk.moos,
    EventTone.info => parchment ? pk.kobaltAufPergament : pk.kobalt,
    EventTone.dignity => parchment ? pk.messingDunkel : pk.messing,
    EventTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
  };
}
