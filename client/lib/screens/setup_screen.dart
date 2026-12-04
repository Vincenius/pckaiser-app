import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' hide World;

import '../l10n/strings.dart';
import '../services/local_game_session.dart';
import '../services/save_service.dart';
import '../widgets/advanced_options.dart';
import '../widgets/empire_card.dart';
import '../widgets/ruleset_picker.dart';
import 'game_screen.dart';

class _PlayerDraft {
  _PlayerDraft(int defaultSlot)
    : name = TextEditingController(),
      dorf = TextEditingController(text: cityNames[defaultSlot - 1]),
      countrySlot = defaultSlot;

  final TextEditingController name;
  final TextEditingController dorf;

  /// Lets a failed start jump straight to an empty founder name.
  final FocusNode nameFocus = FocusNode();

  /// Realm slot 1–30, or null = drawn at random when the game starts.
  int? countrySlot;
  int gender = 0;

  /// Map color (ARGB), or null = the slot-derived default.
  int? color;
}

/// New-game setup (§5 + PROJECT_REQUIREMENTS smart defaults): slot name,
/// 1–16 players with founder/gender/country/Dorf, Reformation and Ottoman
/// years (pre-filled 1020/1040, validated ≥ 1011).
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.saves});

  final SaveService saves;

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
  final List<_PlayerDraft> _players = [_PlayerDraft(1)];
  // Removed drafts are disposed with the screen, not immediately — their
  // TextFields may still be attached during the removal frame.
  final List<_PlayerDraft> _removedPlayers = [];
  bool _starting = false;

  /// Set by the first start attempt with an empty name: from then on the
  /// name fields show their error in place until filled in.
  bool _showNameErrors = false;
  // Deviation from the original — on by default for new games.
  bool _genderEqualSuccession = true;
  bool _suggestChildNames = true;
  AiDifficulty _aiDifficulty = AiDifficulty.mittel;
  Ruleset _ruleset = Ruleset.modern;
  MapSize _mapSize = MapSize.gross;
  int _realmCount = MapSize.gross.defaultRealmCount;

  @override
  void initState() {
    super.initState();
    _suggestSlotName();
  }

  /// Pre-fills the first free "Partie N", so the second game is not named
  /// like the first one again. A name the player already typed stays.
  Future<void> _suggestSlotName() async {
    final initial = _slotName.text;
    for (var n = 1; ; n++) {
      final name = tr('setup.defaultSlotName', {'n': n});
      if (!await widget.saves.exists(name)) {
        if (mounted && _slotName.text == initial) _slotName.text = name;
        return;
      }
    }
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
    _slotName.dispose();
    _slotNameFocus.dispose();
    _reformation.dispose();
    _ottoman.dispose();
    _warStart.dispose();
    for (final p in _players.followedBy(_removedPlayers)) {
      p.name.dispose();
      p.dorf.dispose();
      p.nameFocus.dispose();
    }
    super.dispose();
  }

  Future<void> _start() async {
    // Empty names are marked at their field (and focused) instead of in a
    // snackbar the player would have to map back to the right card.
    final emptyName = [
      if (_slotName.text.trim().isEmpty) _slotNameFocus,
      for (final p in _players)
        if (p.name.text.trim().isEmpty) p.nameFocus,
    ];
    if (emptyName.isNotEmpty) {
      setState(() => _showNameErrors = true);
      emptyName.first.requestFocus();
      return;
    }
    final error = _validate();
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    // Starting a game writes the save immediately — never silently destroy
    // an existing slot (the name field is pre-filled with a default!).
    if (await widget.saves.exists(_slotName.text.trim())) {
      if (!mounted) return;
      final overwrite = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('setup.overwriteTitle')),
          content: Text(
            tr('setup.overwriteBody', {'name': _slotName.text.trim()}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('setup.overwrite')),
            ),
          ],
        ),
      );
      if (overwrite != true) return;
    }
    if (!mounted) return;
    setState(() => _starting = true);
    final LocalGameSession session;
    try {
      session = await _createSession();
    } on Object catch (e) {
      // Stay on the form with everything the player entered.
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('game.loadFailed', {'error': e}))),
      );
      return;
    }
    if (!mounted) return;
    // push + pop (not pushReplacement): replacing this route would resolve
    // the home screen's await immediately, so its save list would refresh
    // before the game exists instead of when the player returns to it.
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen.create(session: session)),
    );
    if (mounted) Navigator.of(context).pop();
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
      genderEqualSuccession: _genderEqualSuccession,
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
    return Scaffold(
      appBar: AppBar(title: Text(tr('newGame'))),
      body: ListView(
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
          for (var i = 0; i < _players.length; i++) _playerCard(i),
          const SizedBox(height: 8),
          if (_players.length < _maxPlayers)
            OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _players.add(_PlayerDraft(_nextFreeSlot()))),
              icon: const Icon(Icons.person_add),
              label: Text(tr('setup.addPlayer')),
            ),
          const SizedBox(height: 24),
          RulesetPicker(
            value: _ruleset,
            // Each ruleset brings its own succession default; the switch
            // below stays free to change.
            onChanged: (v) => setState(() {
              _ruleset = v;
              _genderEqualSuccession = v == Ruleset.modern;
            }),
          ),
          const SizedBox(height: 24),
          AdvancedOptionsCard(
            reformation: _reformation,
            ottoman: _ottoman,
            warStart: _warStart,
            mapSize: _mapSize,
            onMapSizeChanged: _applyMapSize,
            realmCount: _realmCount,
            onRealmCountChanged: _applyRealmCount,
            aiDifficulty: _aiDifficulty,
            onAiDifficultyChanged: (v) => setState(() => _aiDifficulty = v),
            genderEqualSuccession: _genderEqualSuccession,
            onGenderEqualSuccessionChanged: (v) =>
                setState(() => _genderEqualSuccession = v),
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
            child: Text(tr('setup.startGame')),
          ),
        ),
      ),
    );
  }

  Widget _playerCard(int i) {
    final p = _players[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: EmpireCard(
        name: p.name,
        nameLabel: tr('setup.founderNameLabel'),
        nameFocusNode: p.nameFocus,
        emptyNameError: _showNameErrors ? tr('setup.errorFounderName') : null,
        nameMaxLength: maxNameLength,
        dorf: p.dorf,
        gender: p.gender,
        onGenderChanged: (v) => setState(() => p.gender = v),
        countrySlot: p.countrySlot,
        onCountryChanged: (v) => setState(() => p.countrySlot = v),
        color: p.color,
        onColorChanged: (v) => setState(() => p.color = v),
        takenColors: {
          for (final other in _players)
            if (!identical(other, p) && other.color != null) other.color!,
        },
        maxSlot: _realmCount,
        randomDorfHint: tr('setup.randomDorfHint'),
        header: Row(
          children: [
            Text(
              tr('setup.playerN', {'n': i + 1}),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const Spacer(),
            if (_players.length > 1)
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: tr('setup.removePlayer'),
                onPressed: () =>
                    setState(() => _removedPlayers.add(_players.removeAt(i))),
              ),
          ],
        ),
      ),
    );
  }
}
