import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';

/// How bad a warning is. [critical] loses the realm at the end of this
/// turn (uprising, foreclosure); the warn line then gets a heavier rim and
/// the HUD value turns vermilion too.
enum WarnLevel { hint, warning, critical }

/// What the warning sheet offers to do about a warning.
enum WarnFix { commerce, none }

/// One warning for the warn line (design 2026-12-04, review "WarnZeile").
typedef Warning = ({
  IconData icon,
  String text,
  WarnLevel level,
  String? remedy,
  WarnFix fix,
});

/// Every warning for [slot] in [state], the most severe first: the realm
/// would be lost at the end of this turn (uprising in the modern ruleset,
/// foreclosure), the fields cannot feed the people, the treasury is in
/// debt (with the turns left until the foreclosure once past the limit).
/// Numbers instead of sentences.
List<Warning> warningsFor(gc.GameState state, int slot) {
  final realm = state.realm(slot);
  if (realm.isVacant) return const [];
  final result = <Warning>[];
  if (!state.isClassic && realm.popularity < gc.uprisingPopularity) {
    result.add((
      icon: Icons.local_fire_department,
      level: WarnLevel.critical,
      text: tr('game.warnUprising', {
        'pop': realm.popularity,
        'limit': gc.uprisingPopularity,
      }),
      remedy: tr('ux.warnRemedyUprising'),
      fix: WarnFix.commerce,
    ));
  }
  if (gc.bankruptAtTurnEnd(state, slot)) {
    result.add((
      icon: Icons.gavel,
      level: WarnLevel.critical,
      text: tr('ux.warnBankruptNow', {'t': realm.treasury}),
      remedy: tr('ux.warnRemedyBankrupt', {
        'limit': gc.bankruptcyLimitFor(state, realm),
      }),
      fix: WarnFix.commerce,
    ));
  }
  final missing = gc.missingFields(state, realm);
  if (missing != 0) {
    result.add((
      icon: Icons.agriculture_outlined,
      level: WarnLevel.warning,
      text: missing == null
          ? tr('game.warnHungerArmy')
          : tr('game.warnHunger', {'n': missing}),
      remedy: tr(
        missing == null ? 'ux.warnRemedyHungerArmy' : 'ux.warnRemedyHunger',
      ),
      fix: WarnFix.none,
    ));
  }
  if (realm.treasury < 0 && !gc.bankruptAtTurnEnd(state, slot)) {
    // The first decade knows no bankruptcy: the debt clock does not run,
    // so no countdown either.
    final overLimit =
        !state.isClassic &&
        !gc.newPlayerProtectionActive(state) &&
        realm.treasury < -gc.bankruptcyLimitFor(state, realm);
    final turnsLeft = gc.bankruptcyGraceTurns - realm.debtTurns;
    result.add((
      icon: Icons.money_off_outlined,
      level: WarnLevel.warning,
      text: overLimit
          ? tr('ux.warnDebtCountdown', {'t': realm.treasury, 'n': turnsLeft})
          : tr('game.warnDebt', {'t': realm.treasury}),
      remedy: tr('ux.warnRemedyDebt', {
        'limit': gc.bankruptcyLimitFor(state, realm),
      }),
      fix: WarnFix.commerce,
    ));
  }
  return result;
}

/// The most urgent warning for [slot] in [state], or null.
Warning? warningFor(gc.GameState state, int slot) =>
    warningsFor(state, slot).firstOrNull;

/// The warn line under the top HUD: the most severe warning plus "+n" for
/// the rest. The whole line (48 dp) is tappable and opens a sheet listing
/// every warning with what helps against it ([onFix] opens the menu).
class WarnLine extends StatelessWidget {
  const WarnLine({
    super.key,
    required this.warning,
    this.more = const [],
    this.onFix,
  });

  final Warning warning;

  /// The other, less severe warnings (only counted on the line).
  final List<Warning> more;
  final void Function(WarnFix fix)? onFix;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final critical = warning.level == WarnLevel.critical;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Semantics(
        liveRegion: true,
        button: true,
        child: Material(
          color: pk.zinnoberGrund.withValues(alpha: 0.97),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: critical ? pk.zinnober : pk.zinnoberFlaeche,
              width: critical ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => showWarningsSheet(context, [warning, ...more], onFix),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
              child: Row(
                children: [
                  Icon(warning.icon, color: pk.zinnober),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      warning.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        color: pk.leinen,
                        fontWeight: critical
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (more.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: pk.zinnober,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '+${more.length}',
                        semanticsLabel: tr('ux.warnMore', {'n': more.length}),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: pk.aufMessing,
                        ),
                      ),
                    ),
                  Icon(Icons.chevron_right, color: pk.leinenMatt),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every warning with its cause, what helps and — where a
/// menu holds the remedy — a button that opens it.
Future<void> showWarningsSheet(
  BuildContext context,
  List<Warning> warnings,
  void Function(WarnFix fix)? onFix,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheetContext) {
    final pk = sheetContext.pk;
    final theme = Theme.of(sheetContext);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text(tr('ux.warnSheetTitle'), style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          for (final w in warnings)
            Card(
              color: pk.zinnoberGrund,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(
                  color: w.level == WarnLevel.critical
                      ? pk.zinnober
                      : pk.zinnoberFlaeche,
                  width: w.level == WarnLevel.critical ? 2 : 1,
                ),
              ),
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Row(
                        children: [
                          Icon(w.icon, color: pk.zinnober),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              w.text,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (w.level == WarnLevel.critical)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, right: 8),
                        child: Text(
                          tr('ux.warnCritical'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: pk.zinnober,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (w.remedy != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, right: 8),
                        child: Text(w.remedy!),
                      ),
                    if (w.fix == WarnFix.commerce && onFix != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            onFix(w.fix);
                          },
                          icon: const Icon(Icons.storefront_outlined),
                          label: Text(tr('ux.warnOpenCommerce')),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  },
);
