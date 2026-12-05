/// Which rules a game is played by, chosen at setup and fixed for the whole
/// game. [classic] keeps the traced rules of the 1990s original
/// (ORIGINAL_GAME.md) and is FROZEN; [modern] is the default, the only
/// ruleset of official rooms and the championship, and the one that
/// receives every balance change. The differences are listed in
/// PROJECT_REQUIREMENTS.md "Rulesets".
enum Ruleset {
  classic,
  modern;

  /// Unknown/missing values fall back to [modern]: saves from before the
  /// choice existed were played by the modern rules.
  static Ruleset fromName(String? name) =>
      values.asNameMap()[name] ?? Ruleset.modern;
}
