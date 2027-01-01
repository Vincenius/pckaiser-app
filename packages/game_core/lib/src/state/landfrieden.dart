/// The Kaiser's Landfrieden and the realms he outlawed for breaking it
/// (modern ruleset, 2027-01-01). Ends with his reign; the pause before the
/// next one belongs to the office (`GameState.landfriedenAllowedFrom`).
class Landfrieden {
  Landfrieden({
    required this.kaiserId,
    required this.firstYear,
    required this.lastYear,
    Map<int, Set<int>>? attacks,
    Map<int, int>? outlaws,
  })  : attacks = attacks ?? {},
        outlaws = outlaws ?? {};

  factory Landfrieden.fromJson(Map<String, dynamic> json) => Landfrieden(
        kaiserId: json['kaiserId'] as int,
        firstYear: json['firstYear'] as int,
        lastYear: json['lastYear'] as int,
        attacks: {
          for (final e in ((json['attacks'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): (e.value as List).cast<int>().toSet(),
        },
        outlaws: {
          for (final e in ((json['outlaws'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): e.value as int,
        },
      );

  final int kaiserId;

  /// In force from [firstYear] through [lastYear].
  final int firstYear;
  final int lastYear;

  /// Attacked slot → who attacked it while the peace was in force: it may
  /// strike back.
  final Map<int, Set<int>> attacks;

  /// Outlawed slot → last year of the ban.
  final Map<int, int> outlaws;

  Landfrieden copy() => Landfrieden(
        kaiserId: kaiserId,
        firstYear: firstYear,
        lastYear: lastYear,
        attacks: {for (final e in attacks.entries) e.key: Set.of(e.value)},
        outlaws: Map.of(outlaws),
      );

  Map<String, dynamic> toJson() => {
        'kaiserId': kaiserId,
        'firstYear': firstYear,
        'lastYear': lastYear,
        'attacks': {
          for (final e in attacks.entries) '${e.key}': e.value.toList(),
        },
        'outlaws': {for (final e in outlaws.entries) '${e.key}': e.value},
      };
}
