import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../models/hall.dart';
import '../../models/week.dart';
import '../../models/week_type.dart';
import '../db/app_database.dart';
import '../sync/sync_scribe.dart';
import '../../domain/mwb_calendar.dart';

/// The period a week-identified program covers, as the two column values.
///
/// `mwb-s140` is weekly, so the period is the week's Monday through the Sunday
/// six days later. It is derived in ONE place because FOUR writes set
/// `Programs.weekStart` — the insert, the identity repair in
/// `ProjectsRepository.update`, [ProgramsRepository.setWeekStart] and
/// [ProgramsRepository.setContent] — and a row whose period depends on which
/// of them touched it last is no better than a row without one. The v7 -> v8
/// migration backfills with the same rule, in SQL.
///
/// An empty [weekStart] yields absent values, so a write that must not
/// overwrite a good identity with nothing does not overwrite its period
/// either.
({Value<String?> start, Value<String?> end}) weekPeriod(String weekStart) =>
    weekStart.isEmpty
    ? (start: const Value.absent(), end: const Value.absent())
    : (start: Value(weekStart), end: Value(weekEndFor(weekStart)));

/// Domain API over a project's programs and their assignments (phase 2,
/// docs/PHASE2_PROGRAMS_IN_DB.md). THE write path, stamped with HLC +
/// outbox (docs/PHASE3_SYNC_SCAFFOLDING.md).
class ProgramsRepository {
  ProgramsRepository(this._db, this._scribe);

  final AppDatabase _db;
  final SyncScribe _scribe;

  SimpleSelectStatement<$ProgramsTable, ProgramRecord> _aliveByProject(
    String projectId,
  ) => _db.select(_db.programs)
    ..where((t) => t.projectId.equals(projectId) & t.deletedAt.isNull())
    ..orderBy([(t) => OrderingTerm.asc(t.sortIndex)]);

  Future<List<ProgramRecord>> byProject(String projectId) =>
      _aliveByProject(projectId).get();

  Stream<List<ProgramRecord>> watchByProject(String projectId) =>
      _aliveByProject(projectId).watch();

  /// Snapshot bookkeeping, NOT a user edit: `updatedAt` stays untouched so
  /// merely opening a project never moves the dashboard "edited" label.
  /// Still stamped + enqueued: the content must replicate (self-contained
  /// programs, DATA_ARCHITECTURE.md §2).
  ///
  /// [lang] is the workbook language [week] came from, and recording it is what
  /// makes staleness detectable later. The week also knows its own real date,
  /// so writing the snapshot is what backfills [Programs.weekStart] on rows
  /// that predate v6 — an empty one is left alone rather than overwriting a
  /// good identity with nothing.
  ///
  /// [Programs.date] moves with the snapshot too. It is the week heading as
  /// this workbook prints it, so a program re-snapshotted into another
  /// language must carry that language's heading; leaving it behind is what
  /// used to show a Spanish week chip over an English program.
  Future<void> setContent(String programId, Week week, String lang) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await (_db.update(
        _db.programs,
      )..where((t) => t.id.equals(programId))).write(
        ProgramsCompanion(
          contentJson: Value(jsonEncode(week.toJson())),
          contentLang: Value(lang),
          date: week.date.isEmpty ? const Value.absent() : Value(week.date),
          weekStart: week.weekStart.isEmpty
              ? const Value.absent()
              : Value(week.weekStart),
          periodStart: weekPeriod(week.weekStart).start,
          periodEnd: weekPeriod(week.weekStart).end,
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.program, programId, hlc);
    });
  }

  /// Records the week's real date without touching the snapshot.
  ///
  /// For the case where the identity can be resolved — some cached workbook
  /// lists this week — but the one the congregation now meets in is not on
  /// disk yet. The program keeps the content it has, and the reconciler
  /// finishes the job once the right workbook lands.
  Future<void> setWeekStart(String programId, String weekStart) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await (_db.update(
        _db.programs,
      )..where((t) => t.id.equals(programId))).write(
        ProgramsCompanion(
          weekStart: Value(weekStart),
          periodStart: weekPeriod(weekStart).start,
          periodEnd: weekPeriod(weekStart).end,
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.program, programId, hlc);
    });
  }

  Future<void> setWeekType(String programId, WeekType weekType) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await (_db.update(
        _db.programs,
      )..where((t) => t.id.equals(programId))).write(
        ProgramsCompanion(
          weekType: Value(weekType),
          updatedAt: Value(DateTime.now().toUtc()),
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.program, programId, hlc);
    });
  }

  Future<void> setTitleOverrides(
    String programId,
    Map<String, String> overrides,
  ) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await (_db.update(
        _db.programs,
      )..where((t) => t.id.equals(programId))).write(
        ProgramsCompanion(
          titleOverridesJson: Value(jsonEncode(overrides)),
          updatedAt: Value(DateTime.now().toUtc()),
          hlc: Value(hlc),
        ),
      );
      await _scribe.enqueue(SyncEntity.program, programId, hlc);
    });
  }

  /// Meeting config. The editor exposes ONE toggle/values for the whole
  /// project (current UX), so this writes every alive program of it; only
  /// the provided fields change.
  Future<void> setProjectConfig(
    String projectId, {
    String? startTime,
    int? durationMinutes,
    bool? auxRoom,
  }) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      final programIds = [for (final p in await byProject(projectId)) p.id];
      await (_db.update(
            _db.programs,
          )..where((t) => t.projectId.equals(projectId) & t.deletedAt.isNull()))
          .write(
            ProgramsCompanion(
              startTime: startTime == null
                  ? const Value.absent()
                  : Value(startTime),
              durationMinutes: durationMinutes == null
                  ? const Value.absent()
                  : Value(durationMinutes),
              auxRoom: auxRoom == null ? const Value.absent() : Value(auxRoom),
              updatedAt: Value(DateTime.now().toUtc()),
              hlc: Value(hlc),
            ),
          );
      for (final programId in programIds) {
        await _scribe.enqueue(SyncEntity.program, programId, hlc);
      }
    });
  }

  /// The identity of every alive program, plus whether any of them is still
  /// missing one. Feeds the cache purge, which must not drop a workbook a
  /// program still needs — and must not run at all while a program's week is
  /// unidentified, because then there is no telling which workbook that is.
  Future<({Set<String> weekStarts, bool anyUnidentified})>
  aliveWeekStarts() async {
    final rows =
        await (_db.selectOnly(_db.programs)
              ..addColumns([_db.programs.weekStart])
              ..where(_db.programs.deletedAt.isNull()))
            .get();
    final weekStarts = <String>{};
    var anyUnidentified = false;
    for (final row in rows) {
      final weekStart = row.read(_db.programs.weekStart);
      if (weekStart == null || weekStart.isEmpty) {
        anyUnidentified = true;
      } else {
        weekStarts.add(weekStart);
      }
    }
    return (weekStarts: weekStarts, anyUnidentified: anyUnidentified);
  }

  /// One program's alive assignments, reactive.
  ///
  /// The week editor hydrates its form once and writes back; a rota has no
  /// form — its cells read straight from here, so a name written on one
  /// device shows up on another as soon as sync lands it.
  Stream<List<AssignmentRecord>> watchAssignments(String programId) =>
      (_db.select(_db.assignmentRows)
            ..where((t) => t.programId.equals(programId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .watch();

  /// Every alive assignment on the device, reactive.
  ///
  /// Whole-database on purpose, like `PositionsRepository.watchEvery`: the
  /// question it answers is whether one person is on two posts at one meeting,
  /// and the two posts can live in two programs of two types in two different
  /// projects. A per-project stream could not see the clash the sheet prints.
  Stream<List<AssignmentRecord>> watchEveryAssignment() =>
      (_db.select(_db.assignmentRows)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .watch();

  Future<List<AssignmentRecord>> assignmentsByPrograms(
    List<String> programIds,
  ) {
    if (programIds.isEmpty) return Future.value(const []);
    return (_db.select(
      _db.assignmentRows,
    )..where((t) => t.programId.isIn(programIds) & t.deletedAt.isNull())).get();
  }

  /// Writes the whole name list of one slot row in one hall: empty names
  /// tombstone their position, new names insert, changed names update.
  /// Positions beyond [names] are tombstoned too (a slot that shrank).
  Future<void> saveSlotNames({
    required String programId,
    required String slotKey,
    required Hall hall,
    required List<String> names,
  }) async {
    final now = DateTime.now().toUtc();
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      final existing =
          await (_db.select(_db.assignmentRows)..where(
                (t) =>
                    t.programId.equals(programId) &
                    t.slotKey.equals(slotKey) &
                    t.hall.equals(hall.name) &
                    t.deletedAt.isNull(),
              ))
              .get();
      final byPosition = {for (final a in existing) a.position: a};

      Future<void> tombstone(String id) async {
        await (_db.update(
          _db.assignmentRows,
        )..where((t) => t.id.equals(id))).write(
          AssignmentRowsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            hlc: Value(hlc),
          ),
        );
        await _scribe.enqueue(SyncEntity.assignment, id, hlc);
      }

      for (var i = 0; i < names.length; i++) {
        final name = names[i].trim();
        final current = byPosition[i];
        if (name.isEmpty) {
          if (current != null) await tombstone(current.id);
        } else if (current == null) {
          final id = const Uuid().v4();
          await _db
              .into(_db.assignmentRows)
              .insert(
                AssignmentRowsCompanion.insert(
                  id: id,
                  programId: programId,
                  slotKey: slotKey,
                  hall: hall,
                  position: i,
                  displayName: name,
                  createdAt: now,
                  updatedAt: now,
                  hlc: Value(hlc),
                ),
              );
          await _scribe.enqueue(SyncEntity.assignment, id, hlc);
        } else if (current.displayName != name) {
          await (_db.update(
            _db.assignmentRows,
          )..where((t) => t.id.equals(current.id))).write(
            AssignmentRowsCompanion(
              displayName: Value(name),
              updatedAt: Value(now),
              hlc: Value(hlc),
            ),
          );
          await _scribe.enqueue(SyncEntity.assignment, current.id, hlc);
        }
      }

      for (final a in existing) {
        if (a.position >= names.length) await tombstone(a.id);
      }
    });
  }

  /// [saveSlotNames] for several slots of one program, all of them or none.
  ///
  /// For a write the person approved as one thing — an accepted autofill
  /// proposal — where half of it landing would leave a month nobody chose.
  Future<void> saveManySlotNames({
    required String programId,
    required Map<(String, Hall), List<String>> slots,
  }) => _db.transaction(() async {
    for (final entry in slots.entries) {
      await saveSlotNames(
        programId: programId,
        slotKey: entry.key.$1,
        hall: entry.key.$2,
        names: entry.value,
      );
    }
  });
}
