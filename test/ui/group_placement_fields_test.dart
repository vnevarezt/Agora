// The two controls both the person modal and the placement sheet now share.
// They used to be near-duplicates that disagreed on this: one disabled the
// role control with no group chosen, the other left it live.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/group.dart';
import 'package:agora/ui/groups/group_placement_fields.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';

void main() {
  Group group(String id, String name) => Group(
    id: id,
    congregationId: 'c1',
    name: name,
    sortIndex: 0,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  Future<void> pump(
    WidgetTester tester, {
    required List<Group> groups,
    required String? groupId,
    required void Function(GroupRole) onRoleChanged,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: buildAppTheme(pizarra.light, Brightness.light),
          home: Scaffold(
            body: GroupPlacementFields(
              groups: groups,
              groupId: groupId,
              role: GroupRole.member,
              onGroupChanged: (_) {},
              onRoleChanged: onRoleChanged,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  test('a group id naming nothing in the list reads as no group', () {
    final groups = [group('g1', 'Grupo 1')];
    expect(knownGroupId(groups, 'g1'), 'g1');
    expect(knownGroupId(groups, 'gone'), isNull);
    expect(knownGroupId(groups, null), isNull);
    expect(knownGroupId(const [], 'g1'), isNull);
  });

  testWidgets('the role control is inert while no group is chosen', (
    tester,
  ) async {
    var changes = 0;
    await pump(
      tester,
      groups: [group('g1', 'Grupo 1')],
      groupId: null,
      onRoleChanged: (_) => changes++,
    );

    await tester.tap(find.text('Superintendente'));
    await tester.pump();

    expect(changes, 0);
  });

  testWidgets('a dangling group id makes it inert too, not just a null one', (
    tester,
  ) async {
    var changes = 0;
    await pump(
      tester,
      groups: [group('g1', 'Grupo 1')],
      groupId: 'gone',
      onRoleChanged: (_) => changes++,
    );

    expect(find.text('Sin grupo'), findsOneWidget);
    await tester.tap(find.text('Superintendente'));
    await tester.pump();

    expect(changes, 0);
  });

  testWidgets('with a live group the role control reports the choice', (
    tester,
  ) async {
    GroupRole? chosen;
    await pump(
      tester,
      groups: [group('g1', 'Grupo 1')],
      groupId: 'g1',
      onRoleChanged: (r) => chosen = r,
    );

    await tester.tap(find.text('Superintendente'));
    await tester.pump();

    expect(chosen, GroupRole.overseer);
  });
}
