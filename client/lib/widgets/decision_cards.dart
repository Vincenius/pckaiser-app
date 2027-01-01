import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../theme/pk_theme.dart';
import 'realm_shield.dart';

/// Answers a decision card's choice. Returns whether it counts as
/// answered: a card collapses to its result only then.
typedef DecisionAnswer = Future<bool> Function(Map<String, dynamic> choice);

/// Decisions the turn report asks itself, as a card (design 2026-12-04):
/// two answers or a name. Everything else (election, bribes, coercion,
/// heir, war) follows as its own dialog after the report.
const reportDecisionTypes = {'marriageConsent', 'childName'};

/// Whether slots [a] and [b] are played by the same human.
bool sameHumanPlayer(gc.GameState state, int a, int b) {
  final da = state.dynasty(a);
  final db = state.dynasty(b);
  return da.status == gc.DynastyStatus.human &&
      db.status == gc.DynastyStatus.human &&
      da.humanPlayer != null &&
      da.humanPlayer == db.humanPlayer;
}

/// Whether the player seated at [slot] answers [d] — decisions of all
/// their realms surface at their first handoff (§15.4).
bool answersDecision(gc.GameState state, gc.PendingDecision d, int slot) =>
    d.decidingSlot == slot || sameHumanPlayer(state, d.decidingSlot, slot);

/// A decision whose people are gone (a partner or the newborn died since
/// it was raised). Asking it showed "hält um die Hand von ? an" (review
/// 13/06): it is settled with [staleChoice] instead.
bool isStaleDecision(gc.GameState state, gc.PendingDecision d) {
  final p = d.payload;
  return switch (d.type) {
    'marriageConsent' =>
      state.persons[p['proposerId'] as int?] == null ||
          state.persons[p['targetId'] as int?] == null,
    'childName' => state.persons[p['childId'] as int?] == null,
    // The Kaiser died or lost the crown before the vote was over.
    'depositionDefense' ||
    'depositionVote' => gc.openDeposition(state) == null,
    'outlaw' => gc.currentLandfrieden(state) == null,
    _ => false,
  };
}

/// The answer that settles a stale decision without asking. A consent to a
/// proposal whose partner is gone makes the engine post "nicht mehr
/// möglich" — a refusal would blame the player.
Map<String, dynamic> staleChoice(gc.PendingDecision d) =>
    d.type == 'marriageConsent' ? {'accept': true} : {'name': ''};

/// "Stefan von Brandenburg (23) hält um die Hand von Thomas an."
String marriageSentence(gc.GameState state, gc.PendingDecision decision) {
  final p = decision.payload;
  final proposer = state.persons[p['proposerId'] as int?];
  final target = state.persons[p['targetId'] as int?];
  // The proposer's land and age: a marriage is the main peaceful path to
  // inheriting realms (§14), so the target must know which realm they tie
  // their line to.
  return tr('uxr.marriageBody', {
    'proposer': proposer == null
        ? '?'
        : tr('dec.proposerLine', {
            'name': proposer.name,
            'realm': realmName(proposer.dynasty),
            'age': proposer.age,
          }),
    'target': target?.name ?? '?',
  });
}

/// Frame of a decision card on parchment: brass rim, the arms of whoever
/// asks, a full sentence, the answers below.
class DecisionCard extends StatelessWidget {
  const DecisionCard({
    super.key,
    required this.slot,
    required this.state,
    required this.title,
    this.body,
    required this.child,
  });

  /// The realm whose arms lead the card.
  final int slot;
  final gc.GameState state;
  final String title;
  final String? body;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: pk.messingDunkel, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RealmShield.of(slot, state: state, width: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: pk.tinte,
                      ),
                    ),
                    if (body != null)
                      Text(
                        body!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: pk.tinteMatt,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// An answered card, collapsed to its result line.
class DecisionResult extends StatelessWidget {
  const DecisionResult({super.key, required this.text, this.positive = true});

  final String text;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: pk.pergamentLinie, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(
            positive ? Icons.check_circle : Icons.cancel,
            color: positive ? pk.moosAufPergament : pk.tinteMatt,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: pk.tinte,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two equal answers side by side; stacked (primary on top) when large
/// text would squeeze the labels.
class _TwoAnswers extends StatelessWidget {
  const _TwoAnswers({
    required this.no,
    required this.yes,
    required this.onNo,
    required this.onYes,
  });

  final String no;
  final String yes;
  final VoidCallback? onNo;
  final VoidCallback? onYes;

  @override
  Widget build(BuildContext context) {
    final noButton = OutlinedButton(
      onPressed: onNo,
      child: Text(no, textAlign: TextAlign.center),
    );
    final yesButton = FilledButton(
      onPressed: onYes,
      child: Text(yes, textAlign: TextAlign.center),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        if (scale > 1.4 || constraints.maxWidth < 260) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [yesButton, const SizedBox(height: 8), noButton],
          );
        }
        return Row(
          children: [
            Expanded(child: noButton),
            const SizedBox(width: 10),
            Expanded(child: yesButton),
          ],
        );
      },
    );
  }
}

/// A marriage proposal: the proposer's arms, the whole sentence,
/// "Ablehnen" and "Annehmen" of equal size; afterwards the result.
class MarriageDecisionCard extends StatefulWidget {
  const MarriageDecisionCard({
    super.key,
    required this.state,
    required this.decision,
    required this.onAnswer,
  });

  final gc.GameState state;
  final gc.PendingDecision decision;
  final DecisionAnswer onAnswer;

  @override
  State<MarriageDecisionCard> createState() => _MarriageDecisionCardState();
}

class _MarriageDecisionCardState extends State<MarriageDecisionCard> {
  bool? _answer;
  bool _busy = false;

  Future<void> _answerWith(bool accept) async {
    // Two taps in one frame both reach here before the rebuild disables
    // the buttons.
    if (_busy) return;
    setState(() => _busy = true);
    final done = await widget.onAnswer({'accept': accept});
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (done) _answer = accept;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.decision.payload;
    final proposer = widget.state.persons[p['proposerId'] as int?];
    final from = proposer?.dynasty ?? widget.decision.decidingSlot;
    final realm = realmName(from);
    if (_answer != null) {
      return DecisionResult(
        positive: _answer!,
        text: tr(_answer! ? 'uxr.marriageAccepted' : 'uxr.marriageDeclined', {
          'realm': realm,
        }),
      );
    }
    return DecisionCard(
      slot: from,
      state: widget.state,
      title: tr('uxr.marriageTitle', {'realm': realm}),
      body: marriageSentence(widget.state, widget.decision),
      child: _TwoAnswers(
        no: tr('dec.decline'),
        yes: tr('dec.accept'),
        onNo: _busy ? null : () => _answerWith(false),
        onYes: _busy ? null : () => _answerWith(true),
      ),
    );
  }
}

/// The name pool a newborn of [slot]'s house is named from (the engine's
/// tables): a fresh suggestion for the dice button.
List<String> childNamePool(gc.GameState state, int slot, {required bool male}) {
  final muslim = state.dynasty(slot).religion == gc.Religion.moslemisch;
  return muslim
      ? (male ? gc.ottomanMaleNames : gc.ottomanFemaleNames)
      : (male ? gc.europeanMaleNames : gc.europeanFemaleNames);
}

/// A newborn to name: the field (pre-filled with the suggestion when the
/// game says so), a dice for another suggestion, "Name vergeben".
class ChildNameDecisionCard extends StatefulWidget {
  const ChildNameDecisionCard({
    super.key,
    required this.state,
    required this.decision,
    required this.onAnswer,
    this.random,
  });

  final gc.GameState state;
  final gc.PendingDecision decision;
  final DecisionAnswer onAnswer;

  /// Draws the dice suggestions; injectable for tests.
  final Random? random;

  @override
  State<ChildNameDecisionCard> createState() => _ChildNameDecisionCardState();
}

class _ChildNameDecisionCardState extends State<ChildNameDecisionCard> {
  late final TextEditingController _name;
  late final Random _random = widget.random ?? Random();
  bool _busy = false;
  String? _given;

  gc.Person? get _child =>
      widget.state.persons[widget.decision.payload['childId'] as int?];

  bool get _male =>
      _child?.isMale ?? (widget.decision.payload['gender'] as int? ?? 0) == 0;

  /// Twins (2026-12-06) say which of the two is being named.
  String get _title {
    final p = widget.decision.payload;
    final twinId = p['twinId'] as int?;
    if (twinId == null) return _male ? 'dec.childBornBoy' : 'dec.childBornGirl';
    final first = (p['childId'] as int) < twinId;
    return switch ((first, _male)) {
      (true, true) => 'dec.twinFirstBoy',
      (true, false) => 'dec.twinFirstGirl',
      (false, true) => 'dec.twinSecondBoy',
      (false, false) => 'dec.twinSecondGirl',
    };
  }

  @override
  void initState() {
    super.initState();
    // Per-game setup option: an empty field instead of the suggestion.
    _name = TextEditingController(
      text: widget.state.suggestChildNames
          ? widget.decision.payload['suggestedName'] as String? ?? ''
          : '',
    )..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _roll() {
    final pool = childNamePool(
      widget.state,
      widget.decision.decidingSlot,
      male: _male,
    ).where((n) => n != _name.text.trim()).toList();
    if (pool.isEmpty) return;
    _name.text = pool[_random.nextInt(pool.length)];
  }

  Future<void> _give() async {
    final name = _name.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);
    final done = await widget.onAnswer({'name': name});
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (done) _given = name;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_given != null) {
      return DecisionResult(
        text: tr(_male ? 'uxr.childNamedBoy' : 'uxr.childNamedGirl', {
          'name': _given,
        }),
      );
    }
    final ready = _name.text.trim().isNotEmpty && !_busy;
    return DecisionCard(
      slot: widget.decision.decidingSlot,
      state: widget.state,
      title: tr(_title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            maxLength: gc.maxNameLength,
            textCapitalization: TextCapitalization.words,
            onSubmitted: (_) => _give(),
            decoration: InputDecoration(
              labelText: tr('uxr.childNameLabel'),
              suffixIcon: IconButton(
                icon: const Icon(Icons.casino_outlined),
                tooltip: tr('uxr.childNameDice'),
                onPressed: _busy ? null : _roll,
              ),
            ),
          ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: ready ? _give : null,
            child: Text(tr('uxr.childNameGive'), textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// The card for a report decision ([reportDecisionTypes]).
Widget reportDecisionCard({
  Key? key,
  required gc.GameState state,
  required gc.PendingDecision decision,
  required DecisionAnswer onAnswer,
}) => decision.type == 'childName'
    ? ChildNameDecisionCard(
        key: key,
        state: state,
        decision: decision,
        onAnswer: onAnswer,
      )
    : MarriageDecisionCard(
        key: key,
        state: state,
        decision: decision,
        onAnswer: onAnswer,
      );

/// A report decision asked outside the report (a decision raised after
/// it, e.g. during a war): the same card in a parchment dialog. Returns
/// the choice; the caller resolves it.
Future<Map<String, dynamic>> askDecisionCard(
  BuildContext context,
  gc.GameState state,
  gc.PendingDecision decision,
) async {
  Map<String, dynamic>? choice;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => Theme(
      data: pkParchmentTheme(Theme.of(context)),
      child: PopScope(
        canPop: false,
        child: Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Builder(
                builder: (context) => reportDecisionCard(
                  state: state,
                  decision: decision,
                  onAnswer: (c) async {
                    choice = c;
                    Navigator.pop(context);
                    return true;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return choice ?? staleChoice(decision);
}

/// Heir choice (review 2026-12-04): a radio list with rows of at least
/// 56 dp and one confirm button — tapping a name no longer decides at
/// once. The death notice stays in the title.
class HeirChoiceDialog extends StatefulWidget {
  const HeirChoiceDialog({
    super.key,
    required this.state,
    required this.deceasedName,
    required this.candidates,
    this.initial,
  });

  final gc.GameState state;
  final String deceasedName;
  final List<int> candidates;

  /// Preselected: the engine's provisional heir, when still a candidate.
  final int? initial;

  @override
  State<HeirChoiceDialog> createState() => _HeirChoiceDialogState();
}

class _HeirChoiceDialogState extends State<HeirChoiceDialog> {
  late int? _pick = widget.candidates.contains(widget.initial)
      ? widget.initial
      : null;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(tr('dec.heirChoiceTitle', {'name': widget.deceasedName})),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        content: SizedBox(
          width: double.maxFinite,
          child: RadioGroup<int>(
            groupValue: _pick,
            onChanged: (id) => setState(() => _pick = id),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final id in widget.candidates)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: RadioListTile<int>(
                      value: id,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      secondary: Icon(
                        widget.state.persons[id]!.isMale
                            ? Icons.male
                            : Icons.female,
                      ),
                      title: Text(
                        tr('dec.personWithAge', {
                          'name': widget.state.persons[id]!.name,
                          'age': widget.state.persons[id]!.age,
                        }),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: _pick == null
                ? null
                : () => Navigator.pop(context, _pick),
            child: Text(tr('uxr.heirConfirm'), textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
