// The seam phase 1 left open: `buildSlots` derives slots, `saveSlotNames`
// stores them, and until now nothing joined the two. They agree only if the
// derived key is the bare row id and the hall is carried beside it — a slot
// key that folded the hall into itself (the `:aux` suffix this replaces) would
// miss the stored row and drop a name off a printed sheet in silence.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/data/repos/programs_repository.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/schedule_rules.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/dashboard_provider.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/program_reconciler.dart';

Week _week() => Week(
  date: '3-9 DE AGOSTO',
  weekStart: '2026-08-03',
  reading: 'JEREMÍAS 26-28',
  openingSong: '77',
  middleSong: '16',
  closingSong: '71',
  parts: const [
    Part(section: Section.treasures, number: 1, title: 'Tesoro', minutes: 10),
    Part(section: Section.treasures, number: 2, title: 'Perlas', minutes: 10),
    Part(section: Section.treasures, number: 3, title: 'Lectura', minutes: 4),
    Part(section: Section.ministry, number: 4, title: 'Empiece', minutes: 3),
    Part(
      section: Section.ministry,
      number: 5,
      title: 'Explique',
      minutes: 5,
      isTalk: true,
    ),
    Part(
      section: Section.christianLife,
      number: 6,
      title: 'Necesidades',
      minutes: 15,
    ),
    Part(section: Section.christianLife, number: 7, title: 'EBC', minutes: 30),
  ],
);

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late ProgramsRepository repo;
  late String programId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
    final projectId = await container
        .read(projectsRepositoryProvider)
        .create(
          name: 'P',
          congregationId: '',
          weeks: [(start: '2026-08-03', label: '3-9 DE AGOSTO')],
        );
    repo = container.read(programsRepositoryProvider);
    programId = (await repo.byProject(projectId)).single.id;
  });

  List<ProgramSlot> slots() => programTypes
      .resolve(ProgramTypeIds.mwbS140)!
      .buildSlots(
        ProgramContext(
          programId: programId,
          anchorDate: '2026-08-03',
          weekType: WeekType.normal,
          content: _week(),
          startMinutes: 18 * 60 + 30,
          durationMinutes: 105,
          auxRoom: true,
        ),
      );

  test('every derived slot resolves to the row written for it', () async {
    // Written the way ProgramForm writes, and only that way: setMainNames and
    // setAuxNames both pass the bare ProgramRow.id and say the hall beside it.
    // Writing through the derived key instead would make this test agree with
    // itself and prove nothing.
    final schedule = buildSchedule(_week(), 18 * 60 + 30, 105);
    await repo.saveSlotNames(
      programId: programId,
      slotKey: 'chairman',
      hall: Hall.main,
      names: ['Chairman'],
    );
    for (final row in schedule.rows) {
      if (row.slots > 0) {
        await repo.saveSlotNames(
          programId: programId,
          slotKey: row.id,
          hall: Hall.main,
          names: ['${row.id} main'],
        );
      }
      if (row.auxSlots > 0) {
        await repo.saveSlotNames(
          programId: programId,
          slotKey: row.id,
          hall: Hall.aux,
          names: ['${row.id} aux'],
        );
      }
    }

    final rows = await repo.assignmentsByPrograms([programId]);
    final derived = slots();
    expect(rows, hasLength(derived.length));

    for (final slot in derived) {
      final match = rows.where(
        (r) => r.slotKey == slot.slotKey && r.hall == slot.hall,
      );
      expect(
        match,
        hasLength(1),
        reason: '${slot.slotKey}/${slot.hall.name} has no stored row',
      );
    }
  });

  test('a row and its auxiliary parallel share a key and differ by hall', () {
    final pair = slots().where((s) => s.slotKey == 'te2').toList();

    expect(pair.map((s) => s.hall), [Hall.main, Hall.aux]);
    expect(pair.map((s) => s.positionKey).toSet(), hasLength(1));
  });

  test('a name in one hall is not read back in the other', () async {
    await repo.saveSlotNames(
      programId: programId,
      slotKey: 'te2',
      hall: Hall.aux,
      names: ['Sara'],
    );

    final rows = await repo.assignmentsByPrograms([programId]);
    expect(rows.single.hall, Hall.aux);
    expect(rows.where((r) => r.hall == Hall.main), isEmpty);
  });
}
