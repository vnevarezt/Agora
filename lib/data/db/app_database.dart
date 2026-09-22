import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/program_type.dart';
import '../../models/group.dart';
import '../../models/person.dart';
import '../../models/position.dart';
import '../../models/week_type.dart';
import '../../models/hall.dart';
import 'converters.dart';
import 'groups_dao.dart';
import 'people_dao.dart';
import 'tables/assignments.dart';
import 'tables/congregations.dart';
import 'tables/groups.dart';
import 'tables/outbox.dart';
import 'tables/people.dart';
import 'tables/person_absences.dart';
import 'tables/positions.dart';
import 'tables/programs.dart';
import 'tables/projects.dart';

part 'app_database.g.dart';

/// Local database (SQLite encrypted with SQLite3MultipleCiphers in production —
/// see `connection.dart`). The executor is INJECTED so tests can use
/// `NativeDatabase.memory()` without keychain or encryption.
///
/// Schema history:
///   v1: single `participants` table (flat, free-text congregation).
///   v2: phase-1 schema (docs/PHASE1_LOCAL_PERSISTENCE.md) — congregations,
///       people, person_absences, projects, skeleton programs; participants
///       migrated into people + one default congregation, then dropped.
///   v3: phase-2 schema (docs/PHASE2_PROGRAMS_IN_DB.md) — programs gain the
///       content snapshot + per-program config columns; new `assignments`
///       table (one row per filled slot position).
///   v4: phase-3 sync scaffolding (docs/PHASE3_SYNC_SCAFFOLDING.md) —
///       `outbox` dirty-set + `sync_state` cursors (both local-only).
///   v5: phase-4b-2 sharing — `sync_state.missing_key_version` remembers a
///       CCK version the cursor was allowed past, so recovering that key can
///       rewind and re-pull what was skipped.
///   v6: language-free week identity — `programs.week_start` (ISO Monday) and
///       `programs.content_lang`. Both nullable and both backfilled by the
///       reconciler rather than by SQL, because resolving a localized week
///       label into a date needs the cached workbook, which a migration
///       cannot reach.
///   v7: field service groups (design doc §4) — new `groups` table and the
///       membership columns on `people`. Additive: existing people keep a
///       null `group_id`, which the UI shows as "no group".
///   v8: phase 1 of the multi-program work — `programs.period_start`,
///       `period_end` and `revision`. The period is backfilled from
///       `week_start` rather than left null, so no consumer carries a
///       "derive it when missing" fallback.
///   v9: phase 2 — the `positions` table, a congregation's own catalogue of
///       posts. Additive and empty: nothing is seeded by the migration,
///       because the seed belongs to whoever enables a program type and has
///       to stay idempotent against a catalogue the congregation has pruned.
@DriftDatabase(
  tables: [
    Congregations,
    Groups,
    People,
    PersonAbsences,
    Projects,
    Programs,
    Positions,
    AssignmentRows,
    Outbox,
    SyncState,
  ],
  daos: [PeopleDao, GroupsDao],
)
class AppDatabase extends _$AppDatabase {
  /// [defaultCongregationName] is only used by the v1→v2 migration when no
  /// participant carries a usable congregation string (the UI passes the
  /// localized fallback; the Spanish default keeps tests self-contained).
  /// [defaultCongregationName] names the congregation seeded on first open.
  /// The app always injects the localized `t.congregation.defaultName`
  /// (`state/db_provider.dart`); this fallback only applies to direct
  /// constructions in tests, so it is intentionally not localized.
  AppDatabase(super.e, {this.defaultCongregationName = 'My congregation'});

  final String defaultCongregationName;

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // v1 predates every other table: this step creates them with
        // Migrator.createTable, which always uses the CURRENT schema
        // shape — so the later steps must NOT run on top of it.
        await _migrateV1ToV2(m);
        return;
      }
      if (from < 3) await _migrateV2ToV3(m);
      // Same trap as v1 above, one table down: _migrateV3ToV4 CREATES
      // sync_state, and Migrator.createTable always uses the CURRENT
      // shape — so the column v5 adds is already there and adding it
      // again would fail.
      if (from < 4) {
        await _migrateV3ToV4(m);
      } else if (from < 5) {
        await _migrateV4ToV5(m);
      }
      // Safe after every path above: `programs` is created at its v2 shape
      // by _migrateV2ToV3's predecessor, and the from<2 path returned
      // early with the current shape already in place.
      if (from < 6) await _migrateV5ToV6(m);
      if (from < 7) await _migrateV6ToV7(m);
      if (from < 8) await _migrateV7ToV8(m);
      if (from < 9) await _migrateV8ToV9(m);
    },
    beforeOpen: (details) async {
      // Runs after migrations: soft deletes make FK violations rare, but
      // hard paths (replaceAll, reset) must still be caught early.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// v1 → CURRENT. One transaction (drift wraps migrations): create every
  /// other table (Migrator.createTable always uses the current shape, which
  /// is why this step replaces the whole chain), move every participant into
  /// `people` under ONE default congregation, keep the old free text in
  /// `originCongregation` when it differs, drop `participants`. Rationale:
  /// the old field mixed the tenant with a visitor's home congregation —
  /// only the first becomes an FK; no tenants are auto-created from stray
  /// strings (plan §"Migration v1→v2").
  Future<void> _migrateV1ToV2(Migrator m) async {
    await m.createTable(congregations);
    await m.createTable(groups);
    await m.createTable(people);
    await m.createTable(personAbsences);
    await m.createTable(projects);
    await m.createTable(programs);
    await m.createTable(positions);
    await m.createTable(assignmentRows);
    await m.createTable(outbox);
    await m.createTable(syncState);
    await m.createIndex(groupsCongregationIdx);
    await m.createIndex(peopleCongregationIdx);
    await m.createIndex(personAbsencesPersonIdx);
    await m.createIndex(projectsCongregationIdx);
    await m.createIndex(programsProjectIdx);
    await m.createIndex(positionsCongregationIdx);
    await m.createIndex(assignmentsProgramIdx);

    final rows = await customSelect('SELECT * FROM participants').get();
    if (rows.isNotEmpty) {
      // Most frequent congregation string, grouped accent/case-insensitively
      // (that group is the user's own hall in practice). The winning group's
      // most frequent raw spelling becomes the congregation name.
      final groupCounts = <String, int>{};
      final spellings = <String, Map<String, int>>{};
      for (final row in rows) {
        final raw = row.read<String>('congregation').trim();
        if (raw.isEmpty) continue;
        final key = normalizeName(raw);
        groupCounts[key] = (groupCounts[key] ?? 0) + 1;
        final variants = spellings.putIfAbsent(key, () => {});
        variants[raw] = (variants[raw] ?? 0) + 1;
      }

      var congregationName = defaultCongregationName;
      if (groupCounts.isNotEmpty) {
        final topGroup = groupCounts.entries
            .reduce((a, b) => b.value > a.value ? b : a)
            .key;
        congregationName = spellings[topGroup]!.entries
            .reduce((a, b) => b.value > a.value ? b : a)
            .key;
      }
      final congregationKey = normalizeName(congregationName);

      final now = DateTime.now().toUtc();
      final congregationId = const Uuid().v4();
      await into(congregations).insert(
        CongregationsCompanion.insert(
          id: congregationId,
          name: congregationName,
          // First color of the dashboard palette; the cycled assignment for
          // new congregations lands with milestone 3.
          color: 0xFF7A2230,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await batch((b) {
        for (final row in rows) {
          final origin = row.read<String>('congregation').trim();
          b.insert(
            people,
            PeopleCompanion.insert(
              id: row.read<String>('id'),
              congregationId: congregationId,
              displayName: row.read<String>('name'),
              gender: Gender.values.byName(row.read<String>('gender')),
              privilege: Role.values.byName(row.read<String>('role')),
              originCongregation: Value(
                normalizeName(origin) == congregationKey ? '' : origin,
              ),
              active: Value(row.read<bool>('active')),
              notes: Value(row.read<String>('notes')),
              createdAt: row.read<DateTime>('created_at'),
              updatedAt: row.read<DateTime>('updated_at'),
              lastUsed: Value(row.readNullable<DateTime>('last_used')),
            ),
          );
        }
      });
    }

    await m.deleteTable('participants');
  }

  /// v2 → v3 (docs/PHASE2_PROGRAMS_IN_DB.md): programs gain the content
  /// snapshot and per-program config columns; assignments arrive as their
  /// own table. Existing skeleton programs keep NULL content — the snapshot
  /// service fills it the first time their project opens.
  Future<void> _migrateV2ToV3(Migrator m) async {
    await m.addColumn(programs, programs.sortIndex);
    await m.addColumn(programs, programs.contentJson);
    await m.addColumn(programs, programs.titleOverridesJson);
    await m.addColumn(programs, programs.startTime);
    await m.addColumn(programs, programs.durationMinutes);
    await m.addColumn(programs, programs.auxRoom);
    await m.createTable(assignmentRows);
    await m.createIndex(assignmentsProgramIdx);
  }

  /// v3 → v4 (docs/PHASE3_SYNC_SCAFFOLDING.md): local-only sync bookkeeping.
  Future<void> _migrateV3ToV4(Migrator m) async {
    await m.createTable(outbox);
    await m.createTable(syncState);
  }

  /// v4 → v5 (phase 4b-2): remembers a CCK version the pull cursor was
  /// allowed past. Nullable, so existing rows need no backfill — null
  /// correctly means "nothing was ever skipped here".
  Future<void> _migrateV4ToV5(Migrator m) async {
    await m.addColumn(syncState, syncState.missingKeyVersion);
  }

  /// v5 → v6: a week identity that does not change with the meeting language,
  /// and a snapshot that says which language it is in.
  ///
  /// Deliberately no backfill. Turning "7-13 DE JULIO" into 2026-07-13 needs
  /// the cached workbook to match against, which a migration has no access to
  /// — and a program with no resolvable week is already broken today, so
  /// nothing is lost by leaving it null. The reconciler resolves both columns
  /// on its next pass, which is also what repairs projects whose programs are
  /// already a mix of languages.
  Future<void> _migrateV5ToV6(Migrator m) async {
    await m.addColumn(programs, programs.weekStart);
    await m.addColumn(programs, programs.contentLang);
  }

  /// v6 → v7 (design doc §4): field service groups. New `groups` table plus
  /// the membership columns on `people`, both additive — existing people
  /// keep a null `group_id`.
  Future<void> _migrateV6ToV7(Migrator m) async {
    await m.createTable(groups);
    await m.createIndex(groupsCongregationIdx);
    await m.addColumn(people, people.groupId);
    await m.addColumn(people, people.groupRole);
    await m.addColumn(people, people.groupSortIndex);
  }

  /// v7 -> v8 (phase 1): the period a program covers and the revision of the
  /// sheet printed from it. Additive.
  ///
  /// The period is BACKFILLED, not left null: `mwb-s140` is weekly, so its
  /// period is the week's Monday through the Sunday six days later, and every
  /// row that already knows its `weekStart` can say so. Leaving them null
  /// would make "derive it from weekStart when it is missing" a fallback every
  /// consumer carries forever.
  Future<void> _migrateV7ToV8(Migrator m) async {
    await m.addColumn(programs, programs.periodStart);
    await m.addColumn(programs, programs.periodEnd);
    await m.addColumn(programs, programs.revision);
    await customStatement(
      "UPDATE programs SET period_start = week_start, "
      "period_end = date(week_start, '+6 days') WHERE week_start IS NOT NULL",
    );
  }

  /// v8 -> v9 (phase 2): the position catalogue. Additive, and deliberately
  /// EMPTY — no congregation gets a seeded catalogue out of this.
  ///
  /// Seeding belongs to whoever enables a program type, because it has to be
  /// idempotent against a catalogue the congregation has already pruned: a
  /// congregation that removed `video` must not get it back. A migration runs
  /// once per database and cannot make that promise for the next open.
  Future<void> _migrateV8ToV9(Migrator m) async {
    await m.createTable(positions);
    await m.createIndex(positionsCongregationIdx);
  }
}
