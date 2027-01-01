import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../l10n/strings.dart';
import '../state/game_controller.dart';
import '../theme/pk_theme.dart';
import 'decision_cards.dart';
import 'event_feed.dart'
    show
        RecapSections,
        describeEvent,
        dramaRows,
        isDrama,
        isHeadlineFor,
        playerNewsRows,
        recapEventRow,
        recapSections,
        reportSeverity,
        worldNewsCount,
        worldNewsRows;
import 'realm_shield.dart';
import 'toast_stack.dart' show showGameToast;

/// §21.2 popularity tier text for the turn report.
String popularityTier(int value) => switch (value) {
  <= 10 => tr('game.popularityTierRevolt'),
  <= 25 => tr('game.popularityTierUprisings'),
  <= 40 => tr('game.popularityTierUnpopular'),
  <= 60 => tr('game.popularityTierAverage'),
  <= 75 => tr('game.popularityTierDecent'),
  <= 90 => tr('game.popularityTierHigh'),
  _ => tr('game.popularityTierVeryHigh'),
};

/// Below this popularity the UI warns the player.
const int lowPopularityLimit = 30;

/// Below this width the report fills the screen; above it stays a dialog.
const double reportFullScreenBelow = 600;

/// At most this many events stand in the "Wichtig" block (design
/// 2026-12-04); the rest wait in the collapsed "Dein Reich".
const int reportImportantLimit = 3;

/// A change with its sign, minus as "−" like the report's other lines.
String _signed(int v) => v > 0 ? '+$v' : (v < 0 ? '−${-v}' : '±0');

/// An amount in Taler with a typographic minus.
String _taler(int v, {bool sign = false}) =>
    '${sign ? _signed(v) : (v < 0 ? '−${-v}' : '$v')} T';

/// Turn-start status report (the original's §21.1 "Sie sind am Zug!"
/// screen), redesigned 2026-12-04 (mockup M02): parchment with a fixed
/// head (arms, year, realm and greeting) and a fixed foot with one
/// button. From the top: deadlines ("Achtung"), the decisions to take
/// (cards), at most three important events, the ledger as a table, the
/// state of the realm, then the remaining own news and the world news,
/// both collapsed. Narrow screens get it full screen, wide ones a dialog.
///
/// [recap] — the events since the player's last turn; [drama] — the
/// unseen drama among them (shown here instead of one popup each).
Future<void> showTurnReport(
  BuildContext context,
  GameController controller,
  int slot, {
  List<gc.GameEvent> recap = const [],
  List<gc.GameEvent> drama = const [],
}) async {
  if (controller.state.realm(slot).isVacant) return;
  // A proposal whose partner died (or a newborn who did) asks nothing:
  // its card read "hält um die Hand von ? an" (review 13/06).
  for (final d in [...controller.state.pendingDecisions]) {
    if (reportDecisionTypes.contains(d.type) &&
        answersDecision(controller.state, d, slot) &&
        isStaleDecision(controller.state, d)) {
      try {
        await controller.resolveDecision(d.id, d.decidingSlot, staleChoice(d));
      } on gc.ActionException {
        // Stays open; asked after the report.
      }
    }
  }
  if (!context.mounted) return;
  final fullScreen = MediaQuery.sizeOf(context).width < reportFullScreenBelow;
  final theme = pkParchmentTheme(Theme.of(context));
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    useSafeArea: !fullScreen,
    builder: (context) => Theme(
      data: theme,
      child: TurnReportView(
        controller: controller,
        slot: slot,
        recap: recap,
        drama: drama,
        fullScreen: fullScreen,
      ),
    ),
  );
}

/// The facts of one report, gathered once when it opens.
class _ReportData {
  _ReportData(GameController controller, this.slot, this.recap, this.drama)
    : state = controller.state {
    final realm = state.realm(slot);
    // The §21.1 numbers live in the slot's latest turnUpkeep event; the
    // one before it holds last year's for the deltas.
    final upkeepAt = state.events.lastIndexWhere(
      (e) => e.type == 'turnUpkeep' && e.slot == slot,
    );
    final upkeep = upkeepAt < 0 ? null : state.events[upkeepAt];
    p = upkeep?.payload ?? const <String, dynamic>{};
    // Ship returns and a promotion are posted by the same upkeep, just
    // before its summary event — they get rows of their own.
    for (var i = upkeepAt - 1; i >= 0; i--) {
      final e = state.events[i];
      if (e.slot != slot) continue;
      if (e.type == 'turnUpkeep' && e.year < upkeep!.year) {
        previous = e.payload;
        break;
      }
      if (e.year == upkeep!.year &&
          (e.type == 'shipsReturned' || e.type == 'titlePromoted')) {
        upkeepNews.insert(0, e);
      }
    }
    // The bankruptcy deadline heads the report (review 13/07), never the
    // log: only the latest counts.
    debtWarning = recap
        .where((e) => e.type == 'debtWarning' && e.slot == slot)
        .lastOrNull;
    sections = recapSections(
      state,
      recap,
      slot,
      skip: {
        ...upkeepNews,
        for (final e in recap)
          if (e.type == 'debtWarning' && e.slot == slot) e,
      },
    );
    // Drama and the own headlines, gravest first; equal weight keeps the
    // order of events.
    final candidates = [
      ...drama,
      for (final e in sections.own)
        if (isHeadlineFor(e, slot)) e,
    ];
    final ranked = [
      for (var i = 0; i < candidates.length; i++) (i, candidates[i]),
    ];
    ranked.sort((a, b) {
      final bySeverity = reportSeverity(
        b.$2,
        slot,
      ).compareTo(reportSeverity(a.$2, slot));
      return bySeverity != 0 ? bySeverity : a.$1.compareTo(b.$1);
    });
    important = [for (final (_, e) in ranked.take(reportImportantLimit)) e];
    moreDrama = [
      for (final e in drama)
        if (!important.contains(e)) e,
    ];
    ownRest = [
      for (final e in sections.own)
        if (!important.contains(e)) e,
    ];
    lowPopularity = realm.popularity < lowPopularityLimit;
    foodStock = n('foodStock');
    foodNeed = n('foodNeed');
    // A game saved before these keys existed has no upkeep to judge yet.
    foodShort = foodStock < foodNeed;
    missing = foodShort ? gc.missingFields(state, realm) : 0;
  }

  final gc.GameState state;
  final int slot;
  final List<gc.GameEvent> recap;
  final List<gc.GameEvent> drama;
  late final Map<String, dynamic> p;
  Map<String, dynamic>? previous;
  final upkeepNews = <gc.GameEvent>[];
  late final gc.GameEvent? debtWarning;
  late final RecapSections sections;
  late final List<gc.GameEvent> important;
  late final List<gc.GameEvent> moreDrama;
  late final List<gc.GameEvent> ownRest;
  late final bool lowPopularity;
  late final int foodStock;
  late final int foodNeed;
  late final bool foodShort;
  late final int? missing;

  int n(String key) => (p[key] as num?)?.toInt() ?? 0;

  /// This year's value minus last year's. A delta needs the key on both
  /// events — saves from before 2026-12-04 lack it and show none.
  int? delta(String key) {
    final now = p[key] as num?;
    final before = previous?[key] as num?;
    return now == null || before == null ? null : (now - before).toInt();
  }

  int get ownNewsCount => moreDrama.length + ownRest.length;
}

/// One line of a report table.
class _Row {
  const _Row(
    this.label,
    this.amount, {
    this.detail,
    this.delta,
    this.bold = false,
    this.amountColor,
  });

  final String label;
  final String? detail;
  final String amount;

  /// The change on last year, null for "—" (or nothing in a table
  /// without a delta column).
  final int? delta;
  final bool bold;
  final Color? amountColor;
}

/// The turn report's page (see [showTurnReport]).
class TurnReportView extends StatefulWidget {
  const TurnReportView({
    super.key,
    required this.controller,
    required this.slot,
    this.recap = const [],
    this.drama = const [],
    this.fullScreen = true,
  });

  final GameController controller;
  final int slot;
  final List<gc.GameEvent> recap;
  final List<gc.GameEvent> drama;
  final bool fullScreen;

  @override
  State<TurnReportView> createState() => _TurnReportViewState();
}

class _TurnReportViewState extends State<TurnReportView> {
  late final _ReportData _data = _ReportData(
    widget.controller,
    widget.slot,
    widget.recap,
    widget.drama,
  );
  final _scroll = ScrollController();

  /// The decisions asked here, fixed when the report opens.
  late final List<gc.PendingDecision> _decisions = [
    for (final d in widget.controller.state.pendingDecisions)
      if (reportDecisionTypes.contains(d.type) &&
          answersDecision(widget.controller.state, d, widget.slot) &&
          !isStaleDecision(widget.controller.state, d))
        d,
  ];
  late final Map<String, GlobalKey> _keys = {
    for (final d in _decisions) d.id: GlobalKey(debugLabel: d.id),
  };

  /// Decisions that still hold the report open. An answer that failed
  /// (rejected online, or dropped by a busy controller) releases its
  /// decision too: it is asked again after the report, never a dead end.
  late final Set<String> _open = {for (final d in _decisions) d.id};

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<bool> _answer(
    gc.PendingDecision decision,
    Map<String, dynamic> choice,
  ) async {
    final controller = widget.controller;
    var answered = false;
    try {
      await controller.resolveDecision(
        decision.id,
        decision.decidingSlot,
        choice,
      );
      answered = !controller.state.pendingDecisions.any(
        (d) => d.id == decision.id,
      );
    } on gc.ActionException catch (e) {
      if (mounted) showGameToast(context, e.message);
    }
    if (mounted) setState(() => _open.remove(decision.id));
    return answered;
  }

  void _scrollToOpen() {
    final id = _decisions.map((d) => d.id).firstWhere(_open.contains);
    final target = _keys[id]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 300),
      alignment: 0.05,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final column = Column(
      mainAxisSize: widget.fullScreen ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context),
        Flexible(
          fit: widget.fullScreen ? FlexFit.tight : FlexFit.loose,
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _body(context),
            ),
          ),
        ),
        _footer(context),
      ],
    );
    return PopScope(
      canPop: _open.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _scrollToOpen();
      },
      child: widget.fullScreen
          ? Dialog.fullscreen(
              backgroundColor: pk.pergament,
              child: SafeArea(child: column),
            )
          : Dialog(
              backgroundColor: pk.pergament,
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: column,
              ),
            ),
    );
  }

  /// Arms, the year, realm and greeting in one line with an ellipsis —
  /// a long realm name used to break mid-word ("Brandenbur g", 14/19).
  Widget _header(BuildContext context) {
    final pk = context.pk;
    final state = _data.state;
    final slot = widget.slot;
    final ruler = state.person(state.realm(slot).rulerId);
    final greeting = ruler == null
        ? null
        : tr('game.yourTurnGreeting', {
            'ruler': rulerLabelOf(state, slot) ?? ruler.name,
          });
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: pk.pergamentLinie, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          RealmShield.of(slot, state: state, width: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr('game.anno', {'year': state.year}),
                    maxLines: 1,
                    style: pkTitle(30, color: pk.tinte),
                  ),
                ),
                Text(
                  [realmName(slot), ?greeting].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: pk.tinteMatt),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One button, never grey: while a decision is open it names the count
  /// and scrolls there, then it leads into the turn.
  Widget _footer(BuildContext context) {
    final pk = context.pk;
    final open = _open.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: pk.pergamentLinie, width: 1.5)),
      ),
      child: open > 0
          ? OutlinedButton(
              key: const ValueKey('report-footer-open'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                side: BorderSide(color: pk.tinte, width: 2),
              ),
              onPressed: _scrollToOpen,
              child: Text(
                tr('uxr.decisionsOpen', {'n': open}),
                textAlign: TextAlign.center,
              ),
            )
          : FilledButton(
              key: const ValueKey('report-footer-done'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: () => Navigator.pop(context),
              child: Text(tr('uxr.toTurn'), textAlign: TextAlign.center),
            ),
    );
  }

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: context.pk.tinteMatt,
          letterSpacing: 0.4,
        ),
      ),
    ),
  );

  Widget _line(
    BuildContext context,
    IconData icon,
    String text, {
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: context.pk.tinte),
          ),
        ),
      ],
    ),
  );

  List<Widget> _body(BuildContext context) {
    final d = _data;
    final pk = context.pk;
    final state = d.state;
    final slot = widget.slot;
    return [
      ..._attention(context),
      if (_decisions.isNotEmpty) ...[
        _heading(context, tr('uxr.toDecide', {'n': _decisions.length})),
        for (final decision in _decisions)
          Padding(
            key: _keys[decision.id],
            padding: const EdgeInsets.only(bottom: 10),
            child: reportDecisionCard(
              state: widget.controller.state,
              decision: decision,
              onAnswer: (choice) => _answer(decision, choice),
            ),
          ),
      ],
      if (d.important.isNotEmpty) ...[
        _heading(context, tr('uxr.important')),
        for (final e in d.important)
          if (isDrama(e, slot))
            ...dramaRows(context, [e], slot)
          else
            recapEventRow(context, e, slot, state: state),
      ],
      _heading(context, tr('uxr.ledger')),
      _table(context, _ledgerRows(context), withDelta: true),
      ..._ledgerNotes(context),
      _heading(context, tr('uxr.status')),
      for (final e in d.upkeepNews)
        if (e.type == 'titlePromoted')
          _line(
            context,
            Icons.military_tech,
            tr('game.titlePromotedLine', {
              'title': titleName(state.realm(slot).titleClass),
            }),
            color: pk.messingDunkel,
          ),
      _table(context, _statusRows(context), withDelta: true, header: false),
      if (d.ownNewsCount > 0 ||
          d.sections.players.isNotEmpty ||
          worldNewsCount(d.sections) > 0)
        const SizedBox(height: 12),
      if (d.ownNewsCount > 0)
        _collapsed(context, tr('uxr.ownNews', {'n': d.ownNewsCount}), [
          ...dramaRows(context, d.moreDrama, slot),
          for (final e in d.ownRest)
            recapEventRow(context, e, slot, state: state),
        ]),
      if (d.sections.players.isNotEmpty)
        _collapsed(
          context,
          tr('uxr.playerNews', {'n': d.sections.players.length}),
          playerNewsRows(context, d.sections, slot, state: state),
        ),
      if (worldNewsCount(d.sections) > 0)
        _collapsed(
          context,
          tr('uxr.worldNews', {'n': worldNewsCount(d.sections)}),
          worldNewsRows(context, d.sections, slot, state: state),
        ),
    ];
  }

  /// Deadlines first (review 13/07): bankruptcy, uprising, hunger.
  List<Widget> _attention(BuildContext context) {
    final d = _data;
    final pk = context.pk;
    final state = d.state;
    final danger = pk.zinnoberAufPergament;
    final lines = <Widget>[
      if (d.debtWarning != null)
        _line(
          context,
          Icons.money_off,
          describeEvent(d.debtWarning!, state: state),
          color: danger,
        ),
      if (d.lowPopularity && !state.isClassic)
        _line(
          context,
          Icons.local_fire_department,
          tr('game.uprisingRisk', {'limit': gc.uprisingPopularity}),
          color: danger,
        ),
      if (d.foodShort)
        _line(
          context,
          Icons.agriculture,
          tr('game.foodShortLine', {
            'fed': d.foodStock,
            'need': d.foodNeed,
            'percent': d.foodStock * 100 ~/ d.foodNeed,
          }),
          color: danger,
        ),
      if (d.foodShort && d.missing != 0)
        _line(context, Icons.grass, switch (d.missing) {
          null => tr('game.foodTooManySoldiers'),
          1 => tr('game.foodMissingOne'),
          _ => tr('game.foodMissingMany', {'n': d.missing}),
        }, color: danger),
      if (d.n('hungerTaxLoss') > 0)
        _line(
          context,
          Icons.money_off,
          tr('game.foodTaxLoss', {'tax': d.n('hungerTaxLoss')}),
          color: danger,
        ),
      if (d.foodShort && d.n('foodPopularity') < 0)
        _line(
          context,
          Icons.heart_broken,
          tr('game.foodPopularityLoss', {'pop': d.n('foodPopularity')}),
          color: danger,
        ),
      if (d.n('famineLoss') > 0)
        _line(
          context,
          Icons.warning_amber,
          tr('game.famineLine', {'loss': d.n('famineLoss')}),
          color: danger,
        ),
    ];
    if (lines.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      Semantics(
        container: true,
        liveRegion: true,
        child: Container(
          key: const ValueKey('report-attention'),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: danger, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.warning_amber, color: danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('uxr.attention'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: danger,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ...lines,
            ],
          ),
        ),
      ),
    ];
  }

  List<_Row> _ledgerRows(BuildContext context) {
    final d = _data;
    final pk = context.pk;
    final realm = d.state.realm(widget.slot);
    int? negated(int? v) => v == null ? null : -v;
    return [
      _Row(
        tr('uxr.rowTax'),
        _taler(d.n('tax'), sign: true),
        delta: d.delta('tax'),
      ),
      if (d.n('harborIncome') > 0)
        _Row(
          tr('uxr.rowHarbors'),
          _taler(d.n('harborIncome'), sign: true),
          delta: d.delta('harborIncome'),
        ),
      for (final e in d.upkeepNews)
        if (e.type == 'shipsReturned')
          () {
            final returned = e.payload['returned'] as int;
            final invested = e.payload['invested'] as int;
            return _Row(
              tr('uxr.rowShips'),
              _taler(returned - invested, sign: true),
              detail: tr('uxr.rowShipsDetail', {
                'returned': returned,
                'invested': invested,
              }),
              amountColor: returned < invested ? pk.zinnoberAufPergament : null,
            );
          }(),
      // A part that is zero is left out — "Tribut: −0 T" read as a
      // mystery charge. Their change is the change of the (negative)
      // amount: a higher charge shows as a minus.
      if (d.n('tribute') > 0)
        _Row(
          tr('uxr.rowTribute'),
          _taler(-d.n('tribute'), sign: true),
          delta: negated(d.delta('tribute')),
        ),
      if (d.n('wages') > 0)
        _Row(
          tr('uxr.rowWages'),
          _taler(-d.n('wages'), sign: true),
          delta: negated(d.delta('wages')),
        ),
      _Row(
        tr('treasury'),
        _taler(realm.treasury),
        delta: d.delta('treasury'),
        bold: true,
        amountColor: realm.treasury < 0 ? pk.zinnoberAufPergament : null,
      ),
    ];
  }

  /// Money that is no ledger line: an office pot waiting to be taken, the
  /// tax rate's popularity swing.
  List<Widget> _ledgerNotes(BuildContext context) {
    final d = _data;
    final pk = context.pk;
    final state = d.state;
    final realm = state.realm(widget.slot);
    return [
      // The office holder's pot waits for the explicit "Staatskasse
      // plündern" action (Dynastie-Menü). Classic pays it automatically.
      if (!state.isClassic &&
          state.kaiserId != null &&
          realm.rulerId == state.kaiserId &&
          state.kaiserPot > 0)
        _line(
          context,
          Icons.account_balance_wallet,
          tr('game.kaiserPotLine', {'amount': state.kaiserPot}),
          color: pk.moosAufPergament,
        ),
      if (!state.isClassic &&
          state.sultanId != null &&
          realm.rulerId == state.sultanId &&
          state.sultanPot > 0)
        _line(
          context,
          Icons.account_balance_wallet,
          tr('game.sultanPotLine', {'amount': state.sultanPot}),
          color: pk.moosAufPergament,
        ),
      if (gc.currentFavourites(state)?.paid[realm.rulerId]?[state.year]
          case final amount?)
        _line(
          context,
          Icons.payments,
          tr('game.favouriteLine', {'amount': amount}),
          color: pk.moosAufPergament,
        ),
      // The tax RATE's yearly popularity swing (§7.1 tuning): without it a
      // realm at 200 % would bleed popularity with nothing naming the cause.
      if (d.n('taxPopularity') != 0)
        _line(
          context,
          Icons.sentiment_satisfied_alt,
          tr('game.taxPopularityLine', {
            'rate': realm.taxRate,
            'pop': _signed(d.n('taxPopularity')),
          }),
          color: d.n('taxPopularity') < 0 ? pk.zinnoberAufPergament : null,
        ),
    ];
  }

  List<_Row> _statusRows(BuildContext context) {
    final d = _data;
    final pk = context.pk;
    final realm = d.state.realm(widget.slot);
    // The year-on-year change includes settlements founded and land won
    // or lost since; a game saved before the snapshot falls back to growth.
    final populationChange = d.delta('population') ?? d.n('populationDelta');
    return [
      _Row(
        tr('uxr.rowPopulation'),
        '${realm.population}',
        delta: populationChange,
      ),
      _Row(
        tr('popularity'),
        '${realm.popularity}',
        detail: popularityTier(realm.popularity),
        amountColor: d.lowPopularity ? pk.zinnoberAufPergament : null,
      ),
      _Row(tr('uxr.rowMoves'), '${realm.movementPoints}'),
    ];
  }

  /// A ledger table: item, amount (right, tabular), change with sign AND
  /// color. Large text stacks label over numbers instead of squeezing the
  /// label column to a word per line.
  Widget _table(
    BuildContext context,
    List<_Row> rows, {
    required bool withDelta,
    bool header = true,
  }) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyLarge?.copyWith(color: pk.tinte);
    final numbers = base?.copyWith(fontFeatures: pkTabular);
    final headStyle = theme.textTheme.labelMedium?.copyWith(
      color: pk.tinteMatt,
      fontWeight: FontWeight.w700,
    );
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.5;

    Widget deltaText(_Row r) {
      final v = r.delta;
      final color = v == null || v == 0
          ? pk.tinteMatt
          : (v > 0 ? pk.moosAufPergament : pk.zinnoberAufPergament);
      return Text(
        v == null ? (withDelta && header ? '—' : '') : _signed(v),
        textAlign: TextAlign.end,
        style: numbers?.copyWith(color: color),
      );
    }

    Widget amountText(_Row r) => Text(
      r.amount,
      textAlign: TextAlign.end,
      style: numbers?.copyWith(
        color: r.amountColor ?? pk.tinte,
        fontWeight: r.bold ? FontWeight.w700 : null,
      ),
    );

    Widget label(_Row r) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          r.label,
          style: base?.copyWith(fontWeight: r.bold ? FontWeight.w700 : null),
        ),
        if (r.detail != null)
          Text(
            r.detail!,
            style: theme.textTheme.bodySmall?.copyWith(color: pk.tinteMatt),
          ),
      ],
    );

    final line = BorderSide(color: pk.pergamentLinie);
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header)
            Text(
              '${tr('uxr.colAmount')} · ${tr('uxr.colDelta')}',
              textAlign: TextAlign.end,
              style: headStyle,
            ),
          for (final r in rows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(border: Border(bottom: line)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label(r),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 16,
                    children: [amountText(r), if (withDelta) deltaText(r)],
                  ),
                ],
              ),
            ),
        ],
      );
    }
    Widget cell(Widget child) =>
        Padding(padding: const EdgeInsets.fromLTRB(0, 7, 12, 7), child: child);
    return Table(
      columnWidths: {
        0: const FlexColumnWidth(),
        1: const IntrinsicColumnWidth(),
        if (withDelta) 2: const IntrinsicColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      children: [
        if (header)
          TableRow(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: pk.pergamentLinie, width: 1.5),
              ),
            ),
            children: [
              cell(Text(tr('uxr.colItem'), style: headStyle)),
              cell(
                Text(
                  tr('uxr.colAmount'),
                  textAlign: TextAlign.end,
                  style: headStyle,
                ),
              ),
              if (withDelta)
                cell(
                  Text(
                    tr('uxr.colDelta'),
                    textAlign: TextAlign.end,
                    style: headStyle,
                  ),
                ),
            ],
          ),
        for (final (i, r) in rows.indexed)
          TableRow(
            decoration: i == rows.length - 1
                ? null
                : BoxDecoration(border: Border(bottom: line)),
            children: [
              cell(label(r)),
              cell(amountText(r)),
              if (withDelta)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: deltaText(r),
                ),
            ],
          ),
      ],
    );
  }

  /// A collapsed log with its count (design 2026-12-04, 48 dp head).
  Widget _collapsed(BuildContext context, String title, List<Widget> rows) {
    final pk = context.pk;
    final edge = Border(top: BorderSide(color: pk.pergamentLinie, width: 1.5));
    return ExpansionTile(
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: pk.tinte,
        ),
      ),
      minTileHeight: 48,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      textColor: pk.tinte,
      collapsedTextColor: pk.tinte,
      iconColor: pk.tinteMatt,
      collapsedIconColor: pk.tinteMatt,
      shape: edge,
      collapsedShape: edge,
      children: rows,
    );
  }
}
