/// Push notifications (ARCHITECTURE.md "FCM"): fire-and-forget — the
/// game must work without them, so failures are logged and swallowed.
///
/// The FCM HTTP-v1 implementation needs service-account credentials
/// (`FIREBASE_SERVICE_ACCOUNT`); until those are wired up in deployment,
/// the default [LogPushService] just logs what would have been sent.
library;

import 'models.dart';

/// Whether an optional notification is sent is decided BEFORE the service
/// is called (`MatchService._pushTarget` / [PlayerRecord.wantsPush]) — an
/// implementation here always sends what it is handed.
abstract class PushService {
  Future<void> yourTurn(PlayerRecord player, MatchRecord match);
  Future<void> yourDecision(PlayerRecord player, MatchRecord match);
  Future<void> warStarted(PlayerRecord player, MatchRecord match);

  /// Both combatants answered their warPlan: the duel start is now fixed
  /// at [start] — [agreed] when the sides found a common slot, false when
  /// no proposals overlapped (the full-turn fallback stands). [toAttacker]
  /// tailors the wording for the attacker (who chose first and was waiting
  /// on the defender) versus the defender. [opponentDelegated]: the
  /// opponent let the computer command — the start is the recipient's own
  /// time (or the fallback), and they may start the war at once (2026-10-04).
  Future<void> warStartFixed(
      PlayerRecord player, MatchRecord match, DateTime start,
      {required bool agreed,
      bool toAttacker = false,
      bool opponentDelegated = false});

  /// ~15 minutes before an AGREED duel start (never for the fallback).
  Future<void> warStartSoon(PlayerRecord player, MatchRecord match);

  /// The retention sweep flagged a long-stalled active match: it will be
  /// deleted unless somebody plays (ARCHITECTURE.md "Retention").
  Future<void> matchExpiring(PlayerRecord player, MatchRecord match);

  /// The Weltmeisterschaft sign-up of [year] is open (championship.dart):
  /// one broadcast to the FCM topic of each UI language, reaching every
  /// device that opted in — including players who never played online.
  Future<void> championshipSignupOpen(int year, DateTime startsAt);

  /// One-off to a player on a build without the announcement topic: the
  /// championship of [year] is open for sign-up — update the app to join.
  Future<void> championshipUpdateNotice(
      PlayerRecord player, int year, DateTime startsAt);

  /// [senderName] wrote to this player. Never carries the text.
  Future<void> messageReceived(
      PlayerRecord player, MatchRecord match, String senderName);

  /// The championship [match] has begun — to each participant.
  Future<void> championshipStarted(PlayerRecord player, MatchRecord match);
}

class LogPushService implements PushService {
  void _log(String kind, PlayerRecord player, MatchRecord match) {
    // ignore: avoid_print — the server's stdout IS the log.
    print('[push:$kind] player=${player.id} match=${match.id} '
        'token=${player.fcmToken == null ? 'none' : 'set'}');
  }

  @override
  Future<void> yourTurn(PlayerRecord player, MatchRecord match) async =>
      _log('YOUR_TURN', player, match);

  @override
  Future<void> yourDecision(PlayerRecord player, MatchRecord match) async =>
      _log('YOUR_DECISION', player, match);

  @override
  Future<void> warStarted(PlayerRecord player, MatchRecord match) async =>
      _log('WAR_STARTED', player, match);

  @override
  Future<void> warStartFixed(
          PlayerRecord player, MatchRecord match, DateTime start,
          {required bool agreed,
          bool toAttacker = false,
          bool opponentDelegated = false}) async =>
      _log(
          'WAR_START_FIXED(${agreed ? 'agreed' : 'fallback'}, '
          '${toAttacker ? 'attacker' : 'defender'}, '
          '${opponentDelegated ? 'opponent delegated, ' : ''}$start)',
          player,
          match);

  @override
  Future<void> warStartSoon(PlayerRecord player, MatchRecord match) async =>
      _log('WAR_START_SOON', player, match);

  @override
  Future<void> matchExpiring(PlayerRecord player, MatchRecord match) async =>
      _log('MATCH_EXPIRING', player, match);

  @override
  Future<void> championshipSignupOpen(int year, DateTime startsAt) async =>
      // ignore: avoid_print — the server's stdout IS the log.
      print('[push:CHAMPIONSHIP topic] year=$year starts=$startsAt');

  @override
  Future<void> championshipUpdateNotice(
          PlayerRecord player, int year, DateTime startsAt) async =>
      // ignore: avoid_print — the server's stdout IS the log.
      print('[push:CHAMPIONSHIP_UPDATE_NOTICE] player=${player.id} '
          'year=$year build=${player.appVersion ?? 'old'}');

  @override
  Future<void> messageReceived(
          PlayerRecord player, MatchRecord match, String senderName) async =>
      _log('MESSAGE', player, match);

  @override
  Future<void> championshipStarted(
          PlayerRecord player, MatchRecord match) async =>
      _log('CHAMPIONSHIP_STARTED', player, match);
}
