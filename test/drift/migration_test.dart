// v1 → v2 migration (docs/PHASE1_LOCAL_PERSISTENCE.md): schema validity via
// drift's SchemaVerifier, plus the data mapping — participants become people
// under ONE default congregation, the old free text survives in
// `originCongregation` only for visitors, and `participants` is dropped.
//
// Regenerate helpers after schema changes:
//   dart run drift_dev schema dump lib/data/db/app_database.dart drift_schemas/
//   dart run drift_dev schema generate drift_schemas/ test/drift/generated/

import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/week_type.dart';

import 'generated/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  // The enum-backed columns default to a spelled-out string, because the
  // schema dump re-emits that expression into generated code that cannot see
  // the enum. These lines are the coupling that spelling gives up: rename a
  // value and the default silently stops matching what the column stores.
  test('the spelled-out column defaults still name a real enum value', () {
    expect(GroupRole.member.name, 'member');
    expect(WeekType.normal.name, 'normal');
    expect(PositionAppliesTo.both.name, 'both');
    expect(SlotTarget.person.name, 'person');
    expect(PositionRotation.rotate.name, 'rotate');
  });

  test('empty v1 migrates to a valid current schema', () async {
    final connection = await verifier.startAt(1);
    final db = AppDatabase(connection);
    await verifier.migrateAndValidate(db, 9);

    // No participants → no auto-created congregation.
    expect(await db.select(db.congregations).get(), isEmpty);
    expect(await db.peopleDao.count(), 0);
    await db.close();
  });

  test('v2 with skeleton programs migrates to current keeping rows', () async {
    final schema = await verifier.schemaAt(2);
    schema.rawDatabase.execute('''
      INSERT INTO congregations (id, name, number, color, settings_json,
        created_at, updated_at)
      VALUES ('c1', 'Norte', '', 1, '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO projects (id, congregation_id, name, notes,
        created_at, updated_at)
      VALUES ('pr1', 'c1', 'Julio', '',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO programs (id, project_id, program_type_id, week_type,
        date, label, created_at, updated_at)
      VALUES ('pg1', 'pr1', 'mwb-s140', 'normal', '7-13 DE JULIO', '',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
    ''');

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 9);

    // The skeleton program survives with NULL content (the snapshot
    // service fills it on first open) and the defaults in place.
    final program = await db.select(db.programs).getSingle();
    expect(program.id, 'pg1');
    expect(program.contentJson, isNull);
    expect(program.titleOverridesJson, '{}');
    expect(program.auxRoom, isNull);

    // The new assignments/outbox/sync_state tables are queryable and empty.
    expect(await db.select(db.assignmentRows).get(), isEmpty);
    expect(await db.select(db.outbox).get(), isEmpty);
    expect(await db.select(db.syncState).get(), isEmpty);
    await db.close();
  });

  test('participants become people under one default congregation', () async {
    final schema = await verifier.schemaAt(1);

    // Fixture straight into the v1 file: two spellings of the same hall
    // (accents/case), one visitor, one empty congregation, inactive rows,
    // null last_used. Dates are ISO text (store_date_time_values_as_text).
    schema.rawDatabase.execute('''
      INSERT INTO participants
        (id, name, gender, role, congregation, active, notes,
         created_at, updated_at, last_used)
      VALUES
        ('a1', 'Juan Pérez', 'male', 'elder', 'CONSTITUCIÓN J.A CASTRO', 1,
         'nota', '2026-01-10T10:00:00.000Z', '2026-01-12T10:00:00.000Z',
         '2026-02-01T10:00:00.000Z'),
        ('a2', 'Ana López', 'female', 'publisher', 'CONSTITUCIÓN J.A CASTRO',
         0, '', '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z', NULL),
        ('a3', 'Pedro Gómez', 'male', 'ministerialServant',
         'constitución j.a castro', 1, '', '2026-01-11T10:00:00.000Z',
         '2026-01-11T10:00:00.000Z', NULL),
        ('a4', 'Carlos Ruiz', 'male', 'elder', 'Congregación Norte', 1, '',
         '2026-01-11T10:00:00.000Z', '2026-01-11T10:00:00.000Z', NULL),
        ('a5', 'Luis', 'unspecified', 'publisher', '', 1, '',
         '2026-01-11T10:00:00.000Z', '2026-01-11T10:00:00.000Z', NULL);
    ''');

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 9);

    // One congregation, named after the dominant spelling of the top group.
    final congs = await db.select(db.congregations).get();
    expect(congs, hasLength(1));
    expect(congs.single.name, 'CONSTITUCIÓN J.A CASTRO');

    final people = {for (final p in await db.peopleDao.all()) p.id: p};
    expect(people, hasLength(5));

    // Everyone belongs to the default congregation (the FK tenant).
    for (final p in people.values) {
      expect(p.congregationId, congs.single.id);
    }

    // Old free text only survives for visitors (normalized comparison).
    expect(people['a1']!.originCongregation, '');
    expect(people['a3']!.originCongregation, '');
    expect(people['a4']!.originCongregation, 'Congregación Norte');
    expect(people['a5']!.originCongregation, '');

    // Field mapping + preserved stamps.
    final juan = people['a1']!;
    expect(juan.displayName, 'Juan Pérez');
    expect(juan.firstName, '');
    expect(juan.lastName, '');
    expect(juan.gender, Gender.male);
    expect(juan.privilege, Role.elder);
    expect(juan.notes, 'nota');
    expect(juan.qualifications, isEmpty);
    expect(juan.createdAt, DateTime.utc(2026, 1, 10, 10));
    expect(juan.updatedAt, DateTime.utc(2026, 1, 12, 10));
    expect(juan.lastUsed, DateTime.utc(2026, 2, 1, 10));
    expect(people['a2']!.active, false);
    expect(people['a2']!.lastUsed, isNull);
    expect(people['a5']!.isIncomplete, true);

    // The v1 table is gone.
    final leftover = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE name = 'participants'",
        )
        .get();
    expect(leftover, isEmpty);

    await db.close();
  });

  test('v4 sync cursors survive v5 with nothing to skip', () async {
    final schema = await verifier.schemaAt(4);
    schema.rawDatabase.execute('''
      INSERT INTO sync_state (congregation_id, pull_cursor, pushed_through,
        updated_at)
      VALUES ('c1', '2026-01-10T10:00:00.000Z|abc', 7,
        '2026-01-10T10:00:00.000Z');
    ''');

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 9);

    // The cursor is untouched and the new column reads as "nothing was ever
    // skipped here" without any backfill.
    final row = await db.select(db.syncState).getSingle();
    expect(row.pullCursor, '2026-01-10T10:00:00.000Z|abc');
    expect(row.pushedThrough, 7);
    expect(row.missingKeyVersion, isNull);
    await db.close();
  });

  test(
    'all-empty congregation strings fall back to the localized default',
    () async {
      final schema = await verifier.schemaAt(1);
      schema.rawDatabase.execute('''
      INSERT INTO participants
        (id, name, gender, role, congregation, active, notes,
         created_at, updated_at, last_used)
      VALUES
        ('b1', 'Luis', 'unspecified', 'publisher', '', 1, '',
         '2026-01-11T10:00:00.000Z', '2026-01-11T10:00:00.000Z', NULL);
    ''');

      final db = AppDatabase(
        schema.newConnection(),
        defaultCongregationName: 'Mi congregación',
      );
      await verifier.migrateAndValidate(db, 9);

      final congs = await db.select(db.congregations).get();
      expect(congs.single.name, 'Mi congregación');
      expect((await db.peopleDao.all()).single.originCongregation, '');
      await db.close();
    },
  );
  test('v5 programs migrate to v6 keeping their rows and label', () async {
    final schema = await verifier.schemaAt(5);
    schema.rawDatabase.execute('''
      INSERT INTO congregations (id, name, number, color, settings_json,
        created_at, updated_at)
      VALUES ('c1', 'Norte', '', 1, '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO projects (id, congregation_id, name, notes,
        created_at, updated_at)
      VALUES ('pr1', 'c1', 'Julio', '',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO programs (id, project_id, program_type_id, week_type,
        date, sort_index, label, content_json, title_overrides_json,
        created_at, updated_at)
      VALUES ('pg1', 'pr1', 'mwb-s140', 'normal', '7-13 DE JULIO', 0, '',
        '{"date":"7-13 DE JULIO","parts":[]}', '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
    ''');

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 9);

    final program = await db.select(db.programs).getSingle();
    // The localized label stays: it is still what the PDF prints, and it is
    // what the reconciler matches on to work out the week's real date.
    expect(program.date, '7-13 DE JULIO');
    expect(program.contentJson, isNotNull);
    // Both new columns are null on purpose. Resolving them needs the cached
    // workbook, which a migration cannot reach, so the reconciler does it.
    expect(program.weekStart, isNull);
    expect(program.contentLang, isNull);
    await db.close();
  });

  test(
    'v6 gains groups and the membership columns without losing people',
    () async {
      final schema = await verifier.schemaAt(6);
      schema.rawDatabase.execute('''
      INSERT INTO congregations (id, name, number, color, settings_json,
        created_at, updated_at)
      VALUES ('c1', 'Norte', '', 1, '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO people (id, congregation_id, first_name, last_name,
        display_name, gender, privilege, qualifications, origin_congregation,
        active, notes, created_at, updated_at)
      VALUES ('p1', 'c1', 'Hugo', 'Iglesias', 'Hugo I.', 'male', 'publisher',
        '[]', '', 1, '',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
    ''');

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 9);

      // The person survives, unassigned: "no group" is null, not a sentinel.
      final person = await db.select(db.people).getSingle();
      expect(person.id, 'p1');
      expect(person.groupId, isNull);
      expect(person.groupRole, GroupRole.member);
      expect(person.groupSortIndex, 0);

      // The new table exists and is queryable.
      expect(await db.select(db.groups).get(), isEmpty);
      await db.close();
    },
  );

  test(
    'v7 programs have their period backfilled from the week start',
    () async {
      final schema = await verifier.schemaAt(7);
      schema.rawDatabase.execute('''
      INSERT INTO congregations (id, name, number, color, settings_json,
        created_at, updated_at)
      VALUES ('c1', 'Norte', '', 1, '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO projects (id, congregation_id, name, notes,
        created_at, updated_at)
      VALUES ('pr1', 'c1', 'Julio', '',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO programs (id, project_id, program_type_id, week_type,
        week_start, date, sort_index, label, title_overrides_json,
        created_at, updated_at)
      VALUES ('pg1', 'pr1', 'mwb-s140', 'normal', '2026-07-06',
        '6-12 DE JULIO', 0, '', '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
      INSERT INTO programs (id, project_id, program_type_id, week_type,
        date, sort_index, label, title_overrides_json,
        created_at, updated_at)
      VALUES ('pg2', 'pr1', 'mwb-s140', 'normal',
        '13-19 DE JULIO', 1, '', '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
    ''');

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 9);

      final programs = {
        for (final p in await db.select(db.programs).get()) p.id: p,
      };

      // mwb-s140 is weekly, so the period is the Monday through the Sunday six
      // days later. Backfilled rather than left for a consumer to derive.
      expect(programs['pg1']!.periodStart, '2026-07-06');
      expect(programs['pg1']!.periodEnd, '2026-07-12');

      // A week whose start was never resolved has no period to compute. It
      // stays null instead of being given an invented one.
      expect(programs['pg2']!.weekStart, isNull);
      expect(programs['pg2']!.periodStart, isNull);
      expect(programs['pg2']!.periodEnd, isNull);

      // Nothing has been reprinted yet.
      expect(programs.values.every((p) => p.revision == 0), isTrue);
      await db.close();
    },
  );

  test('v8 gains an empty positions catalogue, not a seeded one', () async {
    final schema = await verifier.schemaAt(8);
    schema.rawDatabase.execute('''
      INSERT INTO congregations (id, name, number, color, settings_json,
        created_at, updated_at)
      VALUES ('c1', 'Norte', '', 1, '{}',
        '2026-01-10T10:00:00.000Z', '2026-01-10T10:00:00.000Z');
    ''');

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 9);

    // Seeding is not the migration's job: it has to stay idempotent against a
    // catalogue the congregation has pruned, and a migration runs once.
    expect(await db.select(db.positions).get(), isEmpty);

    // The congregation it will hang off survived the upgrade.
    expect((await db.select(db.congregations).getSingle()).id, 'c1');
    await db.close();
  });

  // _migrateV1ToV2 returns early and Migrator.createTable always uses the
  // CURRENT table shape, so the v1 path is supposed to get `positions` for
  // free. "Supposed to" is how this branch's defects have started, so the
  // column defaults are read back rather than assumed.
  test('the v1 path gets the positions table at its current shape', () async {
    final connection = await verifier.startAt(1);
    final db = AppDatabase(connection);
    await verifier.migrateAndValidate(db, 9);

    await db
        .into(db.congregations)
        .insert(
          CongregationsCompanion.insert(
            id: 'c1',
            name: 'Norte',
            color: 1,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
    await db.customStatement(
      "INSERT INTO positions (id, congregation_id, program_type_id, key, "
      "department, sort_index, created_at, updated_at) "
      "VALUES ('p1', 'c1', 'mwb-s140', 'chairman', 'midweek-meeting', 0, "
      "'2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z')",
    );

    final row = await db.select(db.positions).getSingle();
    expect(row.appliesTo, PositionAppliesTo.both);
    expect(row.targetKind, SlotTarget.person);
    expect(row.rotation, PositionRotation.rotate);
    expect(row.active, isTrue);
    expect(row.minPerMeeting, 1);
    expect(row.maxPerMeeting, 1);

    // Not renamed yet, so the seed's translated label still wins.
    expect(row.name, isNull);
    await db.close();
  });
}
