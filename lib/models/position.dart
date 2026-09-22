// A post in a congregation's own catalogue. Pure model (no drift); the table
// lives in `data/db/tables/positions.dart`.
//
// Seeded from a program type's `catalogSeed` the first time the congregation
// needs it, and from then on it is the congregation's data, not Agora's.
// Congregations differ — some have too few publishers for a full attendant
// rota, some have one person on both audio and video — so the catalogue is
// data the congregation prunes, never a fixed list in code.

import '../domain/program_type.dart';
import '../i18n/strings.g.dart';
import 'person.dart';

class Position {
  final String id; // uuid v4
  final String congregationId; // FK: the tenant that owns this catalogue
  final String programTypeId;

  /// Stable across renames, and what [ProgramSlot.positionKey] resolves to.
  /// Unique per congregation and program type among alive rows.
  final String key;

  /// Null while the congregation has not renamed the post, which is the
  /// normal case: the seed's translated label is used then, so an untouched
  /// catalogue follows the interface language instead of freezing in whatever
  /// locale happened to seed it. A rename writes a value and owns it.
  final String? name;

  final String department;

  /// How many names the post holds in one meeting. Two or three attendants in
  /// one cell is [maxPerMeeting], never a second position: one post is one
  /// column, people stack inside the cell, and the column count stays stable
  /// month to month so a reader looks for their name rather than a slot
  /// number.
  final int minPerMeeting;
  final int maxPerMeeting;

  final PositionAppliesTo appliesTo;

  /// Null = the post constrains nobody.
  final Role? requiresPrivilege;

  final SlotTarget targetKind;
  final PositionRotation rotation;

  /// False = pruned. Pruning never deletes: the rows are synced and
  /// referenced, so a deactivated post stays resolvable for sheets already
  /// printed against it.
  final bool active;

  final int sortIndex;

  final DateTime createdAt; // UTC
  final DateTime updatedAt; // UTC, moves only on user edits
  final DateTime? deletedAt; // soft-delete tombstone; alive = null
  final String? hlc;

  const Position({
    required this.id,
    required this.congregationId,
    required this.programTypeId,
    required this.key,
    required this.department,
    required this.sortIndex,
    required this.createdAt,
    required this.updatedAt,
    this.name,
    this.minPerMeeting = 1,
    this.maxPerMeeting = 1,
    this.appliesTo = PositionAppliesTo.both,
    this.requiresPrivilege,
    this.targetKind = SlotTarget.person,
    this.rotation = PositionRotation.rotate,
    this.active = true,
    this.deletedAt,
    this.hlc,
  });

  /// What the catalogue and the sheet show. Falls back to the seed's
  /// translated label, so a post nobody renamed follows the interface
  /// language.
  String label(PositionSeed? seed, Translations tr) =>
      name ?? seed?.label(tr) ?? key;

  Position copyWith({
    Object? name = _unset,
    String? department,
    int? minPerMeeting,
    int? maxPerMeeting,
    PositionAppliesTo? appliesTo,
    Object? requiresPrivilege = _unset,
    SlotTarget? targetKind,
    PositionRotation? rotation,
    bool? active,
    int? sortIndex,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
    String? hlc,
  }) => Position(
    id: id,
    congregationId: congregationId,
    programTypeId: programTypeId,
    key: key,
    name: name == _unset ? this.name : name as String?,
    department: department ?? this.department,
    minPerMeeting: minPerMeeting ?? this.minPerMeeting,
    maxPerMeeting: maxPerMeeting ?? this.maxPerMeeting,
    appliesTo: appliesTo ?? this.appliesTo,
    requiresPrivilege: requiresPrivilege == _unset
        ? this.requiresPrivilege
        : requiresPrivilege as Role?,
    targetKind: targetKind ?? this.targetKind,
    rotation: rotation ?? this.rotation,
    active: active ?? this.active,
    sortIndex: sortIndex ?? this.sortIndex,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt == _unset ? this.deletedAt : deletedAt as DateTime?,
    hlc: hlc ?? this.hlc,
  );

  @override
  bool operator ==(Object other) =>
      other is Position && other.id == id && other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, updatedAt);
}

/// Sentinel so `copyWith` can tell "leave it" from "set it to null" on the
/// three nullable fields a congregation can genuinely clear.
const _unset = Object();
