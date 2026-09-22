// ProgramsRepository on an in-memory DB: slot-name writes (insert, update,
// tombstone), content snapshot bookkeeping, per-project config and ordering.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/data/repos/programs_repository.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/week.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/dashboard_provider.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/program_reconciler.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late String projectId;
  late ProgramsRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
    projectId = await container
        .read(projectsRepositoryProvider)
        .create(
          name: 'P',
          congregationId: '',
          weeks: [
            (start: '', label: '7-13 DE JULIO'),
            (start: '', label: '14-20 DE JULIO'),
          ],
        );
    repo = container.read(programsRepositoryProvider);
  });

  test('byProject follows sortIndex, not the label alphabet', () async {
    final programs = await repo.byProject(projectId);
    // '14-20' sorts before '7-13' alphabetically; sortIndex must win.
    expect(programs.map((p) => p.date), ['7-13 DE JULIO', '14-20 DE JULIO']);
  });

  test('saveSlotNames: insert, update, clear and shrink', () async {
    final program = (await repo.byProject(projectId)).first;

    await repo.saveSlotNames(
      programId: program.id,
      slotKey: 'se1',
      hall: Hall.main,
      names: ['Ana', 'Luis'],
    );
    var rows = await repo.assignmentsByPrograms([program.id]);
    expect(
      {for (final r in rows) r.position: r.displayName},
      {0: 'Ana', 1: 'Luis'},
    );

    // Update one position, clear the other.
    await repo.saveSlotNames(
      programId: program.id,
      slotKey: 'se1',
      hall: Hall.main,
      names: ['Eva', ''],
    );
    rows = await repo.assignmentsByPrograms([program.id]);
    expect({for (final r in rows) r.position: r.displayName}, {0: 'Eva'});

    // A different hall is an independent list.
    await repo.saveSlotNames(
      programId: program.id,
      slotKey: 'se1',
      hall: Hall.aux,
      names: ['Sara'],
    );
    rows = await repo.assignmentsByPrograms([program.id]);
    expect(rows, hasLength(2));

    // Shrinking the list tombstones positions beyond it.
    await repo.saveSlotNames(
      programId: program.id,
      slotKey: 'se1',
      hall: Hall.main,
      names: [],
    );
    rows = await repo.assignmentsByPrograms([program.id]);
    expect(rows.single.hall, Hall.aux);

    // Tombstones stay in the table for future sync.
    final raw = await db
        .customSelect('SELECT COUNT(*) AS n FROM assignments')
        .getSingle();
    expect(raw.read<int>('n'), 3);
  });

  test('setContent stores the snapshot without touching updatedAt', () async {
    final before = (await repo.byProject(projectId)).first;
    final week = Week(
      date: '7-13 DE JULIO',
      reading: 'PROV. 1',
      parts: [
        const Part(
          section: Section.ministry,
          number: 3,
          title: 'Empiece conversaciones',
          minutes: 3,
        ),
      ],
    );

    await repo.setContent(before.id, week, 'S');

    final after = (await repo.byProject(projectId)).first;
    expect(after.contentJson, isNotNull);
    expect(
      after.updatedAt,
      before.updatedAt,
      reason: 'snapshotting is bookkeeping, not an edit',
    );
  });

  test('setContent records the language and backfills the identity', () async {
    final program = (await repo.byProject(projectId)).first;
    expect(program.weekStart, isNull, reason: 'a v6 row starts without one');

    await repo.setContent(
      program.id,
      Week(
        date: 'JULY 6-12',
        weekStart: '2026-07-06',
        parts: [
          const Part(
            section: Section.treasures,
            number: 1,
            title: 'T',
            minutes: 10,
          ),
        ],
      ),
      'E',
    );

    final after = (await repo.byProject(projectId)).first;
    expect(after.contentLang, 'E');
    expect(after.weekStart, '2026-07-06');
  });

  test(
    'a snapshot with no date of its own leaves the identity alone',
    () async {
      final program = (await repo.byProject(projectId)).first;
      await repo.setWeekStart(program.id, '2026-07-06');

      // An old snapshot, decoded from JSON written before weekStart existed.
      await repo.setContent(
        program.id,
        Week(
          date: '6-12 DE JULIO',
          parts: [
            const Part(
              section: Section.treasures,
              number: 1,
              title: 'T',
              minutes: 10,
            ),
          ],
        ),
        'S',
      );

      expect(
        (await repo.byProject(projectId)).first.weekStart,
        '2026-07-06',
        reason: 'never trade a good identity for an empty one',
      );
    },
  );

  test('setProjectConfig writes every program; setWeekType only one', () async {
    await repo.setProjectConfig(projectId, auxRoom: true, startTime: '19:30');
    final programs = await repo.byProject(projectId);
    expect(programs.map((p) => p.auxRoom).toSet(), {true});
    expect(programs.map((p) => p.startTime).toSet(), {'19:30'});
    expect(programs.map((p) => p.durationMinutes).toSet(), {null});

    await repo.setWeekType(programs.first.id, WeekType.circuitOverseerVisit);
    final again = await repo.byProject(projectId);
    expect(again.first.weekType, WeekType.circuitOverseerVisit);
    expect(again.last.weekType, WeekType.normal);
  });

  test('setWeekStart records the period with the identity', () async {
    final program = (await repo.byProject(projectId)).first;
    expect(program.periodStart, isNull);

    await repo.setWeekStart(program.id, '2026-07-06');

    final after = (await repo.byProject(projectId)).first;
    expect(after.periodStart, '2026-07-06');
    expect(after.periodEnd, '2026-07-12');
  });

  test('setContent carries the period in with the snapshot', () async {
    final program = (await repo.byProject(projectId)).first;
    await repo.setContent(
      program.id,
      Week(
        date: '6-12 DE JULIO',
        weekStart: '2026-07-06',
        parts: [
          const Part(
            section: Section.treasures,
            number: 1,
            title: 'T',
            minutes: 10,
          ),
        ],
      ),
      'S',
    );

    final after = (await repo.byProject(projectId)).first;
    expect(after.periodStart, '2026-07-06');
    expect(after.periodEnd, '2026-07-12');
  });

  // The snapshot that leaves the identity alone must leave the period alone
  // too, or a good period is traded for an empty one.
  test('a snapshot with no date of its own leaves the period alone', () async {
    final program = (await repo.byProject(projectId)).first;
    await repo.setWeekStart(program.id, '2026-07-06');
    await repo.setContent(
      program.id,
      Week(
        date: '6-12 DE JULIO',
        parts: [
          const Part(
            section: Section.treasures,
            number: 1,
            title: 'T',
            minutes: 10,
          ),
        ],
      ),
      'S',
    );

    final after = (await repo.byProject(projectId)).first;
    expect(after.periodStart, '2026-07-06');
    expect(after.periodEnd, '2026-07-12');
  });
}
