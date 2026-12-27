import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart' as gc;

import '../l10n/strings.dart' show tr;
import '../services/api_client.dart';
import '../services/match_setup.dart';
import '../widgets/advanced_options.dart';
import '../widgets/empire_card.dart';
import '../widgets/ruleset_picker.dart';

/// What the online setup screen was opened for — hosting shows the match
/// settings (timer, visibility, advanced options), joining only the empire.
enum OnlineSetupMode {
  /// Create a new match: match settings + own empire.
  host,

  /// Join via room code: code field + own empire.
  joinByCode,

  /// Join a public match from the open-games list: own empire only.
  joinPublic,
}

/// Everything the lobby needs after the screen closes: the (possibly
/// entered) room code and the player's setup choices.
class OnlineSetupResult {
  OnlineSetupResult({this.roomCode, required this.setup});

  /// Only set for [OnlineSetupMode.joinByCode].
  final String? roomCode;
  final MatchSetup setup;
}

/// Full-screen online match setup — same look as the local new-game screen
/// (sections, cards, pinned primary button) instead of the former dialog.
/// Pops with an [OnlineSetupResult]; the lobby performs the API calls.
class OnlineSetupScreen extends StatefulWidget {
  const OnlineSetupScreen({
    super.key,
    required this.mode,
    this.displayName,
    this.api,
    this.matchId,
  });

  final OnlineSetupMode mode;

  /// Pre-fills the founder name with the player's online name.
  final String? displayName;

  /// Client used to look up which countries are already taken so the
  /// EmpireCard can grey them out (both join modes; null when hosting).
  final ApiClient? api;

  /// The match being joined from the public list — its taken slots are
  /// fetched as soon as the screen opens. Null for [OnlineSetupMode.joinByCode]
  /// (the code is entered here, so the lookup fires once it is complete).
  final String? matchId;

  @override
  State<OnlineSetupScreen> createState() => _OnlineSetupScreenState();
}

class _OnlineSetupScreenState extends State<OnlineSetupScreen> {
  late final _founder = TextEditingController(text: widget.displayName ?? '');
  final _dorf = TextEditingController();
  final _roomCode = TextEditingController();
  final _roomCodeFocus = FocusNode();
  final _founderFocus = FocusNode();
  final _advanced = ExpansibleController();

  /// Set by a failed submit: the fields then show their errors in place.
  bool _showErrors = false;
  final _reformation = TextEditingController(
    text: '${gc.defaultReformationYear}',
  );
  final _ottoman = TextEditingController(text: '${gc.defaultOttomanYear}');
  final _warStart = TextEditingController(text: '${gc.defaultWarStartYear}');
  var _gender = 0;
  int? _slot;
  int? _color;
  int? _timeoutHours = 24;
  var _warRoundMinutes = 10;
  var _isPublic = false;
  var _suggestChildNames = true;
  var _aiDifficulty = gc.AiDifficulty.mittel;
  var _mapSize = gc.MapSize.gross;
  var _ruleset = gc.Ruleset.modern;
  var _realmCount = gc.MapSize.gross.defaultRealmCount;

  /// Countries already claimed by other players in the match being joined,
  /// and that match's realm count — both filled from an [openSlots] lookup
  /// so the EmpireCard can grey out taken realms. A stale response from an
  /// earlier room code must not overwrite a newer one, hence [_slotsGen].
  Set<int> _takenSlots = const {};
  Set<int> _takenColors = const {};
  int? _remoteRealmCount;
  int _slotsGen = 0;

  bool get _isHost => widget.mode == OnlineSetupMode.host;

  @override
  void initState() {
    super.initState();
    // Public join: the match id is known up front, so fetch immediately.
    if (widget.mode == OnlineSetupMode.joinPublic && widget.matchId != null) {
      _fetchOpenSlots(widget.matchId!);
    }
    // Join by code: the code is typed here — look up once it is complete.
    if (widget.mode == OnlineSetupMode.joinByCode) {
      _roomCode.addListener(_onRoomCodeChanged);
    }
  }

  void _onRoomCodeChanged() {
    final code = _roomCode.text.trim();
    if (code.length == 5) {
      _fetchOpenSlots(code);
      return;
    }
    // An incomplete code can't identify a match: a lookup still in flight
    // for the previous full code must not land now (it greyed out countries
    // of a match the player had already moved past).
    _slotsGen++;
    if (_takenSlots.isNotEmpty ||
        _takenColors.isNotEmpty ||
        _remoteRealmCount != null) {
      // Drop any stale hints.
      setState(() {
        _takenSlots = const {};
        _takenColors = const {};
        _remoteRealmCount = null;
      });
    }
  }

  Future<void> _fetchOpenSlots(String id) async {
    final api = widget.api;
    if (api == null) return;
    final gen = ++_slotsGen;
    try {
      final data = await api.openSlots(id);
      // Ignore a response the user has already moved past (newer code typed).
      if (!mounted || gen != _slotsGen) return;
      // Only a waiting match can still be joined; anything else has no free
      // seats to offer, so keep the plain full list.
      if (data['status'] != 'waiting') return;
      setState(() {
        _takenSlots = {
          for (final s in (data['taken_slots'] as List).cast<int>()) s,
        };
        // Additive key — an older server simply reports no taken colors.
        _takenColors = {
          for (final c
              in ((data['taken_colors'] as List?) ?? const []).cast<int>())
            c,
        };
        _remoteRealmCount = data['realm_count'] as int?;
        // A pre-selected country that turns out taken (or beyond the match's
        // realm count) falls back to "Zufällig" so the dropdown never holds
        // a greyed-out or out-of-range value.
        if (_slot != null &&
            (_takenSlots.contains(_slot) ||
                (_remoteRealmCount != null && _slot! > _remoteRealmCount!))) {
          _slot = null;
        }
        // Same for a color another player claimed in the meantime.
        if (_color != null && _takenColors.contains(_color)) _color = null;
      });
    } on Object {
      // Best-effort hint: on any failure keep the full list — the join call
      // still reports a taken country with a clear error.
    }
  }

  /// A new map size resets the realm count to its default; an own country
  /// pick beyond the new count falls back to "Zufällig".
  void _applyMapSize(gc.MapSize size) {
    setState(() {
      _mapSize = size;
      _setRealmCount(size.defaultRealmCount);
    });
  }

  /// Lowering the realm count below the host's own country pick drops it back
  /// to "Zufällig" — otherwise the EmpireCard dropdown would hold a value
  /// outside its (now shorter) item list.
  void _applyRealmCount(int count) {
    setState(() => _setRealmCount(count));
  }

  void _setRealmCount(int count) {
    _realmCount = count;
    if ((_slot ?? 0) > count) _slot = null;
  }

  @override
  void dispose() {
    _founder.dispose();
    _dorf.dispose();
    _roomCode.removeListener(_onRoomCodeChanged);
    _roomCode.dispose();
    _roomCodeFocus.dispose();
    _founderFocus.dispose();
    _advanced.dispose();
    _reformation.dispose();
    _ottoman.dispose();
    _warStart.dispose();
    super.dispose();
  }

  /// Errors are shown at their field, which gets the focus — no snackbar
  /// to map back to a section (design review 2026-12-04, 02/09).
  void _submit() {
    if (widget.mode == OnlineSetupMode.joinByCode &&
        _roomCode.text.trim().length != 5) {
      setState(() => _showErrors = true);
      _roomCodeFocus.requestFocus();
      return;
    }
    if (_founder.text.trim().isEmpty) {
      setState(() => _showErrors = true);
      _founderFocus.requestFocus();
      return;
    }
    if (_isHost &&
        validateEventYears(
              reformation: _reformation.text,
              ottoman: _ottoman.text,
              warStart: _warStart.text,
            ) !=
            null) {
      // The year fields show their error in place; open the card.
      _advanced.expand();
      return;
    }
    Navigator.pop(
      context,
      OnlineSetupResult(
        roomCode: widget.mode == OnlineSetupMode.joinByCode
            ? _roomCode.text.trim()
            : null,
        setup: MatchSetup(
          founderName: _founder.text.trim(),
          gender: _gender,
          countrySlot: _slot,
          color: _color,
          dorfName: _dorf.text.trim(),
          turnTimeoutHours: _timeoutHours,
          warRoundTimeoutSeconds: _warRoundMinutes * 60,
          // Just validated for hosts; joiners keep the untouched defaults.
          reformationYear: int.parse(_reformation.text),
          ottomanYear: int.parse(_ottoman.text),
          warStartYear: int.parse(_warStart.text),
          isPublic: _isPublic,
          suggestChildNames: _suggestChildNames,
          aiDifficulty: _aiDifficulty,
          mapSize: _mapSize,
          ruleset: _ruleset,
          realmCount: _realmCount,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isHost ? tr('online.newOnlineGame') : tr('online.joinGame'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.mode == OnlineSetupMode.joinByCode) ...[
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _roomCode,
              builder: (context, value, _) => TextField(
                controller: _roomCode,
                focusNode: _roomCodeFocus,
                maxLength: 5,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  // Room codes are 5 capital letters — uppercase as you type.
                  TextInputFormatter.withFunction(
                    (oldValue, newValue) =>
                        newValue.copyWith(text: newValue.text.toUpperCase()),
                  ),
                ],
                decoration: InputDecoration(
                  labelText: tr('online.roomCode'),
                  hintText: tr('online.roomCodeHint'),
                  errorText: _showErrors && value.text.trim().length != 5
                      ? tr('online.enterRoomCode')
                      : null,
                  errorMaxLines: 2,
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
          if (_isHost) ...[
            Text(tr('online.matchSection'), style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            _matchCard(theme),
            const SizedBox(height: 24),
          ],
          Text(tr('online.yourRealm'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          EmpireCard(
            name: _founder,
            nameLabel: tr('online.rulerName'),
            nameMaxLength: 20,
            nameFocusNode: _founderFocus,
            emptyNameError: _showErrors ? tr('online.rulerNeedsName') : null,
            dorf: _dorf,
            // Empty = the server names it after the drawn realm's village.
            randomDorfHint: tr('setup.randomDorfHint'),
            gender: _gender,
            onGenderChanged: (v) => setState(() => _gender = v),
            countrySlot: _slot,
            onCountryChanged: (v) => setState(() => _slot = v),
            color: _color,
            onColorChanged: (v) => setState(() => _color = v),
            // Hosts use the configured count; joiners fall back to the full
            // list until the openSlots lookup returns the match's real count.
            maxSlot: _isHost
                ? _realmCount
                : (_remoteRealmCount ?? gc.World.realmCount),
            // Countries and colors other players already claimed — greyed out.
            takenSlots: _takenSlots,
            takenColors: _takenColors,
          ),
          if (_isHost) ...[
            const SizedBox(height: 24),
            // Same place as in the local setup: below the realm, above the
            // advanced options.
            RulesetPicker(
              value: _ruleset,
              onChanged: (v) => setState(() => _ruleset = v),
            ),
            const SizedBox(height: 24),
            AdvancedOptionsCard(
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
              extras: [_warRoundRow()],
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton.icon(
          onPressed: _submit,
          icon: Icon(_isHost ? Icons.add : Icons.login),
          label: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_isHost ? tr('online.createGame') : tr('online.join')),
          ),
        ),
      ),
    );
  }

  /// Host-only match settings: turn timer and visibility.
  Widget _matchCard(ThemeData theme) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(tr('online.turnTimeLimit'))),
                DropdownButton<int?>(
                  value: _timeoutHours,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(tr('online.off')),
                    ),
                    const DropdownMenuItem(value: 12, child: Text('12 h')),
                    const DropdownMenuItem(value: 24, child: Text('24 h')),
                    const DropdownMenuItem(value: 48, child: Text('48 h')),
                    DropdownMenuItem(
                      value: 168,
                      child: Text(tr('online.sevenDays')),
                    ),
                  ],
                  onChanged: (v) => setState(() => _timeoutHours = v),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 8),
            // Label above full-width segments, like every setup picker.
            Text(tr('online.visibility')),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(tr('online.private')),
                  ),
                  ButtonSegment(value: true, label: Text(tr('online.public'))),
                ],
                selected: {_isPublic},
                onSelectionChanged: (s) => setState(() => _isPublic = s.first),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _isPublic ? tr('online.publicHint') : tr('online.privateHint'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _warRoundRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(child: Text(tr('online.warTurnTime'))),
          DropdownButton<int>(
            value: _warRoundMinutes,
            items: const [
              DropdownMenuItem(value: 5, child: Text('5 min')),
              DropdownMenuItem(value: 10, child: Text('10 min')),
              DropdownMenuItem(value: 15, child: Text('15 min')),
              DropdownMenuItem(value: 30, child: Text('30 min')),
            ],
            onChanged: (v) =>
                setState(() => _warRoundMinutes = v ?? _warRoundMinutes),
          ),
        ],
      ),
    );
  }
}
