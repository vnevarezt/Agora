// The group dropdown must degrade a stale group id instead of crashing: see
// the `knownGroupId` comment in group_placement_fields.dart.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/data/db/app_database.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';
import 'package:agora/ui/participants/participant_modal.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';

void main() {
  testWidgets(
    'a person whose group no longer exists shows "Sin grupo" instead of '
    'crashing',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final person = Person(
        id: 'p1',
        congregationId: 'c1',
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
        // Names a group absent from groupsProvider below — the window left
        // open when a pulled group tombstone and the people that pointed at
        // it land in separate sync pages.
        groupId: 'gone',
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: ProviderScope(
            overrides: [groupsProvider.overrideWithValue(const [])],
            child: MaterialApp(
              theme: buildAppTheme(pizarra.light, Brightness.light),
              home: Scaffold(
                body: PersonModal(original: person, onClose: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Sin grupo'), findsOneWidget);
    },
  );

  testWidgets(
    'saving repairs a dangling group id to null instead of writing it back',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [dbProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      // A soft-deleted group, not a made-up id: the FK is still enforced at
      // the db layer (the row survives its own tombstone), so the only
      // realistic way a live person ends up with a group that "no longer
      // exists" is a row `groupsProvider` filters out as dead — the same gap
      // `EntityCodec.apply` leaves open by writing the group tombstone
      // without also clearing the people that pointed at it.
      final groupsRepo = container.read(groupsRepositoryProvider);
      final ghost = await groupsRepo.create('Grupo fantasma');
      await groupsRepo.delete(ghost.id);

      final person = Person(
        id: 'p1',
        // Resolved to the default congregation by the repository on save
        // (same convention as `_isCreating` in participant_modal.dart), so
        // this in-memory FK never has to name a row the fresh db lacks.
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
        groupId: ghost.id,
      );
      final peopleRepo = container.read(peopleRepositoryProvider);
      await peopleRepo.save(person);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TranslationProvider(
            child: MaterialApp(
              theme: buildAppTheme(pizarra.light, Brightness.light),
              home: Scaffold(
                body: PersonModal(original: person, onClose: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Sin grupo'), findsOneWidget);

      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      final stored = (await peopleRepo.all()).single;
      expect(stored.groupId, isNull);
    },
  );
}
