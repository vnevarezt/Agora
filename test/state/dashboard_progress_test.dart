// Dashboard card progress (phase 2): totals from the content snapshot via
// the schedule rules, done from the alive assignment rows, complete status
// reachable.
//
// NOTE: this lives in its own file on purpose. The identical test inside
// test/drift/projects_repository_test.dart hangs (timers stop firing after
// the provider streams warm up) while the very same code passes here — the
// interaction is under suspicion between flutter_test's timer handling and
// the riverpod/drift stream graph, not in the production code, which the
// editor-session and repository tests also cover.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/project.dart';
import 'package:agora/models/week.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/dashboard_provider.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/program_reconciler.dart';

void main() {
  test('cards compute real progress from snapshots + assignments', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final projects = container.read(projectsRepositoryProvider);
    final programs = container.read(programsRepositoryProvider);
    await projects.create(
      name: 'P',
      congregationId: '',
      weeks: [(start: '', label: '7-13 DE JULIO')],
    );
    final program = (await projects.watchAll().first).single.programs.single;

    // One Bible-reading part → schedule slots: chairman (1) + student (1).
    await programs.setContent(
      program.id,
      Week(
        date: '7-13 DE JULIO',
        parts: [
          const Part(
            section: Section.treasures,
            number: 1,
            title: 'Lectura de la Biblia',
            minutes: 4,
          ),
        ],
      ),
      'S',
    );

    // Riverpod 3 pauses unlistened providers: keep the card provider live.
    final sub = container.listen(projectsProvider, (_, _) {});
    addTearDown(sub.close);

    Future<Project> settled() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return container.read(projectsProvider).single;
    }

    var c = await settled();
    expect(c.total, 2);
    expect(c.done, 0);
    expect(c.status, ProjectStatus.draft);

    await programs.saveSlotNames(
      programId: program.id,
      slotKey: 'chairman',
      hall: Hall.main,
      names: ['Andrés'],
    );
    await programs.saveSlotNames(
      programId: program.id,
      slotKey: 'te0',
      hall: Hall.main,
      names: ['Ana'],
    );

    c = await settled();
    expect(c.done, 2);
    expect(c.status, ProjectStatus.complete);
  });

  // The card totals are cached per program, so a snapshot or week-type change
  // has to invalidate that entry.
  test('totals follow snapshot and week-type changes', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final projects = container.read(projectsRepositoryProvider);
    final programs = container.read(programsRepositoryProvider);
    await projects.create(
      name: 'P',
      congregationId: '',
      weeks: [(start: '', label: '7-13 DE JULIO')],
    );
    final program = (await projects.watchAll().first).single.programs.single;

    Week weekWith({required bool withStudy}) => Week(
      date: '7-13 DE JULIO',
      parts: [
        const Part(
          section: Section.treasures,
          number: 1,
          title: 'Lectura de la Biblia',
          minutes: 4,
        ),
        if (withStudy)
          const Part(
            section: Section.christianLife,
            number: 2,
            title: 'Estudio biblico de la congregacion',
            minutes: 30,
          ),
      ],
    );

    await programs.setContent(program.id, weekWith(withStudy: false), 'S');

    final sub = container.listen(projectsProvider, (_, _) {});
    addTearDown(sub.close);

    Future<Project> settled() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return container.read(projectsProvider).single;
    }

    // chairman + student
    expect((await settled()).total, 2);

    // A new snapshot adds the study: conductor + reader.
    await programs.setContent(program.id, weekWith(withStudy: true), 'S');
    expect((await settled()).total, 4);

    // On a circuit overseer visit the study becomes a single speaker.
    await programs.setWeekType(program.id, WeekType.circuitOverseerVisit);
    expect((await settled()).total, 3);

    await programs.setWeekType(program.id, WeekType.normal);
    expect((await settled()).total, 4);
  });

  test('a month\'s rota is sized by its catalogue, not by a week', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final congregations = container.read(congregationsRepositoryProvider);
    final congregationId = await congregations.ensureDefault();
    // Friday midweek, Sunday weekend: August 2026 is four and five.
    await congregations.update(
      congregationId,
      name: 'Valle Verde',
      number: '101',
      settings: const CongregationSettings(midweekDay: 4, weekendDay: 6),
    );
    final projects = container.read(projectsRepositoryProvider);
    final projectId = await projects.create(
      name: 'Agosto 2026',
      congregationId: congregationId,
      weeks: const [],
    );
    final rota = programTypes.resolve(ProgramTypeIds.attendantsAv)!;
    await container
        .read(positionsRepositoryProvider)
        .seed(congregationId, rota);
    await db
        .into(db.programs)
        .insert(
          ProgramsCompanion.insert(
            id: 'rota-august',
            projectId: projectId,
            programTypeId: ProgramTypeIds.attendantsAv,
            date: 'AGOSTO 2026',
            periodStart: const Value('2026-08-01'),
            periodEnd: const Value('2026-08-31'),
            createdAt: DateTime.utc(2026, 7, 20),
            updatedAt: DateTime.utc(2026, 7, 20),
          ),
        );

    final sub = container.listen(projectsProvider, (_, _) {});
    addTearDown(sub.close);
    Future<Project> settled() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return container.read(projectsProvider).single;
    }

    // Ten posts cover both meetings and six only the weekend, and entrance
    // and auditorium hold up to three names each. The number `_partsPerWeek`
    // would have claimed is 14 — a week's worth of an S-140 this program is
    // not.
    final card = await settled();
    expect(card.total, 4 * 14 + 5 * 20);
    expect(card.done, 0);
    expect(card.status, ProjectStatus.draft);

    // Moving the midweek meeting to Saturday gives August 2026 five of them
    // instead of four, so the meter has to move with it. The totals are cached
    // across rebuilds and a rota snapshots nothing, so the meeting weekdays
    // are the only part of this key that can change.
    await congregations.update(
      congregationId,
      name: 'Valle Verde',
      number: '101',
      settings: const CongregationSettings(midweekDay: 5, weekendDay: 6),
    );
    expect((await settled()).total, 5 * 14 + 5 * 20);
  });
}
