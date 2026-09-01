import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repos/groups_repository.dart';
import '../models/group.dart';
import '../models/person.dart';
import 'dashboard_provider.dart';
import 'db_provider.dart';
import 'people_provider.dart';

final groupsRepositoryProvider = Provider<GroupsRepository>(
  (ref) => GroupsRepository(
    ref.watch(dbProvider),
    ref.watch(congregationsRepositoryProvider),
    ref.watch(syncScribeProvider),
  ),
);

/// Reactive group list straight from drift.
final groupsStreamProvider = StreamProvider<List<Group>>(
  (ref) => ref.watch(groupsRepositoryProvider).watchAll(),
);

/// Synchronous view (empty during the first frame), same policy as
/// [peopleProvider] so the picker and the filters read it directly.
final groupsProvider = Provider<List<Group>>(
  (ref) => ref.watch(groupsStreamProvider).asData?.value ?? const [],
);

final groupsLoadingProvider = Provider<bool>(
  (ref) => ref.watch(groupsStreamProvider).isLoading,
);

typedef GroupWithMembers = ({
  Group group,
  List<Person> members,
  Person? overseer,
  Person? assistant,
});

/// Groups in their own order, each with its members in theirs. Members are
/// matched in Dart rather than SQL: the directory is small, and every
/// consumer already holds the full people list.
List<GroupWithMembers> buildGroupsWithMembers(
  List<Group> groups,
  List<Person> people,
) {
  final byGroup = <String, List<Person>>{};
  for (final p in people) {
    final id = p.groupId;
    if (id != null) (byGroup[id] ??= []).add(p);
  }
  final ordered = [...groups]
    ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
  return [
    for (final g in ordered)
      () {
        final members = (byGroup[g.id] ?? const <Person>[]).toList()
          ..sort((a, b) {
            final byIndex = a.groupSortIndex.compareTo(b.groupSortIndex);
            return byIndex != 0
                ? byIndex
                : normalizeName(
                    a.displayName,
                  ).compareTo(normalizeName(b.displayName));
          });
        return (
          group: g,
          members: members,
          overseer: members
              .where((p) => p.groupRole == GroupRole.overseer)
              .firstOrNull,
          assistant: members
              .where((p) => p.groupRole == GroupRole.assistant)
              .firstOrNull,
        );
      }(),
  ];
}

/// People not placed in a group yet, by normalized display name.
List<Person> ungroupedPeople(List<Person> people) {
  return [
    for (final p in people)
      if (p.groupId == null) p,
  ]..sort(
    (a, b) =>
        normalizeName(a.displayName).compareTo(normalizeName(b.displayName)),
  );
}

/// People that landed in none of [groupsWithMembers]' member lists — an
/// explicit "no group", or a `groupId` naming a group that no longer exists.
/// A pulled group tombstone can clear the group row before it clears the
/// people that point at it (`EntityCodec.apply` writes rows directly rather
/// than going through [GroupActions.delete] — see the same gap noted in
/// group_modals.dart), so a `groupId == null` check alone can miss someone
/// mid-sync. This set difference catches both cases by construction instead.
List<Person> peopleOutsideGroups(
  List<GroupWithMembers> groupsWithMembers,
  List<Person> people,
) {
  final placed = {
    for (final g in groupsWithMembers)
      for (final p in g.members) p.id,
  };
  return [
    for (final p in people)
      if (!placed.contains(p.id)) p,
  ]..sort(
    (a, b) =>
        normalizeName(a.displayName).compareTo(normalizeName(b.displayName)),
  );
}

/// Advisory only. The arrangement is one overseer per group and he is an
/// elder, but a ministerial servant may serve as group servant where elders
/// are few — so the app says so and never blocks the edit.
enum GroupWarning { noOverseer, overseerNotElder, severalOverseers }

List<GroupWarning> groupWarnings(GroupWithMembers g) {
  final overseers = g.members
      .where((p) => p.groupRole == GroupRole.overseer)
      .toList();
  return [
    if (overseers.isEmpty && g.members.isNotEmpty) GroupWarning.noOverseer,
    if (overseers.length == 1 && overseers.single.privilege != Role.elder)
      GroupWarning.overseerNotElder,
    if (overseers.length > 1) GroupWarning.severalOverseers,
  ];
}

final groupsWithMembersProvider = Provider<List<GroupWithMembers>>(
  (ref) => buildGroupsWithMembers(
    ref.watch(groupsProvider),
    ref.watch(peopleProvider),
  ),
);

typedef PeopleSection = ({String label, List<Person> people});

/// Active people sectioned by field service group, in the congregation's own
/// group order, with the ungrouped last. Empty sections are dropped: a group
/// whose members are all inactive is noise in the picker. The "no group"
/// label is left to the caller — it is UI copy, and this file has no
/// [Translations].
final activePeopleByGroupProvider = Provider<List<PeopleSection>>((ref) {
  final active = ref.watch(activePeopleProvider);
  final groupsWithMembers = buildGroupsWithMembers(
    ref.watch(groupsProvider),
    active,
  );
  final sections = <PeopleSection>[
    for (final g in groupsWithMembers)
      if (g.members.isNotEmpty) (label: g.group.name, people: g.members),
  ];
  final loose = peopleOutsideGroups(groupsWithMembers, active);
  return [...sections, if (loose.isNotEmpty) (label: '', people: loose)];
});

final groupActionsProvider = Provider<GroupActions>(GroupActions.new);

/// Writes to the groups through the repositories. Placing a person is a
/// PEOPLE write, because membership is a column on the person.
class GroupActions {
  GroupActions(this._ref);

  final Ref _ref;

  Future<void> create(String name) =>
      _ref.read(groupsRepositoryProvider).create(name);

  Future<void> rename(Group g, String name) =>
      _ref.read(groupsRepositoryProvider).save(g.copyWith(name: name.trim()));

  /// Soft-deletes the group and clears the people that pointed at it, so no
  /// person is left holding a tombstoned FK.
  ///
  /// Reads through the repository rather than [peopleProvider]: that
  /// provider is empty until its stream emits, and this write has no
  /// second chance.
  Future<void> delete(Group g) async {
    final people = _ref.read(peopleRepositoryProvider);
    for (final p in await people.all()) {
      if (p.groupId == g.id) await people.setGroup(p.id, groupId: null);
    }
    await _ref.read(groupsRepositoryProvider).delete(g.id);
  }

  Future<void> reorder(List<Group> ordered) async {
    final repo = _ref.read(groupsRepositoryProvider);
    for (var i = 0; i < ordered.length; i++) {
      if (ordered[i].sortIndex != i) {
        await repo.save(ordered[i].copyWith(sortIndex: i));
      }
    }
  }

  Future<void> place(
    String personId, {
    String? groupId,
    GroupRole role = GroupRole.member,
  }) => _ref
      .read(peopleRepositoryProvider)
      .setGroup(personId, groupId: groupId, role: role);
}
