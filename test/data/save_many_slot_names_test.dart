// An accepted autofill proposal is one decision, so it lands as one write.
//
// Half a proposal is a month nobody chose: the posts that made it look done,
// the rest look forgotten, and the message saying the write failed would be
// wrong about which.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/data/db/app_database.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/state/dashboard_provider.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/program_reconciler.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late String programId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    final congregationId = await container
        .read(congregationsRepositoryProvider)
        .ensureDefault();
    final projectId = await container
        .read(projectsRepositoryProvider)
        .create(
          name: 'Agosto',
          congregationId: congregationId,
          weeks: const [(start: '2026-08-03', label: '3-9 DE AGOSTO')],
        );
    programId =
        (await container.read(programsRepositoryProvider).byProject(projectId))
            .single
            .id;
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<Map<String, List<String>>> stored() async {
    final rows = await container
        .read(programsRepositoryProvider)
        .assignmentsByPrograms([programId]);
    final bySlot = <String, List<String>>{};
    for (final row in rows) {
      bySlot.putIfAbsent(row.slotKey, () => []).add(row.displayName);
    }
    return bySlot;
  }

  test('every slot lands', () async {
    await container
        .read(programsRepositoryProvider)
        .saveManySlotNames(
          programId: programId,
          slots: {
            ('entrance', Hall.main): ['Ana R.', 'Bruno S.'],
            ('microphone-2', Hall.main): ['Carla M.'],
          },
        );

    expect(await stored(), {
      'entrance': ['Ana R.', 'Bruno S.'],
      'microphone-2': ['Carla M.'],
    });
  });

  test('one slot failing leaves none of them written', () async {
    // The only way to make SQLite refuse one row in the middle of the batch.
    await db.customStatement(
      "CREATE TRIGGER refuse_poison BEFORE INSERT ON assignments "
      "WHEN NEW.slot_key = 'poison' "
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );

    await expectLater(
      container
          .read(programsRepositoryProvider)
          .saveManySlotNames(
            programId: programId,
            slots: {
              ('entrance', Hall.main): ['Ana R.'],
              ('poison', Hall.main): ['Bruno S.'],
              ('microphone-2', Hall.main): ['Carla M.'],
            },
          ),
      throwsA(anything),
    );

    expect(await stored(), isEmpty);
  });
}
