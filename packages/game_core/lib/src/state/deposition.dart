/// A running vote of the Kurfürsten on deposing the Kaiser (modern ruleset,
/// 2027-01-01). Lives in the game state because a human Kaiser and human
/// electors answer through pending decisions.
class DepositionVote {
  DepositionVote({
    required this.kaiserId,
    required this.challengerId,
    required this.electorIds,
    this.defended = false,
    Map<int, Map<int, int>>? gifts,
    Map<int, bool?>? votes,
  })  : gifts = gifts ?? {},
        votes = votes ?? {};

  factory DepositionVote.fromJson(Map<String, dynamic> json) => DepositionVote(
        kaiserId: json['kaiserId'] as int,
        challengerId: json['challengerId'] as int,
        electorIds: (json['electorIds'] as List).cast<int>().toList(),
        defended: json['defended'] as bool? ?? false,
        gifts: {
          for (final e in ((json['gifts'] as Map?) ?? {}).entries)
            int.parse(e.key as String): {
              for (final g in (e.value as Map).entries)
                int.parse(g.key as String): g.value as int,
            },
        },
        votes: {
          for (final e in ((json['votes'] as Map?) ?? {}).entries)
            int.parse(e.key as String): e.value as bool?,
        },
      );

  final int kaiserId;

  /// The elector who demanded the vote.
  final int challengerId;

  /// Snapshot of the voting persons.
  final List<int> electorIds;

  /// Whether the Kaiser has answered with gifts (or chose not to).
  bool defended;

  /// elector id → giver id (Kaiser or challenger) → Taler.
  final Map<int, Map<int, int>> gifts;

  /// elector id → true = depose, false = keep, null = abstains (dead).
  final Map<int, bool?> votes;

  int giftFor(int electorId, int giverId) => gifts[electorId]?[giverId] ?? 0;

  void addGift(int electorId, int giverId, int amount) {
    final perElector = gifts.putIfAbsent(electorId, () => {});
    perElector[giverId] = (perElector[giverId] ?? 0) + amount;
  }

  DepositionVote copy() => DepositionVote(
        kaiserId: kaiserId,
        challengerId: challengerId,
        electorIds: List.of(electorIds),
        defended: defended,
        gifts: {for (final e in gifts.entries) e.key: Map.of(e.value)},
        votes: Map.of(votes),
      );

  Map<String, dynamic> toJson() => {
        'kaiserId': kaiserId,
        'challengerId': challengerId,
        'electorIds': electorIds,
        'defended': defended,
        'gifts': {
          for (final e in gifts.entries)
            '${e.key}': {for (final g in e.value.entries) '${g.key}': g.value},
        },
        'votes': {for (final e in votes.entries) '${e.key}': e.value},
      };
}
