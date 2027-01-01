/// Pure Dart game logic for the PCKaiser mobile clone, shared by the
/// Flutter client (local mode) and the Dart shelf server (online mode).
///
/// All rules are pure and deterministic: `(state, action, rng) → state`,
/// with the RNG injected (see ARCHITECTURE.md).
library;

export 'src/actions/apply_action.dart';
export 'src/actions/apply_military.dart';
export 'src/actions/player_action.dart';
export 'src/ai/ai_tuning.dart';
export 'src/ai/ai_turn.dart';
export 'src/classic/classic_rules.dart';
export 'src/data/tables.dart';
export 'src/l10n/messages.dart';
export 'src/map/map_generator.dart';
export 'src/rng/rng.dart';
export 'src/rules/costs.dart';
export 'src/rules/deposition.dart';
export 'src/rules/favourites.dart';
export 'src/rules/landfrieden.dart';
export 'src/rules/dynasty.dart';
export 'src/rules/economy.dart';
export 'src/rules/espionage.dart';
export 'src/rules/events.dart';
export 'src/rules/market.dart';
export 'src/rules/movement.dart';
export 'src/rules/offices.dart';
export 'src/rules/population.dart';
export 'src/rules/protection.dart';
export 'src/rules/realm_merge.dart';
export 'src/rules/titles.dart';
export 'src/rules/troops.dart';
export 'src/rules/victory.dart';
export 'src/rules/war.dart';
export 'src/setup/new_game.dart';
export 'src/state/war.dart';
export 'src/turn/turn_pipeline.dart';
export 'src/state/ai_difficulty.dart';
export 'src/state/chronicle.dart';
export 'src/state/constants.dart';
export 'src/state/deposition.dart';
export 'src/state/favourites.dart';
export 'src/state/landfrieden.dart';
export 'src/state/dynasty.dart';
export 'src/state/election.dart';
export 'src/state/game_event.dart';
export 'src/state/game_state.dart';
export 'src/state/intel_report.dart';
export 'src/state/map_size.dart';
export 'src/state/pending_decision.dart';
export 'src/state/pending_ship_return.dart';
export 'src/state/recap.dart';
export 'src/state/person.dart';
export 'src/state/realm.dart';
export 'src/state/ruleset.dart';
export 'src/state/ship.dart';
export 'src/state/town.dart';
export 'src/state/troop.dart';
export 'src/state/versioning.dart';
export 'src/state/world_map.dart';
export 'src/stats/achievements.dart';
export 'src/stats/player_stats.dart';
export 'src/stats/stats_tracker.dart';
export 'src/visibility/visible_state.dart';
