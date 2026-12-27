import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme/pk_theme.dart';

/// Who leads a war side: the player live, the computer, or nobody yet
/// (mobilize first, decide later).
enum WarCommand { me, computer, later }

/// "Wer führt dein Heer?" (design 2026-12-04, review 12/37 and 15/08): a
/// decision card with one option per answer, each naming its consequence,
/// instead of "Willst du selbst befehligen? Ja / Nein / Erst mobilmachen",
/// where "Nein" meant "the computer leads". [declaration] says which war
/// this is about. [defense] picks the consequence of "Computer führt" for
/// the AI-war defense (the whole war) instead of the duel plan (troop
/// stances). "Erst mobilmachen" only where [canMobilize].
Future<WarCommand> askWarCommand(
  BuildContext context, {
  required String declaration,
  bool defense = false,
  bool canMobilize = false,
}) async {
  final answer = await showDialog<WarCommand>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: WarCommandDialog(
        declaration: declaration,
        defense: defense,
        canMobilize: canMobilize,
      ),
    ),
  );
  return answer ?? WarCommand.later;
}

class WarCommandDialog extends StatelessWidget {
  const WarCommandDialog({
    super.key,
    required this.declaration,
    this.defense = false,
    this.canMobilize = false,
  });

  final String declaration;
  final bool defense;
  final bool canMobilize;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    Widget option(
      WarCommand value,
      IconData icon,
      String title,
      String body, {
      bool primary = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: primary ? pk.eicheHell : pk.eiche,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: primary ? pk.messing : pk.fuge),
        ),
        child: InkWell(
          key: ValueKey('war-command-${value.name}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => Navigator.pop(context, value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  Icon(icon, color: pk.messing),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: pk.leinen,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          body,
                          style: TextStyle(fontSize: 13, color: pk.leinenMatt),
                        ),
                      ],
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
    return AlertDialog(
      title: Text(tr('uxw.commandTitle')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(declaration),
            const SizedBox(height: 4),
            option(
              WarCommand.me,
              Icons.sports_kabaddi,
              tr('uxw.commandMe'),
              tr('uxw.commandMeBody'),
              primary: true,
            ),
            option(
              WarCommand.computer,
              Icons.smart_toy_outlined,
              tr('uxw.commandAi'),
              tr(
                defense ? 'uxw.commandAiBodyDefense' : 'uxw.commandAiBodyPlan',
              ),
            ),
            if (canMobilize)
              option(
                WarCommand.later,
                Icons.shield,
                tr('dec.warPlanLater'),
                tr('uxw.commandLaterBody'),
              ),
          ],
        ),
      ),
    );
  }
}
