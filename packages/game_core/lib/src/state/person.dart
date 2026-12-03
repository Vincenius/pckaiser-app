/// A dynasty member (ORIGINAL_GAME.md §2). The original uses raw pointers;
/// here every person has a stable integer [id] and references are by id.
class Person {
  Person({
    required this.id,
    required this.name,
    required this.age,
    required this.dynasty,
    required this.gender,
    this.spouseId,
    this.commoner = false,
    List<int>? childrenIds,
  }) : childrenIds = childrenIds ?? [];

  factory Person.fromJson(Map<String, dynamic> json) => Person(
        id: json['id'] as int,
        name: json['name'] as String,
        age: json['age'] as int,
        dynasty: json['dynasty'] as int,
        gender: json['gender'] as int,
        spouseId: json['spouseId'] as int?,
        commoner: json['commoner'] as bool? ?? false,
        // toList(): `cast` alone is a write-through view of (or even the
        // same object as) the source list — toJson emits the live list, so
        // a fromJson(toJson()) clone would mutate the original's children.
        childrenIds: (json['childrenIds'] as List?)?.cast<int>().toList(),
      );

  final int id;
  String name;
  int age;

  /// Dynasty slot index (1–30).
  int dynasty;

  /// 0 = male, 1 = female.
  final int gender;

  int? spouseId;

  /// Married in from the common folk (see `isBarredCommoner`). False for
  /// commoners of saves from before 2026-12-03, who keep their rights.
  final bool commoner;

  /// Created lazily in the original; insertion order matters for succession.
  final List<int> childrenIds;

  bool get isMale => gender == 0;

  Person copy() => Person(
        id: id,
        name: name,
        age: age,
        dynasty: dynasty,
        gender: gender,
        spouseId: spouseId,
        commoner: commoner,
        childrenIds: List.of(childrenIds),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'dynasty': dynasty,
        'gender': gender,
        'spouseId': spouseId,
        if (commoner) 'commoner': true,
        'childrenIds': childrenIds,
      };
}
