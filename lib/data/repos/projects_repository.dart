import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/program_type.dart';
import '../../domain/program_types.dart';
import '../../models/hall.dart';
import '../../models/notebook.dart';
import '../../models/program_type_ids.dart';
import '../../models/week_type.dart';
import '../db/app_database.dart';
import '../sync/sync_scribe.dart';
import 'congregations_repository.dart';
import 'positions_repository.dart';
import 'programs_repository.dart';

/// A project with its alive skeleton programs (phase 1: one row per picked
/// week, slots/assignments arrive in phase 2).
typedef ProjectData = ({ProjectRecord project, List<ProgramRecord> programs});

/// Domain API over projects + their programs. THE write path for both:
/// it stamps HLC + outbox (docs/PHASE3_SYNC_SCAFFOLDING.md).
class ProjectsRepository {
  ProjectsRepository(
    this._db,
    this._congregations,
    this._positions,
    this._scribe,
  );

  final AppDatabase _db;
  final CongregationsRepository _congregations;
  final PositionsRepository _positions;
  final SyncScribe _scribe;

  /// Congregation a project belongs to, or null if it is gone. A direct lookup
  /// rather than a read of `projectsProvider`, which derives progress for every
  /// project (assignment counts, week snapshots) — far too much to pull in just
  /// to answer which workbook language a project uses.
  Future<String?> congregationIdOf(String projectId) async {
    final row =
        await (_db.select(_db.projects)
              ..where((p) => p.id.equals(projectId))
              ..limit(1))
            .getSingleOrNull();
    return row?.congregationId;
  }

  /// Alive project ids of one congregation, oldest first. Same reasoning as
  /// [congregationIdOf]: the reconciler runs in the background and must not
  /// subscribe to the dashboard's derived project stream just to learn which
  /// projects a language change touches.
  Future<List<String>> idsByCongregation(String congregationId) async {
    final rows =
        await (_db.selectOnly(_db.projects)
              ..addColumns([_db.projects.id])
              ..where(
                _db.projects.congregationId.equals(congregationId) &
                    _db.projects.deletedAt.isNull(),
              )
              ..orderBy([OrderingTerm.asc(_db.projects.createdAt)]))
            .get();
    return [for (final r in rows) r.read(_db.projects.id)!];
  }

  /// Newest project first (the old controller prepended new ones).
  Stream<List<ProjectData>> watchAll() {
    final query =
        _db.select(_db.projects).join([
            leftOuterJoin(
              _db.programs,
              _db.programs.projectId.equalsExp(_db.projects.id) &
                  _db.programs.deletedAt.isNull(),
            ),
          ])
          ..where(_db.projects.deletedAt.isNull())
          ..orderBy([
            OrderingTerm.desc(_db.projects.createdAt),
            OrderingTerm.asc(_db.programs.sortIndex),
          ]);

    return query.watch().map((rows) {
      // Group join rows by project, preserving the query order.
      final byId = <String, (ProjectRecord, List<ProgramRecord>)>{};
      for (final row in rows) {
        final project = row.readTable(_db.projects);
        final entry = byId.putIfAbsent(project.id, () => (project, []));
        final program = row.readTableOrNull(_db.programs);
        if (program != null) entry.$2.add(program);
      }
      return [
        for (final (project, programs) in byId.values)
          (project: project, programs: programs),
      ];
    });
  }

  /// Returns the new project id (callers chain the content snapshot).
  Future<String> create({
    required String name,
    required String congregationId,
    required List<WeekRef> weeks,
    Set<String> monthlyTypes = const {},
  }) async {
    final congId = congregationId.isEmpty
        ? await _congregations.ensureDefault()
        : congregationId;
    final now = DateTime.now().toUtc();
    final hlc = await _scribe.nextHlc();
    final projectId = const Uuid().v4();
    await _db.transaction(() async {
      await _db
          .into(_db.projects)
          .insert(
            ProjectsCompanion.insert(
              id: projectId,
              congregationId: congId,
              name: name,
              createdAt: now,
              updatedAt: now,
              hlc: Value(hlc),
            ),
          );
      await _scribe.enqueue(SyncEntity.project, projectId, hlc);
      await _insertPrograms(projectId, weeks, now, hlc);
      await _insertMonthlyPrograms(projectId, weeks, monthlyTypes, now, hlc);
    });
    await _seedCatalogues(projectId, congId);
    return projectId;
  }

  /// Putting a program in a project is what "enabling its type" means: there
  /// is no per-type toggle, because which programs a congregation runs is
  /// already said by the programs it makes. So the catalogue is seeded for
  /// the types this project's programs actually carry, and a congregation
  /// that never makes a rota never sees the rota's posts in its settings.
  ///
  /// Outside the project transaction on purpose. [PositionsRepository.seed]
  /// opens its own, and it is idempotent, so a crash between the two costs a
  /// catalogue that appears on the next project instead of a half-written
  /// one — while nesting it would tie a failure in the catalogue to losing
  /// the project the user asked for.
  Future<void> _seedCatalogues(String projectId, String congregationId) async {
    final rows =
        await (_db.selectOnly(_db.programs, distinct: true)
              ..addColumns([_db.programs.programTypeId])
              ..where(
                _db.programs.projectId.equals(projectId) &
                    _db.programs.deletedAt.isNull(),
              ))
            .get();
    for (final row in rows) {
      final id = row.read(_db.programs.programTypeId);
      // An id this build does not know seeds nothing: the catalogue it would
      // need is declared by code that is not here. Its posts arrive by sync
      // from the peer that made them.
      final definition = id == null ? null : programTypes.resolve(id);
      if (definition == null) continue;
      await _positions.seed(congregationId, definition);
    }
  }

  /// Week diffing keeps the surviving programs' ids stable — phase 2 hangs
  /// slots/assignments off them, so re-editing a project must not recreate
  /// its untouched weeks.
  Future<void> update(
    String id, {
    required String name,
    required String congregationId,
    required List<WeekRef> weeks,
    Set<String> monthlyTypes = const {},
  }) async {
    final congId = congregationId.isEmpty
        ? await _congregations.ensureDefault()
        : congregationId;
    final now = DateTime.now().toUtc();
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await (_db.update(_db.projects)..where((t) => t.id.equals(id))).write(
        ProjectsCompanion(
          name: Value(name),
          congregationId: Value(congId),
          updatedAt: Value(now),
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.project, id, hlc);

      // Only the programs this week list speaks for. A project can also hold
      // a month's rota, which no WeekRef will ever match — leaving it in here
      // would tombstone it on the first edit of the project's weeks, and the
      // same goes for a type this build cannot read at all.
      final existing = [
        for (final p in await (_db.select(
          _db.programs,
        )..where((t) => t.projectId.equals(id) & t.deletedAt.isNull())).get())
          if (isWeeklyProgramType(p.programTypeId)) p,
      ];

      // Match on the language-free identity first and fall back to the printed
      // label. Both halves are load-bearing: matching only on the label loses
      // every program the moment the congregation changes language (the modal
      // offers English headings while the rows hold Spanish ones, so all of
      // them look removed and their assignments go with them), while matching
      // only on weekStart loses the rows written before v6, which have none.
      final claimed = <String>{};
      ProgramRecord? matchOf(WeekRef wanted) {
        for (final p in existing) {
          if (claimed.contains(p.id)) continue;
          final start = p.weekStart;
          if (start != null && start.isNotEmpty && start == wanted.start) {
            claimed.add(p.id);
            return p;
          }
        }
        for (final p in existing) {
          if (claimed.contains(p.id)) continue;
          if (p.date == wanted.label) {
            claimed.add(p.id);
            return p;
          }
        }
        return null;
      }

      final matched = {for (final w in weeks) w: matchOf(w)};
      final kept = {
        for (final p in matched.values)
          if (p != null) p.id,
      };
      final removed = [
        for (final p in existing)
          if (!kept.contains(p.id)) p.id,
      ];
      if (removed.isNotEmpty) {
        await (_db.update(
          _db.programs,
        )..where((t) => t.id.isIn(removed))).write(
          ProgramsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            hlc: Value(hlc),
          ),
        );
        for (final programId in removed) {
          await _scribe.enqueue(SyncEntity.program, programId, hlc);
        }
      }
      // Survivors keep their id (phase 2 hangs assignments off it) but get
      // their position reassigned; new weeks are inserted at theirs.
      for (var i = 0; i < weeks.length; i++) {
        final current = matched[weeks[i]];
        if (current == null) {
          await _insertProgram(id, weeks[i], i, now, hlc);
          continue;
        }
        // A survivor matched by label alone has no identity yet: record it, so
        // the next edit matches on the identity and this repair happens once.
        final needsIdentity =
            weeks[i].start.isNotEmpty &&
            (current.weekStart == null || current.weekStart!.isEmpty);
        if (current.sortIndex != i || needsIdentity) {
          await (_db.update(
            _db.programs,
          )..where((t) => t.id.equals(current.id))).write(
            ProgramsCompanion(
              sortIndex: Value(i),
              weekStart: needsIdentity
                  ? Value(weeks[i].start)
                  : const Value.absent(),
              periodStart: weekPeriod(
                needsIdentity ? weeks[i].start : '',
              ).start,
              periodEnd: weekPeriod(needsIdentity ? weeks[i].start : '').end,
              hlc: Value(hlc),
            ),
          );
          await _scribe.enqueue(SyncEntity.program, current.id, hlc);
        }
      }

      await _diffMonthlyPrograms(id, weeks, monthlyTypes, now, hlc);
    });
    await _seedCatalogues(id, congId);
  }

  /// Soft delete, cascading to the project's alive programs.
  Future<void> delete(String id) async {
    final now = DateTime.now().toUtc();
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      final rows =
          await (_db.selectOnly(_db.programs)
                ..addColumns([_db.programs.id])
                ..where(
                  _db.programs.projectId.equals(id) &
                      _db.programs.deletedAt.isNull(),
                ))
              .get();
      final programIds = [for (final r in rows) r.read(_db.programs.id)!];

      await (_db.update(_db.projects)..where((t) => t.id.equals(id))).write(
        ProjectsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.project, id, hlc);
      await (_db.update(
        _db.programs,
      )..where((t) => t.projectId.equals(id) & t.deletedAt.isNull())).write(
        ProgramsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          hlc: Value(hlc),
        ),
      );
      for (final programId in programIds) {
        await _scribe.enqueue(SyncEntity.program, programId, hlc);
      }
    });
  }

  /// Alive assignment counts per (programId, hall) — feeds the dashboard
  /// cards' real progress.
  ///
  /// Aggregated in SQL, not in Dart: the previous version selected every alive
  /// assignment row and grouped them here, so each saved name re-emitted the
  /// whole table and re-derived every project card. `selectOnly(..groupBy)` is
  /// still avoided — that is the builder that starved the event loop with
  /// endless re-emissions (2026-07: timers stopped firing in tests once the
  /// stream became active); customSelect does not share that path.
  Stream<Map<(String, Hall), int>> watchAssignmentCounts() {
    return _db
        .customSelect(
          'SELECT program_id, hall, COUNT(*) AS c FROM assignments '
          'WHERE deleted_at IS NULL GROUP BY program_id, hall',
          readsFrom: {_db.assignmentRows},
        )
        .watch()
        .map(
          (rows) => {
            for (final row in rows)
              (
                row.read<String>('program_id'),
                Hall.values.byName(row.read<String>('hall')),
              ): row.read<int>(
                'c',
              ),
          },
        );
  }

  /// Stamps the export (drives the derived `exported` status).
  Future<void> markExported(String id) async {
    final now = DateTime.now().toUtc();
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await (_db.update(_db.projects)..where((t) => t.id.equals(id))).write(
        ProjectsCompanion(
          exportedAt: Value(now),
          updatedAt: Value(now),
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.project, id, hlc);
    });
  }

  /// Calendar months the picked weeks belong to, in order, as ISO first days.
  ///
  /// Keyed on the week's own Monday, not on where the week ends: a project
  /// whose first week is 27 July carries July, however much of that week
  /// falls in August. One stated rule beats a majority that nobody can
  /// predict from the chips they ticked.
  static List<String> monthsOf(List<WeekRef> weeks) {
    final months = <String>[];
    for (final week in weeks) {
      if (week.start.length < 7) continue;
      final month = '${week.start.substring(0, 7)}-01';
      if (!months.contains(month)) months.add(month);
    }
    months.sort();
    return months;
  }

  /// One program per monthly type per month the project covers.
  ///
  /// `date` is the ISO month rather than a printed label: the label is
  /// language-dependent, and that is exactly why the weeks stopped joining on
  /// theirs. The screen formats the month from [Programs.periodStart].
  Future<void> _insertMonthlyPrograms(
    String projectId,
    List<WeekRef> weeks,
    Set<String> monthlyTypes,
    DateTime now,
    String hlc,
  ) async {
    if (monthlyTypes.isEmpty) return;
    var sortIndex = weeks.length;
    for (final month in monthsOf(weeks)) {
      for (final typeId in monthlyTypes) {
        if (!programTypes.knows(typeId)) continue;
        await _insertMonthly(projectId, typeId, month, sortIndex++, now, hlc);
      }
    }
  }

  Future<void> _insertMonthly(
    String projectId,
    String typeId,
    String month,
    int sortIndex,
    DateTime now,
    String hlc,
  ) async {
    final programId = const Uuid().v4();
    final period = programTypes
        .resolve(typeId)!
        .periodOf(
          ProgramContext(
            programId: programId,
            anchorDate: month,
            weekType: WeekType.normal,
            content: null,
            startMinutes: 0,
            durationMinutes: 0,
            auxRoom: false,
          ),
        );
    await _db
        .into(_db.programs)
        .insert(
          ProgramsCompanion.insert(
            id: programId,
            projectId: projectId,
            programTypeId: typeId,
            date: month.substring(0, 7),
            periodStart: Value(period == null ? null : _iso(period.start)),
            periodEnd: Value(period == null ? null : _iso(period.end)),
            sortIndex: Value(sortIndex),
            createdAt: now,
            updatedAt: now,
            hlc: Value(hlc),
          ),
        );
    await _scribe.enqueue(SyncEntity.program, programId, hlc);
  }

  /// Adds the monthly programs the project now wants and tombstones the ones
  /// it no longer does, matching on (type, month) so an untouched month keeps
  /// its program id — and with it every assignment hanging off that id.
  Future<void> _diffMonthlyPrograms(
    String projectId,
    List<WeekRef> weeks,
    Set<String> monthlyTypes,
    DateTime now,
    String hlc,
  ) async {
    final existing = [
      for (final p in await (_db.select(
        _db.programs,
      )..where((t) => t.projectId.equals(projectId))).get())
        if (p.deletedAt == null &&
            !isWeeklyProgramType(p.programTypeId) &&
            programTypes.knows(p.programTypeId))
          p,
    ];
    final wanted = <(String, String)>{
      for (final month in monthsOf(weeks))
        for (final typeId in monthlyTypes)
          if (programTypes.knows(typeId)) (typeId, month),
    };

    final kept = <String>[];
    for (final program in existing) {
      final month = program.periodStart;
      if (month != null && wanted.contains((program.programTypeId, month))) {
        kept.add('${program.programTypeId}|$month');
        continue;
      }
      await (_db.update(
        _db.programs,
      )..where((t) => t.id.equals(program.id))).write(
        ProgramsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.program, program.id, hlc);
    }

    var sortIndex = weeks.length;
    for (final month in monthsOf(weeks)) {
      for (final typeId in monthlyTypes) {
        if (!programTypes.knows(typeId)) continue;
        if (kept.contains('$typeId|$month')) {
          sortIndex++;
          continue;
        }
        await _insertMonthly(projectId, typeId, month, sortIndex++, now, hlc);
      }
    }
  }

  Future<void> _insertPrograms(
    String projectId,
    List<WeekRef> weeks,
    DateTime now,
    String hlc,
  ) async {
    for (var i = 0; i < weeks.length; i++) {
      await _insertProgram(projectId, weeks[i], i, now, hlc);
    }
  }

  Future<void> _insertProgram(
    String projectId,
    WeekRef week,
    int sortIndex,
    DateTime now,
    String hlc,
  ) async {
    final programId = const Uuid().v4();
    await _db
        .into(_db.programs)
        .insert(
          ProgramsCompanion.insert(
            id: programId,
            projectId: projectId,
            programTypeId: ProgramTypeIds.mwbS140,
            date: week.label,
            weekStart: week.start.isEmpty
                ? const Value.absent()
                : Value(week.start),
            periodStart: weekPeriod(week.start).start,
            periodEnd: weekPeriod(week.start).end,
            sortIndex: Value(sortIndex),
            createdAt: now,
            updatedAt: now,
            hlc: Value(hlc),
          ),
        );
    await _scribe.enqueue(SyncEntity.program, programId, hlc);
  }
}

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
