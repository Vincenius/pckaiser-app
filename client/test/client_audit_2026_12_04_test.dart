import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:pckaiser/l10n/strings.dart';
import 'package:pckaiser/services/api_client.dart';
import 'package:pckaiser/services/local_game_session.dart';
import 'package:pckaiser/services/online_game_session.dart';
import 'package:pckaiser/services/save_service.dart';
import 'package:pckaiser/state/game_controller.dart';

/// Fixes from the client audit of 2026-12-04.

class _FlakySaves extends SaveService {
  _FlakySaves(super.dir);

  bool failing = false;

  @override
  Future<void> save(String slotName, GameState state, {DateTime? now}) {
    if (failing) throw const FileSystemException('disk full');
    return super.save(slotName, state, now: now);
  }
}

class _MovedOnApi implements ApiClient {
  _MovedOnApi(this.view);

  final Map<String, dynamic> view;

  /// The turn key the last end turn named.
  (int, int)? endedTurn;

  @override
  Future<Map<String, dynamic>> endTurn({
    required String matchId,
    required String playerId,
    required int turnYear,
    required int turnSlot,
  }) async {
    endedTurn = (turnYear, turnSlot);
    throw ApiError(403, 'not your turn');
  }

  @override
  Future<Map<String, dynamic>> match(String matchId, String playerId) async =>
      view;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

GameSetup _setup({int humans = 2}) => GameSetup(
  humans: [
    HumanPlayerSetup(
      founderName: 'Anna',
      gender: 1,
      countrySlot: 1,
      dorfName: 'A',
    ),
    if (humans > 1)
      HumanPlayerSetup(
        founderName: 'Berta',
        gender: 1,
        countrySlot: 5,
        dorfName: 'B',
      ),
  ],
  reformationYear: 1020,
  ottomanYear: 1040,
  seed: 42,
);

void main() {
  late Directory tmp;
  late _FlakySaves saves;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pckaiser_audit_');
    saves = _FlakySaves(tmp);
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  test('a failed auto-save still hands the device over and says so', () async {
    final session = await LocalGameSession.create(
      slotName: 'Test',
      setup: _setup(),
      saves: saves,
    );
    final controller = GameController(session);
    final notices = <String>[];
    controller.onFeedback = notices.add;
    controller.confirmHandoff();
    final before = controller.currentSlot;

    saves.failing = true;
    await controller.endTurn();

    expect(controller.currentSlot, isNot(before));
    expect(controller.handoffPending, isTrue);
    expect(controller.handoffToSlot, controller.state.currentPlayer);
    expect(notices, [tr('game.saveFailed')]);
  });

  test('an irreversible action is saved right away', () async {
    final session = await LocalGameSession.create(
      slotName: 'Test',
      setup: _setup(humans: 1),
      saves: saves,
    );
    final controller = GameController(session)..confirmHandoff();
    final slot = controller.currentSlot;
    final rate = controller.state.realm(slot).taxRate == taxRateMin
        ? taxRateMin + 1
        : taxRateMin;

    await controller.applyIrreversible(SetTaxRate(slot: slot, rate: rate));

    final saved = await saves.load('Test');
    expect(saved.realm(slot).taxRate, rate);
    expect(saved.rngSeed, controller.state.rngSeed);
  });

  test('a rejected online end turn resyncs, so the screen can hand back', () {
    final state = newGame(_setup(humans: 1));
    Map<String, dynamic> view({required bool yourTurn}) => {
      'revision': 1,
      'your_slot': 1,
      'your_turn': yourTurn,
      'state': state.toJson(),
    };
    final api = _MovedOnApi(view(yourTurn: false));
    final session = OnlineGameSession(
      api: api,
      matchId: 'ABCDE',
      playerId: 'me',
      view: view(yourTurn: true),
    );
    expect(session.awaitingRemote, isFalse);
    return expectLater(
      session.endTurnAndAdvance(),
      throwsA(isA<ActionException>()),
    ).then((_) {
      expect(session.awaitingRemote, isTrue);
      // The server refuses a repeat for a turn already over (409).
      expect(api.endedTurn, (state.year, state.currentPlayer));
    });
  });
}
