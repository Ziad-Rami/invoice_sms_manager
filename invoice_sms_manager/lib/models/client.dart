/// Represents a single client stored in the local SQLite database.
///
/// This is a plain, immutable data class. Mutations always go through
/// [copyWith] so that widgets holding a reference to an old [Client]
/// never see it silently change underneath them (important for Riverpod's
/// equality-based rebuild checks).
class Client {
  final int? id;
  final String name;
  final String phoneNumber;
  final DateTime createdAt;

  const Client({
    this.id,
    required this.name,
    required this.phoneNumber,
    required this.createdAt,
  });

  /// Builds a [Client] from a raw SQLite row (Map<String, Object?>).
  factory Client.fromMap(Map<String, Object?> map) {
    return Client(
      id: map['id'] as int?,
      name: map['name'] as String,
      phoneNumber: map['phone_number'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  /// Converts this [Client] into a Map suitable for `sqflite` insert/update.
  /// `id` is omitted when null so SQLite can auto-assign the primary key.
  Map<String, Object?> toMap({bool includeId = true}) {
    final map = <String, Object?>{
      'name': name,
      'phone_number': phoneNumber,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id != null) {
      map['id'] = id;
    }
    return map;
  }

  Client copyWith({
    int? id,
    String? name,
    String? phoneNumber,
    DateTime? createdAt,
  }) {
    return Client(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Client &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          phoneNumber == other.phoneNumber;

  @override
  int get hashCode => Object.hash(id, name, phoneNumber);

  @override
  String toString() => 'Client(id: $id, name: $name, phone: $phoneNumber)';
}
