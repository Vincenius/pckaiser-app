import 'package:material_ui/material_ui.dart';
import 'package:game_core/game_core.dart' hide World;

import '../l10n/strings.dart';
import '../services/local_game_session.dart';
import '../services/save_service.dart';
import '../services/settings_service.dart';
import '../theme/pk_theme.dart';
import '../widgets/advanced_options.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empire_card.dart';
import '../widgets/ruleset_picker.dart';
import '../widgets/setup_player_row.dart';
import 'game_screen.dart';

class _PlayerDraft {
  _PlayerDraft(int defaultSlot, {String? name})
    : name = TextEditingController(text: name ?? ''),
      dorf = TextEditingController(text: cityNames[defaultSlot - 1]),
      countrySlot = defaultSlot;

  final TextEditingController name;
  final TextEditingController dorf;

  /// Lets a failed start jump straight to an empty founder name.
  final FocusNode nameFocus = FocusNode();
  final FocusNode dorfFocus = FocusNode();

  /// The compact row of players 2+, to scroll a faulty one into view.
  final GlobalKey rowKey = GlobalKey();

  /// Realm slot 1–30, or null = drawn at random when the game starts.
  int? countrySlot;
  int gender = 0;

  /// Map color (ARGB), or null = the slot-derived default.
  int? color;
}

/// New-game setup (§5 + PROJECT_REQUIREMENTS smart defaults): slot name,
/// 1–16 players with founder/gender/country/Dorf, Reformation and Ottoman
/// years (pre-filled 1020/1040, validated ≥ 1011).
///
/// Layout after the design review 2026-12-04 (M09): player 1 edited in
/// place, players 2+ as compact rows with an edit sheet, ruleset right
/// below, advanced options collapsed with a one-line summary, the start
/// button pinned; leaving with changes asks first.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.saves,
    this.initialRealm,
    this.initialName,
  });

  final SaveService saves;

  /// Prefill for player 1 (the tutorial's end starts an own game with the
  /// tutorial's land and founder): realm slot, null = the default (1).
  final int? initialRealm;

  /// Prefill for player 1's founder name.
  final String? initialName;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _slotName = TextEditingController(
    text: tr('setup.defaultSlotName', {'n': 1}),
  );
  final _slotNameFocus = FocusNode();
  final _reformation = TextEditingController(text: '$defaultReformationYear');
  final _ottoman = TextEditingController(text: '$defaultOttomanYear');
  final _warStart = TextEditingController(text: '$defaultWarStartYear');
  late final List<_PlayerDraft> _players = [
    _PlayerDraft(widget.initialRealm ?? 1, name: widget.initialName),
  ];
  // Removed drafts are disposed with the screen, not immediately — their
  // TextFields may still be attached during the removal frame.
  final List<_PlayerDraft> _removedPlayers = [];
  bool _starting = false;

  /// Set by the first start attempt with an empty name: from then on the
  /// name fields show their error in place until filled in.
  bool _showNameErrors = false;
  bool _suggestChildNames = true;
  AiDifficulty _aiDifficulty = AiDifficulty.mittel;
  Ruleset _ruleset = Ruleset.modern;
  MapSize _mapSize = MapSize.gross;
  int _realmCount = MapSize.gross.defaultRealmCount;

  final _scroll = ScrollController();
  final _advanced = ExpansibleController();
  final _advancedKey = GlobalKey();

  /// A save with the typed name exists: an inline hint under the field and
  /// "Überschreiben und starten" on the button replace the old dialog.
  bool _slotExists = false;
  int _existsGen = 0;

  /// The form as first shown — leaving with anything else asks first.
  late String _pristine;

  @override
  void initState() {
    super.initState();
    // The tutorial's end brings its own realm and founder.
    if (widget.initialRealm == null && widget.initialName == null) {
      _restoreLastSetup();
    }
    _pristine = _snapshot();
    _slotName.addListener(_checkSlotName);
    _suggestSlotName();
  }

  /// Prefills everything but the save name with the last local game
  /// started. Values this build does not know fall back to the defaults.
  void _restoreLastSetup() {
    final last = SettingsService.instance?.lastLocalSetup;
    if (last == null) return;
    try {
      final mapSize = MapSize.values.asNameMap()[last['mapSize']] ?? _mapSize;
      final realmCount = (last['realmCount'] as int).clamp(
        mapSize.minRealmCount,
        mapSize.maxRealmCount,
      );
      final usedSlots = <int>{};
      final players = [
        for (final p in (last['players'] as List).cast<Map>().take(
          realmCount < 16 ? realmCount : 16,
        ))
          () {
            final slot = p['countrySlot'] as int?;
            final valid =
                slot != null &&
                slot >= 1 &&
                slot <= realmCount &&
                usedSlots.add(slot);
            return (
              name: p['name'] as String,
              dorf: p['dorf'] as String,
              slot: valid ? slot : null,
              gender: p['gender'] == 1 ? 1 : 0,
              color: p['color'] as int?,
            );
          }(),
      ];
      final reformation = last['reformation'] as String;
      final ottoman = last['ottoman'] as String;
      final warStart = last['warStart'] as String;
      if (players.isEmpty) return;
      // Everything parsed: only now touch the form.
      _mapSize = mapSize;
      _realmCount = realmCount;
      _ruleset = Ruleset.values.asNameMap()[last['ruleset']] ?? _ruleset;
      _aiDifficulty =
          AiDifficulty.values.asNameMap()[last['aiDifficulty']] ??
          _aiDifficulty;
      _suggestChildNames = last['suggestChildNames'] != false;
      _reformation.text = reformation;
      _ottoman.text = ottoman;
      _warStart.text = warStart;
      _removedPlayers.addAll(_players);
      _players
        ..clear()
        ..addAll([
          for (final p in players)
            _PlayerDraft(p.slot ?? 1, name: p.name)
              ..dorf.text = p.dorf
              ..countrySlot = p.slot
              ..gender = p.gender
              ..color = p.color,
        ]);
    } on Object {
      // Unreadable entry: keep the defaults.
    }
  }

  Future<void> _rememberSetup() async {
    try {
      await SettingsService.instance?.rememberLocalSetup({
        'mapSize': _mapSize.name,
        'realmCount': _realmCount,
        'ruleset': _ruleset.name,
        'aiDifficulty': _aiDifficulty.name,
        'suggestChildNames': _suggestChildNames,
        'reformation': _reformation.text,
        'ottoman': _ottoman.text,
        'warStart': _warStart.text,
        'players': [
          for (final p in _players)
            {
              'name': p.name.text.trim(),
              'dorf': p.dorf.text.trim(),
              'countrySlot': p.countrySlot,
              'gender': p.gender,
              'color': p.color,
            },
        ],
      });
    } on Object {
      // Only a convenience: a failed write must not stop the start.
    }
  }

  /// Pre-fills the first free "Partie N", so the second game is not named
  /// like the first one again. A name the player already typed stays.
  Future<void> _suggestSlotName() async {
    final initial = _slotName.text;
    for (var n = 1; ; n++) {
      final name = tr('setup.defaultSlotName', {'n': n});
      if (!await widget.saves.exists(name)) {
        if (mounted && _slotName.text == initial) {
          final untouched = _snapshot() == _pristine;
          _slotName.text = name;
          // The suggestion is not a change of the player's.
          if (untouched) _pristine = _snapshot();
        }
        return;
      }
    }
  }

  String _lastChecked = '';

  Future<void> _checkSlotName() async {
    final name = _slotName.text.trim();
    if (name == _lastChecked) return;
    _lastChecked = name;
    final gen = ++_existsGen;
    final exists = name.isNotEmpty && await widget.saves.exists(name);
    if (!mounted || gen != _existsGen) return;
    if (exists != _slotExists) setState(() => _slotExists = exists);
  }

  String _snapshot() => [
    _slotName.text,
    _reformation.text,
    _ottoman.text,
    _warStart.text,
    _suggestChildNames,
    _aiDifficulty,
    _ruleset,
    _mapSize,
    _realmCount,
    for (final p in _players) ...[
      p.name.text,
      p.dorf.text,
      p.countrySlot,
      p.gender,
      p.color,
    ],
  ].join('|');

  /// Back (app bar or system): changed values are only discarded after a
  /// confirmation.
  Future<void> _leave() async {
    if (_snapshot() == _pristine) {
      Navigator.of(context).pop();
      return;
    }
    final discard = await confirmAction(
      context,
      title: tr('uxl.discardSetupTitle'),
      body: tr('uxl.discardSetupBody'),
      confirmLabel: tr('uxl.discard'),
      destructive: true,
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  /// Human players are capped by the seats in play (and the original's 16).
  int get _maxPlayers => _realmCount < 16 ? _realmCount : 16;

  int _nextFreeSlot() {
    for (var slot = 1; slot <= _realmCount; slot++) {
      if (!_players.any((p) => p.countrySlot == slot)) return slot;
    }
    return 1;
  }

  /// A new map size resets the realm count to its default; player-chosen
  /// countries beyond the new count fall back to "Zufällig" (clearing an
  /// auto-filled Dorf like a manual switch to Zufällig would).
  void _applyMapSize(MapSize size) {
    setState(() {
      _mapSize = size;
      _setRealmCount(size.defaultRealmCount);
    });
  }

  void _applyRealmCount(int count) {
    setState(() => _setRealmCount(count));
  }

  void _setRealmCount(int count) {
    _realmCount = count;
    for (final p in _players) {
      final slot = p.countrySlot;
      if (slot == null || slot <= count) continue;
      p.countrySlot = null;
      final dorf = p.dorf.text.trim();
      if (dorf.isEmpty || cityNames.contains(dorf)) p.dorf.text = '';
    }
  }

  String? _validate() {
    final yearError = validateEventYears(
      reformation: _reformation.text,
      ottoman: _ottoman.text,
      warStart: _warStart.text,
    );
    if (yearError != null) return yearError;
    if (_players.length > _maxPlayers) {
      return tr('setup.errorTooManyPlayers', {
        'players': _players.length,
        'realms': _realmCount,
      });
    }
    if (_players.any((p) => (p.countrySlot ?? 0) > _realmCount)) {
      return tr('setup.errorCountryOutOfRange', {'realms': _realmCount});
    }
    for (final p in _players) {
      // With a random country the Dorf may stay empty — it falls back to
      // the drawn realm's historical first village.
      if (p.countrySlot != null && p.dorf.text.trim().isEmpty) {
        return tr('setup.errorDorfName');
      }
    }
    final chosen = _players.map((p) => p.countrySlot).whereType<int>();
    if (chosen.length != chosen.toSet().length) {
      return tr('setup.errorDuplicateCountry');
    }
    return null;
  }

  @override
  void dispose() {
    _slotName.removeListener(_checkSlotName);
    _scroll.dispose();
    _advanced.dispose();
    _slotName.dispose();
    _slotNameFocus.dispose();
    _reformation.dispose();
    _ottoman.dispose();
    _warStart.dispose();
    for (final p in _players.followedBy(_removedPlayers)) {
      p.name.dispose();
      p.dorf.dispose();
      p.nameFocus.dispose();
      p.dorfFocus.dispose();
    }
    super.dispose();
  }

  /// Set before the first await of [_start]: `_starting` only turns on
  /// after the overwrite check, so a quick double tap ran [_start] twice
  /// and created two games in the same slot.
  bool _startInFlight = false;

  Future<void> _start() async {
    if (_startInFlight) return;
    _startInFlight = true;
    try {
      await _startGame();
    } finally {
      _startInFlight = false;
    }
  }

  Future<void> _startGame() async {
    // Errors are marked at their field, which is scrolled into view and
    // focused (design review 02/09) — no snackbar to map back to a card.
    if (_slotName.text.trim().isEmpty) {
      setState(() => _showNameErrors = true);
      _slotNameFocus.requestFocus();
      return;
    }
    for (final (i, p) in _players.indexed) {
      if (p.name.text.trim().isNotEmpty) continue;
      setState(() => _showNameErrors = true);
      if (i == 0) {
        p.nameFocus.requestFocus();
      } else {
        await _editPlayer(i, focusName: true);
      }
      return;
    }
    final yearError = validateEventYears(
      reformation: _reformation.text,
      ottoman: _ottoman.text,
      warStart: _warStart.text,
    );
    if (yearError != null) {
      // The year fields show their error in place; open the card.
      _advanced.expand();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _advancedKey.currentContext;
        if (target != null && target.mounted) {
          Scrollable.ensureVisible(
            target,
            duration: const Duration(milliseconds: 250),
          );
        }
      });
      return;
    }
    for (final (i, p) in _players.indexed) {
      // With a random country the Dorf may stay empty — it falls back to
      // the drawn realm's historical first village.
      if (p.countrySlot == null || p.dorf.text.trim().isNotEmpty) continue;
      if (i == 0) {
        p.dorfFocus.requestFocus();
      } else {
        await _editPlayer(i);
      }
      _toast(tr('setup.errorDorfName'));
      return;
    }
    final error = _validate();
    if (error != null) {
      _toast(error);
      return;
    }
    // Starting a game writes the save immediately — never silently destroy
    // an existing slot (the name field is pre-filled with a default!). The
    // button already says "Überschreiben und starten"; a save that showed
    // up since the last check only changes the button.
    final exists = await widget.saves.exists(_slotName.text.trim());
    if (!mounted) return;
    if (exists && !_slotExists) {
      setState(() => _slotExists = true);
      return;
    }
    setState(() => _starting = true);
    final LocalGameSession session;
    try {
      session = await _createSession();
    } on Object catch (e) {
      // Stay on the form with everything the player entered.
      if (!mounted) return;
      setState(() => _starting = false);
      _toast(tr('game.loadFailed', {'error': e}));
      return;
    }
    await _rememberSetup();
    if (!mounted) return;
    // push + pop (not pushReplacement): replacing this route would resolve
    // the home screen's await immediately, so its save list would refresh
    // before the game exists instead of when the player returns to it.
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen.create(session: session)),
    );
    if (mounted) Navigator.of(context).pop();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<LocalGameSession> _createSession() {
    final setup = GameSetup(
      // "Zufällig" countries (null slot) and their empty Dorf names are
      // resolved inside newGame from the game seed, so the draw is part
      // of the reproducible setup.
      humans: [
        for (final p in _players)
          HumanPlayerSetup(
            founderName: p.name.text.trim(),
            gender: p.gender,
            countrySlot: p.countrySlot,
            dorfName: p.dorf.text.trim(),
            color: p.color,
          ),
      ],
      reformationYear: int.parse(_reformation.text),
      ottomanYear: int.parse(_ottoman.text),
      warStartYear: int.parse(_warStart.text),
      suggestChildNames: _suggestChildNames,
      aiDifficulty: _aiDifficulty,
      ruleset: _ruleset,
      mapSize: _mapSize,
      realmCount: _realmCount,
      seed: DateTime.now().microsecondsSinceEpoch & 0xFFFFFFFF,
    );
    return LocalGameSession.create(
      slotName: _slotName.text.trim(),
      setup: setup,
      saves: widget.saves,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pk = context.pk;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_starting) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _leave),
          title: Text(tr('newGame')),
        ),
        body: ListView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          children: [
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _slotName,
              builder: (context, value, _) => TextField(
                controller: _slotName,
                focusNode: _slotNameFocus,
                maxLength: maxNameLength,
                decoration: InputDecoration(
                  labelText: tr('setup.slotNameLabel'),
                  errorText: _showNameErrors && value.text.trim().isEmpty
                      ? tr('setup.errorSlotName')
                      : null,
                  // Inline instead of a dialog at the start (02/10).
                  helperText: _slotExists ? tr('uxl.slotExists') : null,
                  helperMaxLines: 2,
                  helperStyle: theme.textTheme.bodySmall?.copyWith(
                    color: pk.messing,
                  ),
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _players.length == 1
                  ? tr('setup.playersHeading')
                  : tr('setup.playersHeadingCount', {
                      'count': _players.length,
                      'max': _maxPlayers,
                    }),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _playerCard(0),
            for (var i = 1; i < _players.length; i++) _playerRow(i),
            const SizedBox(height: 8),
            if (_players.length < _maxPlayers)
              OutlinedButton.icon(
                onPressed: _addPlayer,
                icon: const Icon(Icons.person_add),
                label: Text(tr('uxl.addPlayerHotSeat')),
              ),
            const SizedBox(height: 24),
            RulesetPicker(
              value: _ruleset,
              onChanged: (v) => setState(() => _ruleset = v),
            ),
            const SizedBox(height: 24),
            AdvancedOptionsCard(
              key: _advancedKey,
              controller: _advanced,
              reformation: _reformation,
              ottoman: _ottoman,
              warStart: _warStart,
              mapSize: _mapSize,
              onMapSizeChanged: _applyMapSize,
              realmCount: _realmCount,
              onRealmCountChanged: _applyRealmCount,
              aiDifficulty: _aiDifficulty,
              onAiDifficultyChanged: (v) => setState(() => _aiDifficulty = v),
              suggestChildNames: _suggestChildNames,
              onSuggestChildNamesChanged: (v) =>
                  setState(() => _suggestChildNames = v),
            ),
          ],
        ),
        // Pinned start button: reachable without scrolling past 16 players.
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton.icon(
            onPressed: _starting ? null : _start,
            icon: _starting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _slotExists
                    ? tr('uxl.overwriteAndStart')
                    : tr('setup.startGame'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Why [slot] is locked in a player's realm sheet: another player has it.
  String Function(int) _takenReasonFor(_PlayerDraft p) => (slot) {
    for (final (i, other) in _players.indexed) {
      if (!identical(other, p) && other.countrySlot == slot) {
        final name = other.name.text.trim();
        return tr('uxl.realmChosenBy', {
          'name': name.isEmpty ? tr('setup.playerN', {'n': i + 1}) : name,
        });
      }
    }
    return tr('uxl.realmTaken');
  };

  Widget _empireCard(int i, {Widget? header, StateSetter? sheetSetState}) {
    final p = _players[i];
    void update(VoidCallback change) {
      setState(change);
      sheetSetState?.call(() {});
    }

    return EmpireCard(
      name: p.name,
      nameLabel: tr('setup.founderNameLabel'),
      nameFocusNode: p.nameFocus,
      emptyNameError: _showNameErrors ? tr('setup.errorFounderName') : null,
      nameMaxLength: maxNameLength,
      dorf: p.dorf,
      dorfFocusNode: p.dorfFocus,
      gender: p.gender,
      onGenderChanged: (v) => update(() => p.gender = v),
      countrySlot: p.countrySlot,
      onCountryChanged: (v) => update(() => p.countrySlot = v),
      color: p.color,
      onColorChanged: (v) => update(() => p.color = v),
      takenColors: {
        for (final other in _players)
          if (!identical(other, p) && other.color != null) other.color!,
      },
      // Realms other players picked stay listed, locked with their name —
      // two players can no longer choose the same land.
      takenSlots: {
        for (final other in _players)
          if (!identical(other, p) && other.countrySlot != null)
            other.countrySlot!,
      },
      takenReason: _takenReasonFor(p),
      maxSlot: _realmCount,
      randomDorfHint: tr('setup.randomDorfHint'),
      header: header,
    );
  }

  /// Player 1 stays fully editable in place.
  Widget _playerCard(int i) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: _empireCard(
      i,
      header: Text(
        tr('setup.playerN', {'n': i + 1}),
        style: Theme.of(context).textTheme.titleSmall,
      ),
    ),
  );

  void _addPlayer() {
    setState(() => _players.add(_PlayerDraft(_nextFreeSlot())));
    _editPlayer(_players.length - 1, focusName: true);
  }

  void _removePlayer(int i) =>
      setState(() => _removedPlayers.add(_players.removeAt(i)));

  /// Players 2+: arms in the chosen color, name and land; "Ändern" opens
  /// the sheet (design review 02/03–04: three full cards were ~900 dp).
  Widget _playerRow(int i) {
    final p = _players[i];
    return SetupPlayerRow(
      key: p.rowKey,
      number: i + 1,
      name: p.name.text.trim(),
      slot: p.countrySlot,
      color: p.color,
      dorf: p.dorf.text.trim(),
      gender: p.gender,
      error: _showNameErrors && p.name.text.trim().isEmpty
          ? tr('setup.errorFounderName')
          : null,
      onEdit: () => _editPlayer(i),
      onRemove: () => _removePlayer(i),
    );
  }

  /// Name, gender, land, first village and color of player [i] in a sheet.
  Future<void> _editPlayer(int i, {bool focusName = false}) async {
    final key = _players[i].rowKey.currentContext;
    if (key != null) {
      await Scrollable.ensureVisible(
        key,
        duration: const Duration(milliseconds: 200),
      );
    }
    if (!mounted) return;
    if (focusName) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (i < _players.length) _players[i].nameFocus.requestFocus();
      });
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, sheetSetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('setup.playerN', {'n': i + 1}),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                _empireCard(i, sheetSetState: sheetSetState),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr('uxl.done')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}
