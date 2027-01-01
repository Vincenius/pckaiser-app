/// The Kaiser's favourites (modern ruleset, 2027-01-01): realms that get a
/// fixed share of the tribute every year, for as long as he wears the crown.
class Favourites {
  Favourites({
    required this.kaiserId,
    Map<int, int>? shares,
    this.nextShares,
    Map<int, int>? reserved,
    Map<int, Map<int, int>>? paid,
  })  : shares = shares ?? {},
        reserved = reserved ?? {},
        paid = paid ?? {};

  factory Favourites.fromJson(Map<String, dynamic> json) => Favourites(
        kaiserId: json['kaiserId'] as int,
        shares: _intMap(json['shares']),
        nextShares:
            json['nextShares'] == null ? null : _intMap(json['nextShares']),
        reserved: _intMap(json['reserved']),
        paid: {
          for (final e in ((json['paid'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): _intMap(e.value),
        },
      );

  /// Who granted them; they end with his reign.
  final int kaiserId;

  /// Realm slot → percent of the tribute, in force this year.
  final Map<int, int> shares;

  /// What the Kaiser decided for the next year; null = no change.
  Map<int, int>? nextShares;

  /// Realm slot → Taler set aside this year, paid out at the year change.
  final Map<int, int> reserved;

  /// Ruler id → year → Taler received. Counts as the Kaiser's gift when the
  /// electors vote on deposing him.
  final Map<int, Map<int, int>> paid;

  Favourites copy() => Favourites(
        kaiserId: kaiserId,
        shares: Map.of(shares),
        nextShares: nextShares == null ? null : Map.of(nextShares!),
        reserved: Map.of(reserved),
        paid: {for (final e in paid.entries) e.key: Map.of(e.value)},
      );

  Map<String, dynamic> toJson() => {
        'kaiserId': kaiserId,
        'shares': _jsonMap(shares),
        'nextShares': nextShares == null ? null : _jsonMap(nextShares!),
        'reserved': _jsonMap(reserved),
        'paid': {for (final e in paid.entries) '${e.key}': _jsonMap(e.value)},
      };

  static Map<int, int> _intMap(Object? json) => {
        for (final e in ((json as Map?) ?? const {}).entries)
          int.parse(e.key as String): e.value as int,
      };

  static Map<String, int> _jsonMap(Map<int, int> map) =>
      {for (final e in map.entries) '${e.key}': e.value};
}
