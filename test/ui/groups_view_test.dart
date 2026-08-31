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
}
