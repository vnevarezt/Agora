// Pure grouping and the advisory warnings, mostly without a database: these
// are the functions the screen and the picker both read through. One test
// exercises GroupActions.delete against a real in-memory db, because that
// regression is about read timing a fake people list can't reproduce.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';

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

  test('peopleOutsideGroups also catches a groupId naming a group that no '
      'longer exists', () {
    final all = [
      person('p1', 'Hugo I.', groupId: 'g1'), // in a real group
      person('p2', 'Ana L.'), // no group
      person('p3', 'Rita M.', groupId: 'ghost'), // dangling groupId
    ];
    final groupsWithMembers = buildGroupsWithMembers([
      group('g1', 'Grupo 1', 0),
    ], all);

    // ungroupedPeople alone would miss p3: its groupId isn't null.
    expect(ungroupedPeople(all).map((p) => p.id), ['p2']);
    expect(peopleOutsideGroups(groupsWithMembers, all).map((p) => p.id), [
      'p2',
      'p3',
    ]);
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

  test('a freshly created, empty group has no warnings', () {
    // Every group starts empty (groups_view.dart's Add flow) — noOverseer
    // must not fire before anyone has been placed in it.
    final empty = buildGroupsWithMembers([
      group('g1', 'Grupo 1', 0),
    ], []).single;
    expect(groupWarnings(empty), isEmpty);
  });

  test('a dangling groupId lands the person in the ungrouped section, not '
      'nowhere', () {
    final container = ProviderContainer(
      overrides: [
        peopleProvider.overrideWithValue([
          person('p1', 'Hugo I.', groupId: 'ghost'),
        ]),
        groupsProvider.overrideWithValue(const []),
      ],
    );
    addTearDown(container.dispose);

    final sections = container.read(activePeopleByGroupProvider);

    expect(sections, hasLength(1));
    expect(sections.single.label, ''); // the ungrouped sentinel
    expect(sections.single.people.map((p) => p.id), ['p1']);
  });

  test(
    'delete clears the person even before peopleProvider has hydrated',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      final container = ProviderContainer(
        overrides: [dbProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      addTearDown(db.close);

      final peopleRepo = container.read(peopleRepositoryProvider);
      final groupsRepo = container.read(groupsRepositoryProvider);

      await peopleRepo.save(
        Person(
          id: 'p1',
          congregationId: '',
          firstName: '',
          lastName: '',
          displayName: 'Hugo I.',
          gender: Gender.male,
          privilege: Role.publisher,
          qualifications: const [],
          originCongregation: '',
          active: true,
          notes: '',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      final g = await groupsRepo.create('Grupo 1');
      await peopleRepo.setGroup('p1', groupId: g.id);

      // The point of the test: peopleProvider/peopleStreamProvider is never
      // read anywhere above, so this delete() call is its first ever build.
      // A version that reads _ref.read(peopleProvider) here gets the
      // pre-hydration `const []` and leaves p1 pointing at the tombstone.
      await container.read(groupActionsProvider).delete(g);

      final stored = (await peopleRepo.all()).single;
      expect(stored.groupId, isNull);
    },
  );
}
