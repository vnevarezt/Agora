// Field service group: the congregation's own organising unit. Pure model
// (no drift); the table lives in `data/db/tables/groups.dart`.
//
// Membership is NOT here — it is three columns on Person, because a publisher
// belongs to exactly one group. See the design doc §4.

import '../i18n/strings.g.dart';

/// A person's standing inside their group. Exactly one overseer per group is
/// the arrangement; the app warns rather than blocks, because a ministerial
/// servant may serve as group servant where elders are few.
enum GroupRole { member, overseer, assistant }

extension GroupRoleX on GroupRole {
  String label(Translations tr) => switch (this) {
    GroupRole.member => tr.groups.roleMember,
    GroupRole.overseer => tr.groups.roleOverseer,
    GroupRole.assistant => tr.groups.roleAssistant,
  };
}

class Group {
  final String id; // uuid v4
  final String congregationId; // FK: the tenant that owns this group
  final String name;

  /// Position in the congregation's own ordering ("Grupo 1", "Grupo 2"…).
  final int sortIndex;

  final DateTime createdAt; // UTC
  final DateTime updatedAt; // UTC, moves only on user edits
  final DateTime? deletedAt; // soft-delete tombstone; alive = null
  final String? hlc;

  const Group({
    required this.id,
    required this.congregationId,
    required this.name,
    required this.sortIndex,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.hlc,
  });

  Group copyWith({
    String? name,
    int? sortIndex,
    DateTime? updatedAt,
    String? hlc,
  }) => Group(
    id: id,
    congregationId: congregationId,
    name: name ?? this.name,
    sortIndex: sortIndex ?? this.sortIndex,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt,
    hlc: hlc ?? this.hlc,
  );

  @override
  bool operator ==(Object other) =>
      other is Group && other.id == id && other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, updatedAt);
}
