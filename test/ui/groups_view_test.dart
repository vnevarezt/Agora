// The groups screen: the empty state, a populated group with its roles, and
// the ungrouped bucket. Rendering only — the writes are covered in
// test/drift/groups_repository_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';
import 'package:agora/ui/groups/groups_view.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/widgets/segmented_control.dart';

/// Rebuilds [p] with a possibly-null [groupId]: `Person.copyWith` cannot
/// express "clear the group" (its `??` falls back to the old value), and the
/// real write path (`PeopleDao.setGroup`) goes around it for the same
/// reason — this fake mirrors that instead of copyWith.
Person _withGroup(Person p, {String? groupId, required GroupRole role}) =>
    Person(
      id: p.id,
      congregationId: p.congregationId,
      firstName: p.firstName,
      lastName: p.lastName,
      displayName: p.displayName,
      gender: p.gender,
      privilege: p.privilege,
      qualifications: p.qualifications,
      originCongregation: p.originCongregation,
      active: p.active,
      notes: p.notes,
      createdAt: p.createdAt,
      updatedAt: p.updatedAt,
      lastUsed: p.lastUsed,
      hlc: p.hlc,
      groupId: groupId,
      groupRole: groupId == null ? GroupRole.member : role,
      groupSortIndex: p.groupSortIndex,
    );

/// Test-only person list with a single seeded member, reachable through the
/// real `peopleProvider` so the production `groupsWithMembersProvider` ->
/// `GroupCard` chain runs unmodified when it changes.
final _testPeopleProvider =
    NotifierProvider<_TestPeopleController, List<Person>>(
      _TestPeopleController.new,
    );

class _TestPeopleController extends Notifier<List<Person>> {
  @override
  List<Person> build() => [
    Person(
      id: 'p1',
      congregationId: 'c1',
      firstName: '',
      lastName: '',
      displayName: 'Fabián G.',
      gender: Gender.male,
      privilege: Role.elder,
      qualifications: const [],
      originCongregation: '',
      active: true,
      notes: '',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      groupId: 'g1',
      groupRole: GroupRole.member,
    ),
  ];

  void applyPlace(String personId, {String? groupId, required GroupRole role}) {
    state = [
      for (final p in state)
        if (p.id == personId)
          _withGroup(p, groupId: groupId, role: role)
        else
          p,
    ];
  }
}

/// Fakes the repository write behind `GroupActions.place`, routed through
/// [_testPeopleProvider] — enough to exercise the real `GroupCard` ->
/// `PlacePersonSheet` -> `GroupActions.place` -> `groupsWithMembersProvider`
/// -> `GroupCard` round trip without opening a database (no other
/// `GroupActions` method is used by this flow).
class _FakeGroupActions extends GroupActions {
  _FakeGroupActions(super.ref, this._people);

  final _TestPeopleController _people;

  @override
  Future<void> place(
    String personId, {
    String? groupId,
    GroupRole role = GroupRole.member,
  }) async {
    _people.applyPlace(personId, groupId: groupId, role: role);
  }
}

void main() {
  Person person(
    String id,
    String name, {
    String? groupId,
    GroupRole role = GroupRole.member,
  }) => Person(
    id: id,
    congregationId: 'c1',
    firstName: '',
    lastName: '',
    displayName: name,
    gender: Gender.male,
    privilege: Role.elder,
    qualifications: const [],
    originCongregation: '',
    active: true,
    notes: '',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    groupId: groupId,
    groupRole: role,
  );

  Future<void> pump(
    WidgetTester tester, {
    required List<Group> groups,
    required List<Person> people,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // TranslationProvider OUTSIDE ProviderScope, exactly as main.dart and
    // test/ui/participants_view_test.dart do it: slang_flutter needs it in
    // the tree for context.t to resolve.
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            groupsProvider.overrideWithValue(groups),
            peopleProvider.overrideWithValue(people),
            groupsLoadingProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(pizarra.light, Brightness.light),
            home: const Scaffold(body: SafeArea(child: GroupsView())),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('empty directory shows the empty state', (tester) async {
    await pump(tester, groups: const [], people: const []);
    expect(
      find.text('Aún no hay grupos.\nAñade el primero con "Añadir grupo".'),
      findsOneWidget,
    );
  });

  testWidgets('a group lists its members and marks the overseer', (
    tester,
  ) async {
    await pump(
      tester,
      groups: [
        Group(
          id: 'g1',
          congregationId: 'c1',
          name: 'Grupo 1',
          sortIndex: 0,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ],
      people: [
        person('p1', 'Fabián G.', groupId: 'g1', role: GroupRole.overseer),
        person('p2', 'Hugo I.', groupId: 'g1'),
        person('p3', 'Ana L.'),
      ],
    );

    expect(find.text('Grupo 1'), findsOneWidget);
    expect(find.text('Fabián G.'), findsOneWidget);
    expect(find.text('Superintendente'), findsOneWidget);
    expect(find.text('Sin grupo'), findsOneWidget);
    expect(find.text('Ana L.'), findsOneWidget);
  });

  testWidgets(
    'tapping a member opens the placement sheet, pre-filled, and re-rolls '
    'their role',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final group = Group(
        id: 'g1',
        congregationId: 'c1',
        name: 'Grupo 1',
        sortIndex: 0,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: ProviderScope(
            overrides: [
              groupsProvider.overrideWithValue([group]),
              peopleProvider.overrideWith(
                (ref) => ref.watch(_testPeopleProvider),
              ),
              groupsLoadingProvider.overrideWithValue(false),
              groupActionsProvider.overrideWith(
                (ref) => _FakeGroupActions(
                  ref,
                  ref.read(_testPeopleProvider.notifier),
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(pizarra.light, Brightness.light),
              home: const Scaffold(body: SafeArea(child: GroupsView())),
            ),
          ),
        ),
      );
      await tester.pump();

      // Starts a plain member: no role badge on the card yet.
      expect(find.text('Superintendente'), findsNothing);

      await tester.tap(find.text('Fabián G.'));
      await tester.pumpAndSettle();

      // The sheet opened pre-filled at the member's current role (member =
      // index 0), not reset to a blank placement.
      expect(
        tester.widget<SegmentedTabs>(find.byType(SegmentedTabs)).index,
        GroupRole.values.indexOf(GroupRole.member),
      );

      await tester.tap(find.text('Superintendente'));
      await tester.pump();
      // Both the sheet's title and its confirm button read "Poner en un
      // grupo"; the button is the later one in the tree.
      await tester.tap(find.text('Poner en un grupo').last);
      await tester.pumpAndSettle();

      // The sheet is gone and the card now shows the new role.
      expect(find.text('Superintendente'), findsOneWidget);
    },
  );
}
