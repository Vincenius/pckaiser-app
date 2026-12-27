import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../theme/pk_theme.dart';
import 'realm_shield.dart';

/// How a game ended for the viewer.
enum GameEndKind { victory, draw, defeat }

/// The end of a game as a parchment certificate (design review 13/15–24):
/// the realm's arms, the outcome, the year and a few key figures, then
/// "Chronik", "Neues Spiel" (local games) and "Hauptmenü". Opaque, so the
/// HUD and the end-turn button no longer show through.
class GameEndView extends StatelessWidget {
  const GameEndView({
    super.key,
    required this.kind,
    required this.body,
    required this.state,
    required this.slot,
    required this.onMainMenu,
    this.onChronicle,
    this.onNewGame,
  });

  final GameEndKind kind;
  final String body;
  final gc.GameState state;

  /// The realm the certificate is about (the winner, or the viewer's).
  final int slot;
  final VoidCallback onMainMenu;
  final VoidCallback? onChronicle;
  final VoidCallback? onNewGame;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final base = Theme.of(context);
    final theme = pkParchmentTheme(base);
    final realm = slot >= 1 && slot <= state.realms.length
        ? state.realm(slot)
        : null;
    final showStats = kind != GameEndKind.defeat && realm != null;
    final title = switch (kind) {
      GameEndKind.victory => tr('gameOver'),
      GameEndKind.draw => tr('ux.drawTitle'),
      GameEndKind.defeat => tr('gameLost'),
    };
    final icon = switch (kind) {
      GameEndKind.victory => Icons.emoji_events_outlined,
      GameEndKind.draw => Icons.handshake_outlined,
      GameEndKind.defeat => Icons.heart_broken_outlined,
    };
    return ColoredBox(
      color: pk.nachtholz,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Theme(
                data: theme,
                child: Material(
                  color: pk.pergament,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: pk.messingDunkel, width: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (realm != null && kind != GameEndKind.defeat)
                          RealmShield.of(slot, state: state, width: 64)
                        else
                          Icon(icon, size: 64, color: pk.tinteMatt),
                        const SizedBox(height: 12),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: pkTitle(34, color: pk.tinte),
                        ),
                        if (realm != null && kind != GameEndKind.defeat)
                          Text(
                            '${realmName(slot)} · '
                            '${tr('game.anno', {'year': state.year})}',
                            textAlign: TextAlign.center,
                            style: pkTitle(19, color: pk.tinteMatt),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          body,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge,
                        ),
                        if (showStats) ...[
                          const SizedBox(height: 16),
                          Divider(color: pk.pergamentLinie),
                          _stats(context, realm),
                          Divider(color: pk.pergamentLinie),
                        ],
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: onMainMenu,
                            child: Text(tr('game.backToMainMenu')),
                          ),
                        ),
                        if (onNewGame != null || onChronicle != null)
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            children: [
                              if (onChronicle != null)
                                TextButton.icon(
                                  onPressed: onChronicle,
                                  icon: const Icon(Icons.menu_book_outlined),
                                  label: Text(tr('ux.endChronicle')),
                                ),
                              if (onNewGame != null)
                                TextButton.icon(
                                  onPressed: onNewGame,
                                  icon: const Icon(Icons.add),
                                  label: Text(tr('newGame')),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stats(BuildContext context, gc.Realm realm) {
    final pk = context.pk;
    Widget cell(String label, String value) => SizedBox(
      width: 130,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFeatures: pkTabular,
                color: pk.tinte,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: pk.tinteMatt),
            ),
          ],
        ),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        cell(tr('ux.endTitle'), titleName(realm.titleClass)),
        cell(tr('ux.endPopulation'), '${realm.population}'),
        cell(tr('ux.endTowns'), '${realm.towns.length}'),
        cell(tr('treasury'), tr('game.talerAmount', {'n': realm.treasury})),
      ],
    );
  }
}
