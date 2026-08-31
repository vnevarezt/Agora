// Person in a congregation's directory. Pure model (no drift); the table
// lives in `data/db/tables/people.dart` and maps to this class. Replaces
// the flat `Participant` (phase 1, docs/PHASE1_LOCAL_PERSISTENCE.md):
// the congregation is now a real FK and the name is split.
//
// IMPORTANT: program assignments are still plain strings in the form
// (FormModel.main) — this directory is NOT a foreign key until phase 2.

import '../i18n/strings.g.dart';
import 'group.dart';

enum Gender { male, female, unspecified }

// The label helpers below take the active [Translations] instead of reading
// the global `t`. A widget that renders one is then forced to hold a
// `context.t`, which is what subscribes it to locale changes — reading the
// global getter here would resolve the right string but leave the widget with
// nothing to rebuild it. See lib/i18n/README.md.

extension GenderX on Gender {
  String label(Translations tr) => switch (this) {
    Gender.male => tr.gender.male,
    Gender.female => tr.gender.female,
    Gender.unspecified => tr.gender.unspecified,
  };
}

enum Role { elder, ministerialServant, publisher }

extension RoleX on Role {
  String label(Translations tr) => switch (this) {
    Role.elder => tr.roles.elder,
    Role.ministerialServant => tr.roles.ministerialServant,
    Role.publisher => tr.roles.publisher,
  };

  /// Plural form used by the filter chips on the participants screen.
  String plural(Translations tr) => switch (this) {
    Role.elder => tr.roles.elderPlural,
    Role.ministerialServant => tr.roles.ministerialServantPlural,
    Role.publisher => tr.roles.publisherPlural,
  };
}

class Person {
  final String id; // uuid v4, stable: merge key for imports and sync
  final String congregationId; // FK: the tenant that owns this record

  final String firstName;
  final String lastName;

  /// What programs print (S-140 uses short names, not legal names).
  final String displayName;

  final Gender gender;
  final Role privilege;

  /// Slot-kind ids this person can be assigned to (drives the phase-2
  /// picker, alongside [privilege]). Empty = not restricted yet.
  final List<String> qualifications;

  /// Field service group this person belongs to; null = not placed yet.
  final String? groupId;

  /// Standing inside [groupId]. Meaningless while [groupId] is null.
  final GroupRole groupRole;

  /// Order within the group, as the group's own list shows it.
  final int groupSortIndex;

  /// Free-text home congregation for visitors (e.g. an outside speaker).
  /// NOT the tenant: that is [congregationId]. Empty for local members.
  final String originCongregation;

  final bool active; // false = hidden from the picker without deleting
  final String notes;
  final DateTime createdAt; // UTC

  /// UTC. Only changes on user edits: decides the winner when merging
  /// imports (NOT touched when recording usage).
  final DateTime updatedAt;

  /// Last time assigned from the picker (persistent "recent" list).
  final DateTime? lastUsed;

  /// Soft-delete tombstone (docs/DATA_ARCHITECTURE.md §2). Alive = null.
  final DateTime? deletedAt;

  /// Hybrid logical clock stamp; null until phase 3 (sync scaffolding).
  final String? hlc;

  const Person({
    required this.id,
    required this.congregationId,
    required this.firstName,
    required this.lastName,
    required this.displayName,
    required this.gender,
    required this.privilege,
    required this.qualifications,
    required this.originCongregation,
    required this.active,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.lastUsed,
    this.deletedAt,
    this.hlc,
    this.groupId,
    this.groupRole = GroupRole.member,
    this.groupSortIndex = 0,
  });

  /// Minimal entry created from the picker: stays marked as incomplete.
  bool get isIncomplete => gender == Gender.unspecified;

  Person copyWith({
    String? congregationId,
    String? firstName,
    String? lastName,
    String? displayName,
    Gender? gender,
    Role? privilege,
    List<String>? qualifications,
    String? originCongregation,
    bool? active,
    String? notes,
    DateTime? updatedAt,
    DateTime? lastUsed,
    String? hlc,
    String? groupId,
    GroupRole? groupRole,
    int? groupSortIndex,
  }) {
    return Person(
      id: id,
      congregationId: congregationId ?? this.congregationId,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      displayName: displayName ?? this.displayName,
      gender: gender ?? this.gender,
      privilege: privilege ?? this.privilege,
      qualifications: qualifications ?? this.qualifications,
      originCongregation: originCongregation ?? this.originCongregation,
      active: active ?? this.active,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastUsed: lastUsed ?? this.lastUsed,
      deletedAt: deletedAt,
      hlc: hlc ?? this.hlc,
      // NOTE: `??` cannot express "clear the group". Removing someone from a
      // group goes through PeopleDao.setGroup, which writes Value(null).
      groupId: groupId ?? this.groupId,
      groupRole: groupRole ?? this.groupRole,
      groupSortIndex: groupSortIndex ?? this.groupSortIndex,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Person && other.id == id && other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, updatedAt);
}

const _diacritics = 'áàäâéèëêíìïîóòöôúùüûñÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑ';
const _plain = 'aaaaeeeeiiiioooouuuunAAAAEEEEIIIIOOOOUUUUN';

final _reSpaces = RegExp(r'\s+');

final Map<int, int> _foldMap = {
  for (var i = 0; i < _diacritics.length; i++)
    _diacritics.codeUnitAt(i): _plain.codeUnitAt(i),
};

/// Normalizes for accent-insensitive search and duplicate detection:
/// trim, collapse whitespace, lowercase and strip accents (ñ→n).
///
/// The trim/collapse pair has to stay as it is: `String.trim` and a Dart
/// RegExp's `\s` disagree on which code points are whitespace, so open coding
/// it changes which names count as the same person.
String normalizeName(String s) {
  final collapsed = s.trim().replaceAll(_reSpaces, ' ');
  final units = List<int>.filled(collapsed.length, 0);
  for (var i = 0; i < collapsed.length; i++) {
    final c = collapsed.codeUnitAt(i);
    units[i] = _foldMap[c] ?? c;
  }
  return String.fromCharCodes(units).toLowerCase();
}
