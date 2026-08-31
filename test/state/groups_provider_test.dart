// Pure grouping and the advisory warnings. No database: these are the
// functions the screen and the picker both read through.

import 'package:flutter_test/flutter_test.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/groups_provider.dart';

void main() {
  Group group(String id, String name, int sortIndex) => Group(
    id: id,
    congregationId: 'c1',
    name: name,
    sortIndex: sortIndex,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  Person person(
    String id,
    String name, {
    String? groupId,
    GroupRole role = GroupRole.member,
    Role privilege = Role.publisher,
    int sortIndex = 0,
  }) => Person(
    id: id,
    congregationId: 'c1',
    firstName: '',
    lastName: '',
    displayName: name,
    gender: Gender.male,
    privilege: privilege,
    qualifications: const [],
    originCongregation: '',
    active: true,
    notes: '',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    groupId: groupId,
    groupRole: role,
    groupSortIndex: sortIndex,
  );

  test('members follow the group order, overseer and assistant surface', () {
    final result = buildGroupsWithMembers(
      [group('g2', 'Grupo 2', 1), group('g1', 'Grupo 1', 0)],
      [
        person('p3', 'Hugo I.', groupId: 'g1', sortIndex: 2),
        person(
          'p1',
          'Fabián G.',
          groupId: 'g1',
          role: GroupRole.overseer,
          privilege: Role.elder,
          sortIndex: 0,
        ),
        person(
          'p2',
          'Bruno C.',
          groupId: 'g1',
          role: GroupRole.assistant,
          sortIndex: 1,
        ),
        person('p4', 'Ana L.'),
      ],
    );

    expect(result.map((g) => g.group.name), ['Grupo 1', 'Grupo 2']);
    expect(result.first.members.map((p) => p.displayName), [
      'Fabián G.',
      'Bruno C.',
      'Hugo I.',
    ]);
    expect(result.first.overseer?.id, 'p1');
    expect(result.first.assistant?.id, 'p2');
    expect(result.last.members, isEmpty);
  });

  test('people with no group are listed apart', () {
    final people = [
      person('p1', 'Hugo I.', groupId: 'g1'),
      person('p2', 'Ana L.'),
    ];
    expect(ungroupedPeople(people).map((p) => p.id), ['p2']);
  });

  test('warnings are advisory and name each problem', () {
    final noOverseer = buildGroupsWithMembers(
      [group('g1', 'Grupo 1', 0)],
      [person('p1', 'Hugo I.', groupId: 'g1')],
    ).single;
    expect(groupWarnings(noOverseer), [GroupWarning.noOverseer]);

    final servantOverseer = buildGroupsWithMembers(
      [group('g1', 'Grupo 1', 0)],
      [
        person(
          'p1',
          'Bruno C.',
          groupId: 'g1',
          role: GroupRole.overseer,
          privilege: Role.ministerialServant,
        ),
      ],
    ).single;
    expect(groupWarnings(servantOverseer), [GroupWarning.overseerNotElder]);

    final twoOverseers = buildGroupsWithMembers(
      [group('g1', 'Grupo 1', 0)],
      [
        person(
          'p1',
          'Fabián G.',
          groupId: 'g1',
          role: GroupRole.overseer,
          privilege: Role.elder,
        ),
        person(
          'p2',
          'Rubén R.',
          groupId: 'g1',
          role: GroupRole.overseer,
          privilege: Role.elder,
          sortIndex: 1,
        ),
      ],
    ).single;
    expect(groupWarnings(twoOverseers), [GroupWarning.severalOverseers]);
  });
}
