# Phase 0 — Field Service Groups Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add field service groups — the congregation's real organising unit — as a first-class, syncable entity, and let people be placed in them, filtered by them and picked through them.

**Architecture:** A new `Groups` table plus three columns on `people`
(`groupId`, `groupRole`, `groupSortIndex`) — membership lives on the person
because a publisher belongs to exactly one group, which keeps the picker
join-free and lets LWW settle a double move on its own. Writes go through a
`GroupsRepository` that stamps HLC and enqueues the outbox in the same
transaction, exactly like `PeopleRepository`. No program type, no assignment
and no autofill in this phase: this is the enabler the rest of the
architecture stands on.

**Tech Stack:** Flutter 3.47.0 via fvm, drift/SQLite, Riverpod, slang for i18n,
`flutter_test` + drift's `SchemaVerifier`.

**Spec:** [`docs/superpowers/specs/2026-08-30-multi-program-architecture-design.md`](../specs/2026-08-30-multi-program-architecture-design.md) — §4 (domain model), §9 (schema v7), §11 (phase 0)

## Global Constraints

- **Every command goes through fvm.** `fvm flutter test`, `fvm flutter analyze`,
  `fvm dart run …`. Never bare `flutter`/`dart`.
- **Never run `dart format` directly.** Only `sh tool/format.sh`.
- **The repo is English-only** — code, comments, commit messages. Only the
  strings inside `lib/i18n/*.i18n.json` are translated.
- **In widgets use `context.t`, never the global `t`.**
  `test/i18n_guard_test.dart` enforces this and will fail the build.
- **Never hand-edit generated files** (`*.g.dart`, `test/drift/generated/`).
  Change the source and regenerate.
- **UI colour always comes from `context.tokens.<role>`.** A literal
  `Color(0x…)` under `lib/ui/` is a defect.
- **`es` is the base locale**; a key missing from `en.i18n.json` silently falls
  back to Spanish, so add every key to both files.
- **A drift schema change is a three-step change**: bump `schemaVersion`, write
  the migration, then regenerate the fixtures with `schema dump` +
  `schema generate` and run `test/drift/migration_test.dart`.
- **`fvm flutter analyze` clean and `fvm flutter test` green before every
  commit.** There is no CI; these two are the whole gate.
- **Commits follow Conventional Commits**, subject ≤ 72 chars, imperative,
  lowercase after the colon, no trailing period. Scopes in use include `ui`,
  `sync`, `auth`, `web`, `pdf`, `mwb`, `cloud`, `dashboard`, `deps`, `editor`,
  `naming`. **Never add AI attribution** to a commit, PR or issue.
- **Branch:** work on `feat/field-service-groups`, cut from `main`. `main` is
  never committed to directly.

---

### Task 1: Group model, table and schema v7

Creates the `Groups` table, puts membership columns on `people`, and migrates
v6 → v7. Nothing reads them yet; this task only has to prove that no existing
database loses anything.

**One deliberate divergence from the spec.** §9 lists v7 as one migration
carrying everything — groups, `Positions`, `programs.periodStart/periodEnd/
revision`, `assignments.groupId`. Phase 0 ships **only the groups half** as v7;
the rest arrive as v8 and v9 with the phases that need them. Each phase then
carries a migration that can be written, tested and rolled forward on its own,
which is the whole point of the one-phase-at-a-time rule. Nothing else about
§9 changes.

**Files:**
- Create: `lib/models/group.dart`
- Create: `lib/data/db/tables/groups.dart`
- Modify: `lib/models/person.dart` (fields + `copyWith`)
- Modify: `lib/data/db/tables/people.dart` (three columns)
- Modify: `lib/data/db/app_database.dart` (register table, bump version, add
  migration, extend the v1→v2 path, extend the schema-history comment)
- Test: `test/drift/migration_test.dart`

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `enum GroupRole { member, overseer, assistant }` with
    `extension GroupRoleX on GroupRole { String label(Translations tr); }`
  - `class Group { final String id, congregationId, name; final int sortIndex;
    final DateTime createdAt, updatedAt; final DateTime? deletedAt;
    final String? hlc; Group copyWith({String? name, int? sortIndex,
    DateTime? updatedAt, String? hlc}); }`
  - `Person.groupId` (`String?`), `Person.groupRole` (`GroupRole`, defaults to
    `GroupRole.member`), `Person.groupSortIndex` (`int`, defaults to `0`)
  - drift table classes `Groups` (data class `GroupRecord`) and index
    `groupsCongregationIdx`
  - `AppDatabase.schemaVersion == 7`

- [ ] **Step 1: Write the failing migration test**

Add to `test/drift/migration_test.dart`, and change **every** existing
`await verifier.migrateAndValidate(db, 6);` in that file to `7` (six call
sites, lines 27, 53, 96, 154, 182, 210 at time of writing).

```dart
  test('v6 gains groups and the membership columns without losing people',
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
    await verifier.migrateAndValidate(db, 7);

    // The person survives, unassigned: "no group" is null, not a sentinel.
    final person = await db.select(db.people).getSingle();
    expect(person.id, 'p1');
    expect(person.groupId, isNull);
    expect(person.groupRole, GroupRole.member);
    expect(person.groupSortIndex, 0);

    // The new table exists and is queryable.
    expect(await db.select(db.groups).get(), isEmpty);
    await db.close();
  });
```

Add the import `import 'package:agora/models/group.dart';` at the top of the
test file.

- [ ] **Step 2: Run the test to verify it fails**

Run: `fvm flutter test test/drift/migration_test.dart`
Expected: FAIL — `db.groups` does not exist, `GroupRole` is not defined.

- [ ] **Step 3: Write the model**

`GroupRoleX.label` reads `tr.groups.*`, so the keys have to exist first or
nothing in this task compiles. Add a top-level `groups` object to
`lib/i18n/es.i18n.json`:

```json
  "groups": {
    "roleMember": "Publicador",
    "roleOverseer": "Superintendente",
    "roleAssistant": "Auxiliar"
  },
```

and the same object to `lib/i18n/en.i18n.json` with `"Publisher"`,
`"Overseer"` and `"Assistant"`. Then regenerate:

```bash
fvm dart run slang
```

Task 5 extends this object with the rest of the screen's copy; these three
keys are all Task 1 needs.

Create `lib/models/group.dart`:

```dart
// Field service group: the congregation's own organising unit. Pure model
// (no drift); the table lives in `data/db/tables/groups.dart`.
//
// Membership is NOT here — it is three columns on Person, because a publisher
// belongs to exactly one group. See the design doc §4.

import '../i18n/strings.g.dart';

/// A person's standing inside their group. Exactly one overseer per group is
/// the arrangement; the app warns rather than blocks, because a ministerial
/// servant may serve as group servant where elders are few.
enum GroupRole { member, overseer, assistant }

extension GroupRoleX on GroupRole {
  String label(Translations tr) => switch (this) {
    GroupRole.member => tr.groups.roleMember,
    GroupRole.overseer => tr.groups.roleOverseer,
    GroupRole.assistant => tr.groups.roleAssistant,
  };
}

class Group {
  final String id; // uuid v4
  final String congregationId; // FK: the tenant that owns this group
  final String name;

  /// Position in the congregation's own ordering ("Grupo 1", "Grupo 2"…).
  final int sortIndex;

  final DateTime createdAt; // UTC
  final DateTime updatedAt; // UTC, moves only on user edits
  final DateTime? deletedAt; // soft-delete tombstone; alive = null
  final String? hlc;

  const Group({
    required this.id,
    required this.congregationId,
    required this.name,
    required this.sortIndex,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.hlc,
  });

  Group copyWith({
    String? name,
    int? sortIndex,
    DateTime? updatedAt,
    String? hlc,
  }) => Group(
    id: id,
    congregationId: congregationId,
    name: name ?? this.name,
    sortIndex: sortIndex ?? this.sortIndex,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt,
    hlc: hlc ?? this.hlc,
  );

  @override
  bool operator ==(Object other) =>
      other is Group && other.id == id && other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, updatedAt);
}
```

Create `lib/data/db/tables/groups.dart`:

```dart
import 'package:drift/drift.dart';

import '../../../models/group.dart';
import 'congregations.dart';
import 'sync_columns.dart';

/// Field service group (design doc §4). Membership lives on `people`
/// (`group_id` / `group_role` / `group_sort_index`), not here: a publisher
/// belongs to exactly one group, so the relation is a column, and the picker
/// groups people without a join.
@UseRowClass(Group, generateInsertable: true)
@TableIndex(name: 'groups_congregation_idx', columns: {#congregationId})
class Groups extends Table with SyncColumns {
  TextColumn get congregationId => text().references(Congregations, #id)();

  TextColumn get name => text().withLength(min: 1, max: 60)();

  IntColumn get sortIndex => integer().withDefault(const Constant(0))();
}
```

- [ ] **Step 4: Add the membership columns to Person and the people table**

In `lib/models/person.dart`, add the import
`import 'group.dart';`, three fields after `qualifications`:

```dart
  /// Field service group this person belongs to; null = not placed yet.
  final String? groupId;

  /// Standing inside [groupId]. Meaningless while [groupId] is null.
  final GroupRole groupRole;

  /// Order within the group, as the group's own list shows it.
  final int groupSortIndex;
```

three optional constructor parameters (they must be optional with defaults, or
every existing construction site breaks):

```dart
    this.groupId,
    this.groupRole = GroupRole.member,
    this.groupSortIndex = 0,
```

and three `copyWith` parameters, forwarded with `??` exactly like the others:

```dart
    String? groupId,
    GroupRole? groupRole,
    int? groupSortIndex,
```

```dart
      groupId: groupId ?? this.groupId,
      groupRole: groupRole ?? this.groupRole,
      groupSortIndex: groupSortIndex ?? this.groupSortIndex,
```

Add a comment above `groupId` in `copyWith` recording the trap, because the
next task depends on knowing it:

```dart
    // NOTE: `??` cannot express "clear the group". Removing someone from a
    // group goes through PeopleDao.setGroup, which writes Value(null).
```

In `lib/data/db/tables/people.dart`, add the imports
`import '../../../models/group.dart';` and `import 'groups.dart';`, then three
columns:

```dart
  /// Field service group; null = not placed in one yet.
  TextColumn get groupId => text().nullable().references(Groups, #id)();

  TextColumn get groupRole =>
      textEnum<GroupRole>().withDefault(Constant(GroupRole.member.name))();

  IntColumn get groupSortIndex => integer().withDefault(const Constant(0))();
```

- [ ] **Step 5: Register the table and write the migration**

In `lib/data/db/app_database.dart`:

Add `import 'tables/groups.dart';` and add `Groups,` to the `tables:` list of
`@DriftDatabase` (put it before `People`, since `people` references it).

Extend the schema-history comment:

```dart
///   v7: field service groups (design doc §4) — new `groups` table and the
///       membership columns on `people`. Additive: existing people keep a
///       null `group_id`, which the UI shows as "no group".
```

Bump the version:

```dart
  @override
  int get schemaVersion => 7;
```

Add the upgrade step at the end of `onUpgrade`, after the `from < 6` line:

```dart
      if (from < 7) await _migrateV6ToV7(m);
```

Add the migration itself, next to `_migrateV5ToV6`:

```dart
  Future<void> _migrateV6ToV7(Migrator m) async {
    await m.createTable(groups);
    await m.createIndex(groupsCongregationIdx);
    await m.addColumn(people, people.groupId);
    await m.addColumn(people, people.groupRole);
    await m.addColumn(people, people.groupSortIndex);
  }
```

**And extend `_migrateV1ToV2`** — this is the trap the file already documents
for `sync_state`: the `from < 2` path returns early, so it must create every
table at its current shape or a v1 database arrives at v7 with no `groups`
table. Add beside the other `createTable` calls:

```dart
    await m.createTable(groups);
```

and beside the other `createIndex` calls:

```dart
    await m.createIndex(groupsCongregationIdx);
```

`people` is created there at its current shape, so its three new columns come
for free.

- [ ] **Step 6: Regenerate drift output and the schema fixtures**

```bash
fvm dart run build_runner build --delete-conflicting-outputs
fvm dart run drift_dev schema dump lib/data/db/app_database.dart drift_schemas/
fvm dart run drift_dev schema generate drift_schemas/ test/drift/generated/
```

Expected: `drift_schemas/drift_schema_v7.json` is created; `app_database.g.dart`
and `test/drift/generated/` are rewritten. Do not hand-edit any of them.

- [ ] **Step 7: Run the migration tests to verify they pass**

Run: `fvm flutter test test/drift/migration_test.dart`
Expected: PASS, all tests including the new v6→v7 one.

- [ ] **Step 8: Run the whole suite and the analyzer**

```bash
fvm flutter analyze
fvm flutter test
sh tool/format.sh
```
Expected: analyzer clean, suite green. `Person`'s new parameters are optional,
so no existing construction site should need editing — if one does, the
defaults are wrong.

- [ ] **Step 9: Commit**

```bash
git add lib/models/group.dart lib/models/person.dart \
        lib/data/db/tables/groups.dart lib/data/db/tables/people.dart \
        lib/data/db/app_database.dart lib/data/db/app_database.g.dart \
        drift_schemas/ test/drift/generated/ test/drift/migration_test.dart
git commit -m "feat(sync): add field service groups to the schema"
```

---

### Task 2: Groups DAO and repository

The only write path. Mirrors `PeopleRepository`: HLC stamped and outbox
enqueued inside the same transaction as the row write, so a crash can never
desync them.

**Files:**
- Create: `lib/data/db/groups_dao.dart`
- Create: `lib/data/repos/groups_repository.dart`
- Modify: `lib/data/db/people_dao.dart` (add `setGroup`)
- Modify: `lib/data/repos/people_repository.dart` (add `setGroup`)
- Modify: `lib/data/db/app_database.dart` (`daos:` list)
- Test: `test/drift/groups_repository_test.dart`

**Interfaces:**
- Consumes: `Group`, `GroupRole`, `Person` and `AppDatabase.groups` from Task 1;
  `SyncScribe`/`SyncEntity` from `lib/data/sync/sync_scribe.dart`;
  `CongregationsRepository.ensureDefault()`.
- Produces:
  - `class GroupsDao` with `Stream<List<Group>> watchAll()`,
    `Future<List<Group>> all()`, `Future<void> upsert(Group g)`,
    `Future<void> softDelete(String id, DateTime when, {String? hlc})`,
    `Future<int> nextSortIndex(String congregationId)`
  - `class GroupsRepository` with `Stream<List<Group>> watchAll()`,
    `Future<List<Group>> all()`, `Future<Group> create(String name)`,
    `Future<void> save(Group g)`, `Future<void> delete(String id)`
  - `PeopleDao.setGroup(String personId, {required String? groupId, required
    GroupRole role, required int sortIndex, required DateTime when,
    String? hlc})`
  - `PeopleRepository.setGroup(String personId, {String? groupId, GroupRole
    role = GroupRole.member, int sortIndex = 0})`

- [ ] **Step 1: Write the failing test**

Create `test/drift/groups_repository_test.dart`:

```dart
// GroupsRepository + PeopleRepository.setGroup on an in-memory DB: the
// write path stamps HLC and the outbox, deletes are soft, and clearing a
// person's group actually writes NULL (which copyWith cannot express).

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
  });

  Person person(String id, String name) => Person(
    id: id,
    congregationId: '',
    firstName: '',
    lastName: '',
    displayName: name,
    gender: Gender.male,
    privilege: Role.publisher,
    qualifications: const [],
    originCongregation: '',
    active: true,
    notes: '',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  test('create numbers groups from 0 and stamps hlc + outbox', () async {
    final repo = container.read(groupsRepositoryProvider);

    final first = await repo.create('Grupo 1');
    final second = await repo.create('Grupo 2');

    expect(first.sortIndex, 0);
    expect(second.sortIndex, 1);
    expect(first.congregationId, isNotEmpty);

    final stored = await repo.all();
    expect(stored.map((g) => g.name), ['Grupo 1', 'Grupo 2']);
    expect(stored.every((g) => g.hlc != null), isTrue);

    final outbox = await db.select(db.outbox).get();
    expect(outbox.map((e) => e.entity), everyElement('group'));
    expect(outbox.map((e) => e.entityId), containsAll([first.id, second.id]));
  });

  test('delete is a tombstone, not a row removal', () async {
    final repo = container.read(groupsRepositoryProvider);
    final g = await repo.create('Grupo 1');

    await repo.delete(g.id);

    expect(await repo.all(), isEmpty);
    expect(await db.select(db.groups).get(), hasLength(1));
  });

  test('setGroup places a person and clearing it writes NULL', () async {
    final people = container.read(peopleRepositoryProvider);
    final groups = container.read(groupsRepositoryProvider);
    await people.save(person('p1', 'Hugo I.'));
    final g = await groups.create('Grupo 1');

    await people.setGroup('p1', groupId: g.id, role: GroupRole.overseer);
    var stored = (await people.all()).single;
    expect(stored.groupId, g.id);
    expect(stored.groupRole, GroupRole.overseer);

    await people.setGroup('p1', groupId: null);
    stored = (await people.all()).single;
    expect(stored.groupId, isNull);
    expect(stored.groupRole, GroupRole.member);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `fvm flutter test test/drift/groups_repository_test.dart`
Expected: FAIL — `groups_provider.dart` does not exist.

- [ ] **Step 3: Write the DAO**

Create `lib/data/db/groups_dao.dart`:

```dart
import 'package:drift/drift.dart';

import '../../models/group.dart';
import 'app_database.dart';
import 'tables/groups.dart';

part 'groups_dao.g.dart';

/// Operations on the field service groups. Every read excludes tombstones;
/// deletes are soft, same policy as [PeopleDao].
@DriftAccessor(tables: [Groups])
class GroupsDao extends DatabaseAccessor<AppDatabase> with _$GroupsDaoMixin {
  GroupsDao(super.db);

  SimpleSelectStatement<$GroupsTable, Group> _alive() =>
      select(groups)..where((t) => t.deletedAt.isNull());

  Stream<List<Group>> watchAll() =>
      (_alive()..orderBy([(t) => OrderingTerm.asc(t.sortIndex)])).watch();

  Future<List<Group>> all() =>
      (_alive()..orderBy([(t) => OrderingTerm.asc(t.sortIndex)])).get();

  Future<void> upsert(Group g) =>
      into(groups).insertOnConflictUpdate(g.toInsertable());

  Future<void> softDelete(String id, DateTime when, {String? hlc}) {
    return (update(groups)..where((t) => t.id.equals(id))).write(
      GroupsCompanion(
        deletedAt: Value(when),
        updatedAt: Value(when),
        hlc: hlc == null ? const Value.absent() : Value(hlc),
      ),
    );
  }

  /// One past the highest alive sortIndex, so a new group lands at the end
  /// of the congregation's own ordering.
  Future<int> nextSortIndex(String congregationId) async {
    final rows = await (_alive()
          ..where((t) => t.congregationId.equals(congregationId)))
        .get();
    if (rows.isEmpty) return 0;
    return rows.map((g) => g.sortIndex).reduce((a, b) => a > b ? a : b) + 1;
  }
}
```

Register it in `lib/data/db/app_database.dart`: add
`import 'groups_dao.dart';` and change `daos: [PeopleDao]` to
`daos: [PeopleDao, GroupsDao]`.

- [ ] **Step 4: Add `setGroup` to the people DAO and repository**

In `lib/data/db/people_dao.dart`, add `import '../../models/group.dart';` and:

```dart
  /// Places a person in a group, or clears it with [groupId] `null`.
  /// A dedicated write because `Person.copyWith` cannot express "set to
  /// null": its `??` would silently keep the old group.
  Future<void> setGroup(
    String personId, {
    required String? groupId,
    required GroupRole role,
    required int sortIndex,
    required DateTime when,
    String? hlc,
  }) {
    return (update(people)..where((t) => t.id.equals(personId))).write(
      PeopleCompanion(
        groupId: Value(groupId),
        groupRole: Value(role),
        groupSortIndex: Value(sortIndex),
        updatedAt: Value(when),
        hlc: hlc == null ? const Value.absent() : Value(hlc),
      ),
    );
  }
```

In `lib/data/repos/people_repository.dart`, add
`import '../../models/group.dart';` and:

```dart
  /// Places a person in a group (or clears it with a null [groupId]).
  Future<void> setGroup(
    String personId, {
    String? groupId,
    GroupRole role = GroupRole.member,
    int sortIndex = 0,
  }) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await _db.peopleDao.setGroup(
        personId,
        groupId: groupId,
        role: groupId == null ? GroupRole.member : role,
        sortIndex: groupId == null ? 0 : sortIndex,
        when: DateTime.now().toUtc(),
        hlc: hlc,
      );
      await _scribe.enqueue(SyncEntity.person, personId, hlc);
    });
  }
```

Add `import '../sync/sync_scribe.dart';` if it is not already imported there.

- [ ] **Step 5: Write the groups repository**

Create `lib/data/repos/groups_repository.dart`:

```dart
import 'package:uuid/uuid.dart';

import '../../models/group.dart';
import '../db/app_database.dart';
import '../sync/sync_scribe.dart';
import 'congregations_repository.dart';

/// Domain API over the field service groups. THE write path: it stamps HLC
/// and enqueues the outbox in the same transaction as the row write, so
/// providers and UI must never talk to the DAO directly.
class GroupsRepository {
  GroupsRepository(this._db, this._congregations, this._scribe);

  final AppDatabase _db;
  final CongregationsRepository _congregations;
  final SyncScribe _scribe;

  static const _uuid = Uuid();

  Stream<List<Group>> watchAll() => _db.groupsDao.watchAll();

  Future<List<Group>> all() => _db.groupsDao.all();

  Future<Group> create(String name) async {
    final congregationId = await _congregations.ensureDefault();
    final now = DateTime.now().toUtc();
    final group = Group(
      id: _uuid.v4(),
      congregationId: congregationId,
      name: name.trim(),
      sortIndex: await _db.groupsDao.nextSortIndex(congregationId),
      createdAt: now,
      updatedAt: now,
    );
    await save(group);
    return (await all()).firstWhere((g) => g.id == group.id);
  }

  Future<void> save(Group g) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await _db.groupsDao.upsert(
        g.copyWith(updatedAt: DateTime.now().toUtc(), hlc: hlc),
      );
      await _scribe.enqueue(SyncEntity.group, g.id, hlc);
    });
  }

  Future<void> delete(String id) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await _db.groupsDao.softDelete(id, DateTime.now().toUtc(), hlc: hlc);
      await _scribe.enqueue(SyncEntity.group, id, hlc);
    });
  }
}
```

`SyncEntity.group` does not exist yet — it arrives in Task 3, and until then
this file will not compile. Add the enum value now, as a one-line change to
`lib/data/sync/sync_scribe.dart`:

```dart
enum SyncEntity {
  congregation,
  person,
  personAbsence,
  group,
  project,
  program,
  assignment,
}
```

This deliberately breaks the exhaustive switches in
`lib/data/sync/entity_codec.dart` — that is the compile-time net Task 3 closes.
Finish this task by making them compile with a temporary `case
SyncEntity.group:` that `throw UnimplementedError('Task 3')` in each of the
five switches; Task 3 replaces every one of them.

- [ ] **Step 6: Write the provider file the test imports**

Create `lib/state/groups_provider.dart` with just the repository provider for
now; Task 4 fills in the rest.

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repos/groups_repository.dart';
import 'dashboard_provider.dart';
import 'db_provider.dart';

final groupsRepositoryProvider = Provider<GroupsRepository>(
  (ref) => GroupsRepository(
    ref.watch(dbProvider),
    ref.watch(congregationsRepositoryProvider),
    ref.watch(syncScribeProvider),
  ),
);
```

- [ ] **Step 7: Regenerate and run the tests**

```bash
fvm dart run build_runner build --delete-conflicting-outputs
fvm flutter test test/drift/groups_repository_test.dart
```
Expected: PASS.

- [ ] **Step 8: Run the whole suite and the analyzer**

```bash
fvm flutter analyze
fvm flutter test
sh tool/format.sh
```
Expected: analyzer clean, suite green.

- [ ] **Step 9: Commit**

```bash
git add lib/data/db/groups_dao.dart lib/data/db/groups_dao.g.dart \
        lib/data/db/app_database.dart lib/data/db/app_database.g.dart \
        lib/data/db/people_dao.dart lib/data/repos/groups_repository.dart \
        lib/data/repos/people_repository.dart lib/data/sync/sync_scribe.dart \
        lib/data/sync/entity_codec.dart lib/state/groups_provider.dart \
        test/drift/groups_repository_test.dart
git commit -m "feat(sync): add the groups repository write path"
```

---

### Task 3: Sync plumbing for the group entity

Without this the outbox wedges. `MemberCapabilities.canPush` returns `true` for
an entity kind it does not know, so a `group` doc would be pushed and rejected
by `firestore.rules` — and a single rejected doc fails the whole push batch,
leaving every later write stuck behind it forever.

**Files:**
- Modify: `lib/data/sync/entity_codec.dart` (five switches)
- Modify: `lib/data/sync/sync_seeder.dart`
- Modify: `lib/models/member_capabilities.dart`
- Modify: `firestore.rules`
- Test: `test/data/entity_codec_test.dart`, `test/data/sync_seeder_test.dart`,
  `test/state/push_capabilities_test.dart`

**Interfaces:**
- Consumes: `SyncEntity.group` and `Group` from Task 2.
- Produces: a `group` entity that round-trips through encode/apply, is seeded
  on first push, and is gated by the `people` capability on both client and
  server.

- [ ] **Step 1: Write the failing tests**

Add to `test/data/entity_codec_test.dart` (match the file's existing setup):

```dart
  test('group round-trips through encode and apply', () async {
    await db.into(db.congregations).insert(
      CongregationsCompanion.insert(
        id: 'c1',
        name: 'Norte',
        color: 1,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    await db.into(db.groups).insert(
      Group(
        id: 'g1',
        congregationId: 'c1',
        name: 'Grupo 1',
        sortIndex: 2,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 2),
      ).toInsertable(),
    );

    final codec = EntityCodec(db);
    final payload = await codec.encode(SyncEntity.group, 'g1');
    expect(payload, isNotNull);

    await db.delete(db.groups).go();
    await codec.apply(SyncEntity.group, 'g1', payload!, 'hlc-1');

    final restored = await db.select(db.groups).getSingle();
    expect(restored.name, 'Grupo 1');
    expect(restored.sortIndex, 2);
    expect(restored.hlc, 'hlc-1');
    expect(await codec.congregationOf(SyncEntity.group, 'g1'), 'c1');
    expect(await codec.programTypeOf(SyncEntity.group, 'g1'), isNull);
    expect(await codec.scopeOf(SyncEntity.group, 'g1'), 'people');
  });
```

Add to `test/state/push_capabilities_test.dart`:

```dart
  test('group pushes under the people capability, like a person', () {
    const peopleOnly = MemberCapabilities(people: true);
    const adminOnly = MemberCapabilities(admin: true);
    const editorOnly = MemberCapabilities(editTypes: ['mwb-s140']);

    expect(peopleOnly.canPush('group', null), isTrue);
    expect(adminOnly.canPush('group', null), isTrue);
    expect(editorOnly.canPush('group', null), isFalse);
  });
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `fvm flutter test test/data/entity_codec_test.dart test/state/push_capabilities_test.dart`
Expected: FAIL — `UnimplementedError('Task 3')` from the codec, and
`canPush('group', …)` returning `true` for the editor-only case.

- [ ] **Step 3: Implement the codec cases**

In `lib/data/sync/entity_codec.dart` add `import '../../models/group.dart';`
and replace the five temporary `throw UnimplementedError('Task 3')` cases.

`encode`, next to `SyncEntity.person`:

```dart
      case SyncEntity.group:
        final r = await (_db.select(
          _db.groups,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        if (r == null) return null;
        return {
          'v': 1,
          'congregationId': r.congregationId,
          'name': r.name,
          'sortIndex': r.sortIndex,
          'createdAt': _date(r.createdAt),
          'updatedAt': _date(r.updatedAt),
          'deletedAt': _date(r.deletedAt),
        };
```

`apply`:

```dart
      case SyncEntity.group:
        await _db
            .into(_db.groups)
            .insertOnConflictUpdate(
              Group(
                id: id,
                congregationId: payload['congregationId'] as String,
                name: payload['name'] as String,
                sortIndex: payload['sortIndex'] as int,
                createdAt: _parseDate(payload['createdAt'])!,
                updatedAt: _parseDate(payload['updatedAt'])!,
                deletedAt: _parseDate(payload['deletedAt']),
                hlc: hlc,
              ).toInsertable(),
            );
```

`congregationOf`:

```dart
      case SyncEntity.group:
        final r = await (_db.select(
          _db.groups,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        return r?.congregationId;
```

`programTypeOf` — add `case SyncEntity.group:` to the group of labels that
already fall through to `return null`.

`scopeOf` — a group changes who is in which group, which is directory news, so
it shares the people scope. Add `case SyncEntity.group:` beside
`SyncEntity.person` and `SyncEntity.personAbsence`.

`hlcOf` — add `SyncEntity.group => _db.groups,` to the switch expression.

- [ ] **Step 4: Seed groups on first push**

In `lib/data/sync/sync_seeder.dart`, insert this block after the congregation
is stamped and **before** the people loop, so a pulled person never lands
before the group it points at:

```dart
      final groups = await (_db.select(
        _db.groups,
      )..where((t) => t.congregationId.equals(congregationId))).get();
      for (final g in groups) {
        await stampAndEnqueue(
          SyncEntity.group,
          g.id,
          g.hlc,
          (hlc) => (_db.update(_db.groups)..where((t) => t.id.equals(g.id)))
              .write(GroupsCompanion(hlc: Value(hlc))),
        );
      }
```

- [ ] **Step 5: Gate the entity on both sides**

In `lib/models/member_capabilities.dart`, extend the `canPush` switch — a group
is directory data, so the `people` capability owns it:

```dart
    'person' || 'personAbsence' || 'group' => admin || people,
```

In `firestore.rules`, extend the matching branch of the `items` create/update
rule so the server agrees:

```
              request.resource.data.entity in ['person', 'personAbsence', 'group']
              && (caps(cid).admin == true || caps(cid).people == true)
```

The comment above `canPush` already says the two are mirrors of one another;
they must change together, and this is the change.

- [ ] **Step 6: Run the tests to verify they pass**

```bash
fvm flutter test test/data/entity_codec_test.dart \
                 test/data/sync_seeder_test.dart \
                 test/state/push_capabilities_test.dart
```
Expected: PASS.

- [ ] **Step 7: Run the whole suite and the analyzer**

```bash
fvm flutter analyze
fvm flutter test
sh tool/format.sh
```
Expected: analyzer clean, suite green, and no `UnimplementedError` left in
`entity_codec.dart` (`grep -n "Task 3" lib/data/sync/entity_codec.dart` returns
nothing).

- [ ] **Step 8: Commit**

```bash
git add lib/data/sync/entity_codec.dart lib/data/sync/sync_seeder.dart \
        lib/models/member_capabilities.dart firestore.rules \
        test/data/entity_codec_test.dart test/state/push_capabilities_test.dart
git commit -m "feat(sync): replicate groups under the people capability"
```

---

### Task 4: Providers and the grouping logic

Pure, testable functions plus the Riverpod surface the UI reads. The warnings
are advisory: the source permits a ministerial servant as group servant where
elders are few, so the app says so and never blocks.

**Files:**
- Modify: `lib/state/groups_provider.dart`
- Test: `test/state/groups_provider_test.dart`

**Interfaces:**
- Consumes: `groupsRepositoryProvider` (Task 2), `peopleProvider` and
  `peopleRepositoryProvider` (`lib/state/people_provider.dart`).
- Produces:
  - `groupsStreamProvider` (`StreamProvider<List<Group>>`),
    `groupsProvider` (`Provider<List<Group>>`),
    `groupsLoadingProvider` (`Provider<bool>`)
  - `typedef GroupWithMembers = ({Group group, List<Person> members,
    Person? overseer, Person? assistant});`
  - `List<GroupWithMembers> buildGroupsWithMembers(List<Group> groups,
    List<Person> people)`
  - `List<Person> ungroupedPeople(List<Person> people)`
  - `enum GroupWarning { noOverseer, overseerNotElder, severalOverseers }`
  - `List<GroupWarning> groupWarnings(GroupWithMembers g)`
  - `groupsWithMembersProvider` (`Provider<List<GroupWithMembers>>`)
  - `groupActionsProvider` (`Provider<GroupActions>`) with
    `Future<void> create(String name)`, `Future<void> rename(Group g, String
    name)`, `Future<void> delete(Group g)`, `Future<void> reorder(List<Group>
    ordered)`, `Future<void> place(String personId, {String? groupId, GroupRole
    role = GroupRole.member})`

- [ ] **Step 1: Write the failing test**

Create `test/state/groups_provider_test.dart`:

```dart
// Pure grouping and the advisory warnings. No database: these are the
// functions the screen and the picker both read through.

import 'package:flutter_test/flutter_test.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/groups_provider.dart';

void main() {
  Group group(String id, String name, int sortIndex) => Group(
    id: id,
    congregationId: 'c1',
    name: name,
    sortIndex: sortIndex,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  Person person(
    String id,
    String name, {
    String? groupId,
    GroupRole role = GroupRole.member,
    Role privilege = Role.publisher,
    int sortIndex = 0,
  }) => Person(
    id: id,
    congregationId: 'c1',
    firstName: '',
    lastName: '',
    displayName: name,
    gender: Gender.male,
    privilege: privilege,
    qualifications: const [],
    originCongregation: '',
    active: true,
    notes: '',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    groupId: groupId,
    groupRole: role,
    groupSortIndex: sortIndex,
  );

  test('members follow the group order, overseer and assistant surface', () {
    final result = buildGroupsWithMembers(
      [group('g2', 'Grupo 2', 1), group('g1', 'Grupo 1', 0)],
      [
        person('p3', 'Hugo I.', groupId: 'g1', sortIndex: 2),
        person('p1', 'Fabián G.',
            groupId: 'g1', role: GroupRole.overseer,
            privilege: Role.elder, sortIndex: 0),
        person('p2', 'Bruno C.',
            groupId: 'g1', role: GroupRole.assistant, sortIndex: 1),
        person('p4', 'Ana L.'),
      ],
    );

    expect(result.map((g) => g.group.name), ['Grupo 1', 'Grupo 2']);
    expect(result.first.members.map((p) => p.displayName),
        ['Fabián G.', 'Bruno C.', 'Hugo I.']);
    expect(result.first.overseer?.id, 'p1');
    expect(result.first.assistant?.id, 'p2');
    expect(result.last.members, isEmpty);
  });

  test('people with no group are listed apart', () {
    final people = [
      person('p1', 'Hugo I.', groupId: 'g1'),
      person('p2', 'Ana L.'),
    ];
    expect(ungroupedPeople(people).map((p) => p.id), ['p2']);
  });

  test('warnings are advisory and name each problem', () {
    final noOverseer = buildGroupsWithMembers(
      [group('g1', 'Grupo 1', 0)],
      [person('p1', 'Hugo I.', groupId: 'g1')],
    ).single;
    expect(groupWarnings(noOverseer), [GroupWarning.noOverseer]);

    final servantOverseer = buildGroupsWithMembers(
      [group('g1', 'Grupo 1', 0)],
      [
        person('p1', 'Bruno C.',
            groupId: 'g1', role: GroupRole.overseer,
            privilege: Role.ministerialServant),
      ],
    ).single;
    expect(groupWarnings(servantOverseer), [GroupWarning.overseerNotElder]);

    final twoOverseers = buildGroupsWithMembers(
      [group('g1', 'Grupo 1', 0)],
      [
        person('p1', 'Fabián G.',
            groupId: 'g1', role: GroupRole.overseer, privilege: Role.elder),
        person('p2', 'Rubén R.',
            groupId: 'g1', role: GroupRole.overseer,
            privilege: Role.elder, sortIndex: 1),
      ],
    ).single;
    expect(groupWarnings(twoOverseers), [GroupWarning.severalOverseers]);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `fvm flutter test test/state/groups_provider_test.dart`
Expected: FAIL — `buildGroupsWithMembers` is not defined.

- [ ] **Step 3: Implement the providers and the pure logic**

Append to `lib/state/groups_provider.dart` (and add the imports
`import '../models/group.dart';`, `import '../models/person.dart';`,
`import 'people_provider.dart';`):

```dart
/// Reactive group list straight from drift.
final groupsStreamProvider = StreamProvider<List<Group>>(
  (ref) => ref.watch(groupsRepositoryProvider).watchAll(),
);

/// Synchronous view (empty during the first frame), same policy as
/// [peopleProvider] so the picker and the filters read it directly.
final groupsProvider = Provider<List<Group>>(
  (ref) => ref.watch(groupsStreamProvider).asData?.value ?? const [],
);

final groupsLoadingProvider = Provider<bool>(
  (ref) => ref.watch(groupsStreamProvider).isLoading,
);

typedef GroupWithMembers = ({
  Group group,
  List<Person> members,
  Person? overseer,
  Person? assistant,
});

/// Groups in their own order, each with its members in theirs. Members are
/// matched in Dart rather than SQL: the directory is small, and every
/// consumer already holds the full people list.
List<GroupWithMembers> buildGroupsWithMembers(
  List<Group> groups,
  List<Person> people,
) {
  final byGroup = <String, List<Person>>{};
  for (final p in people) {
    final id = p.groupId;
    if (id != null) (byGroup[id] ??= []).add(p);
  }
  final ordered = [...groups]..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
  return [
    for (final g in ordered)
      () {
        final members = (byGroup[g.id] ?? const <Person>[]).toList()
          ..sort((a, b) {
            final byIndex = a.groupSortIndex.compareTo(b.groupSortIndex);
            return byIndex != 0
                ? byIndex
                : normalizeName(a.displayName)
                      .compareTo(normalizeName(b.displayName));
          });
        return (
          group: g,
          members: members,
          overseer: members
              .where((p) => p.groupRole == GroupRole.overseer)
              .firstOrNull,
          assistant: members
              .where((p) => p.groupRole == GroupRole.assistant)
              .firstOrNull,
        );
      }(),
  ];
}

/// People not placed in a group yet, by normalized display name.
List<Person> ungroupedPeople(List<Person> people) {
  return [
    for (final p in people)
      if (p.groupId == null) p,
  ]..sort(
    (a, b) =>
        normalizeName(a.displayName).compareTo(normalizeName(b.displayName)),
  );
}

/// Advisory only. The arrangement is one overseer per group and he is an
/// elder, but a ministerial servant may serve as group servant where elders
/// are few — so the app says so and never blocks the edit.
enum GroupWarning { noOverseer, overseerNotElder, severalOverseers }

List<GroupWarning> groupWarnings(GroupWithMembers g) {
  final overseers =
      g.members.where((p) => p.groupRole == GroupRole.overseer).toList();
  return [
    if (overseers.isEmpty && g.members.isNotEmpty) GroupWarning.noOverseer,
    if (overseers.length == 1 && overseers.single.privilege != Role.elder)
      GroupWarning.overseerNotElder,
    if (overseers.length > 1) GroupWarning.severalOverseers,
  ];
}

final groupsWithMembersProvider = Provider<List<GroupWithMembers>>(
  (ref) =>
      buildGroupsWithMembers(ref.watch(groupsProvider), ref.watch(peopleProvider)),
);

final groupActionsProvider = Provider<GroupActions>(GroupActions.new);

/// Writes to the groups through the repositories. Placing a person is a
/// PEOPLE write, because membership is a column on the person.
class GroupActions {
  GroupActions(this._ref);

  final Ref _ref;

  Future<void> create(String name) =>
      _ref.read(groupsRepositoryProvider).create(name);

  Future<void> rename(Group g, String name) =>
      _ref.read(groupsRepositoryProvider).save(g.copyWith(name: name.trim()));

  /// Soft-deletes the group and clears the people that pointed at it, so no
  /// person is left holding a tombstoned FK.
  Future<void> delete(Group g) async {
    final people = _ref.read(peopleRepositoryProvider);
    for (final p in _ref.read(peopleProvider)) {
      if (p.groupId == g.id) await people.setGroup(p.id, groupId: null);
    }
    await _ref.read(groupsRepositoryProvider).delete(g.id);
  }

  Future<void> reorder(List<Group> ordered) async {
    final repo = _ref.read(groupsRepositoryProvider);
    for (var i = 0; i < ordered.length; i++) {
      if (ordered[i].sortIndex != i) {
        await repo.save(ordered[i].copyWith(sortIndex: i));
      }
    }
  }

  Future<void> place(
    String personId, {
    String? groupId,
    GroupRole role = GroupRole.member,
  }) => _ref
      .read(peopleRepositoryProvider)
      .setGroup(personId, groupId: groupId, role: role);
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `fvm flutter test test/state/groups_provider_test.dart`
Expected: PASS.

- [ ] **Step 5: Run the whole suite and the analyzer**

```bash
fvm flutter analyze
fvm flutter test
sh tool/format.sh
```
Expected: analyzer clean, suite green.

- [ ] **Step 6: Commit**

```bash
git add lib/state/groups_provider.dart test/state/groups_provider_test.dart
git commit -m "feat(sync): derive groups with members and their warnings"
```

---

### Task 5: The groups screen

The management surface: create, rename, reorder and delete groups; place people
in them and name the overseer and his assistant. Lives beside the participants
screen in the shell.

**Files:**
- Create: `lib/ui/groups/groups_view.dart`
- Create: `lib/ui/groups/group_card.dart`
- Modify: `lib/i18n/es.i18n.json`, `lib/i18n/en.i18n.json`
- Modify: `lib/ui/dev/gallery.dart` (add `GroupCard` to `galleryStructure()`)
- Modify: `lib/ui/shell/` — add the route/destination beside Participants,
  following exactly how `nav.participants` is wired today
- Test: `test/ui/groups_view_test.dart`

**Interfaces:**
- Consumes: `groupsWithMembersProvider`, `ungroupedPeople`, `groupWarnings`,
  `groupActionsProvider`, `groupsLoadingProvider` (Task 4).
- Produces: `class GroupsView extends ConsumerStatefulWidget` (const
  constructor) and `class GroupCard extends StatelessWidget` taking
  `({required GroupWithMembers data, required List<GroupWarning> warnings,
  VoidCallback? onRename, VoidCallback? onDelete})`.

- [ ] **Step 1: Add the strings**

Extend the `groups` object Task 1 created in `lib/i18n/es.i18n.json` — its
three `role*` keys stay as they are — and add `"groups": "Grupos"` to the
existing `nav` object:

```json
  "groups": {
    "title": "Grupos de servicio",
    "subtitle": "Cómo está organizada la congregación para predicar",
    "add": "Añadir grupo",
    "defaultName": "Grupo {n}",
    "rename": "Cambiar el nombre",
    "delete": "Eliminar grupo",
    "deleteConfirm": "Se eliminará {name}. Los {n} publicadores del grupo quedan sin grupo; no se borra a nadie del directorio.",
    "members": "{n} publicadores",
    "membersOne": "1 publicador",
    "ungrouped": "Sin grupo",
    "ungroupedDesc": "Publicadores que todavía no están en ningún grupo.",
    "place": "Poner en un grupo",
    "emptyNoData": "Aún no hay grupos.\nAñade el primero con \"Añadir grupo\".",
    "emptyGroup": "Este grupo todavía no tiene publicadores.",
    "warnNoOverseer": "Sin superintendente asignado.",
    "warnOverseerNotElder": "El superintendente no es anciano. Es posible donde faltan ancianos, pero conviene revisarlo.",
    "warnSeveralOverseers": "Hay más de un superintendente en el grupo."
  },
```

Add the same keys to `lib/i18n/en.i18n.json` with English values ("Field
service groups", "How the congregation is organised for the ministry",
"Add group", "Group {n}", "Rename", "Delete group", "{name} will be deleted.
Its {n} publishers are left with no group; nobody is removed from the
directory.", "{n} publishers", "1 publisher", "No group", "Publishers not in a
group yet.", "Place in a group", "No groups yet.\nAdd the first one with
\"Add group\".", "This group has no publishers yet.", "No overseer assigned.",
"The overseer is not an elder. That is possible where elders are few, but it
is worth checking.", "There is more than one overseer in this group.").

Regenerate:

```bash
fvm dart run slang
```

- [ ] **Step 2: Write the failing widget test**

Create `test/ui/groups_view_test.dart`:

```dart
// The groups screen: the empty state, a populated group with its roles, and
// the ungrouped bucket. Rendering only — the writes are covered in
// test/drift/groups_repository_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';
import 'package:agora/ui/groups/groups_view.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';

void main() {
  Person person(String id, String name,
          {String? groupId, GroupRole role = GroupRole.member}) =>
      Person(
        id: id,
        congregationId: 'c1',
        firstName: '',
        lastName: '',
        displayName: name,
        gender: Gender.male,
        privilege: Role.elder,
        qualifications: const [],
        originCongregation: '',
        active: true,
        notes: '',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
        groupId: groupId,
        groupRole: role,
      );

  Future<void> pump(
    WidgetTester tester, {
    required List<Group> groups,
    required List<Person> people,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // TranslationProvider OUTSIDE ProviderScope, exactly as main.dart and
    // test/ui/participants_view_test.dart do it: slang_flutter needs it in
    // the tree for context.t to resolve.
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            groupsProvider.overrideWithValue(groups),
            peopleProvider.overrideWithValue(people),
            groupsLoadingProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: buildAppTheme(pizarra.light, Brightness.light),
            home: const Scaffold(body: SafeArea(child: GroupsView())),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('empty directory shows the empty state', (tester) async {
    await pump(tester, groups: const [], people: const []);
    expect(find.text('Aún no hay grupos.\nAñade el primero con "Añadir grupo".'),
        findsOneWidget);
  });

  testWidgets('a group lists its members and marks the overseer',
      (tester) async {
    await pump(
      tester,
      groups: [
        Group(
          id: 'g1',
          congregationId: 'c1',
          name: 'Grupo 1',
          sortIndex: 0,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ],
      people: [
        person('p1', 'Fabián G.', groupId: 'g1', role: GroupRole.overseer),
        person('p2', 'Hugo I.', groupId: 'g1'),
        person('p3', 'Ana L.'),
      ],
    );

    expect(find.text('Grupo 1'), findsOneWidget);
    expect(find.text('Fabián G.'), findsOneWidget);
    expect(find.text('Superintendente'), findsOneWidget);
    expect(find.text('Sin grupo'), findsOneWidget);
    expect(find.text('Ana L.'), findsOneWidget);
  });
}
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `fvm flutter test test/ui/groups_view_test.dart`
Expected: FAIL — `lib/ui/groups/groups_view.dart` does not exist.

- [ ] **Step 4: Build the screen**

Write `lib/ui/groups/group_card.dart` and `lib/ui/groups/groups_view.dart`.
Follow `lib/ui/participants/participants_view.dart` for structure — the top
bar, the sliver layout, `Skeletonizer` while
`ref.watch(groupsLoadingProvider)`, and the `EmptyState` widget for the empty
case.

Non-negotiable rules while writing them:

- Read strings via `context.t.groups.*`. **Never** the global `t` —
  `test/i18n_guard_test.dart` fails the build.
- Colours only from `context.tokens.<role>`; spacing only from
  `lib/ui/theme/dimens.dart`.
- Warnings render as text beside an icon, never colour alone
  (`docs/ACCESSIBILITY.md`).
- `GroupCard` takes plain data and callbacks, no `ref` — that is what lets the
  gallery render it.

Order on screen: the groups in `sortIndex` order, each with its members
(overseer first, then assistant, then the rest), and the "Sin grupo" bucket
last.

- [ ] **Step 5: Add the card to the gallery**

In `lib/ui/dev/gallery.dart`, add a section to `galleryStructure()` rendering
`GroupCard` with fixed fixture data — one healthy group, and one carrying
`GroupWarning.noOverseer`. The gallery and the goldens are composed from this
one file, so this is also what puts the card under golden coverage.

- [ ] **Step 6: Wire the route**

Add the destination to the shell beside Participants, using
`context.t.nav.groups` as its label. Follow the existing wiring exactly; do not
invent a new navigation mechanism.

- [ ] **Step 7: Run the tests**

```bash
fvm flutter test test/ui/groups_view_test.dart
fvm flutter test test/ui/shell_nav_test.dart test/i18n_guard_test.dart
```
Expected: PASS. If `shell_nav_test.dart` asserts a destination count, update it
to include the new one.

- [ ] **Step 8: Update the goldens and LOOK at the diff**

```bash
fvm flutter test --update-goldens test/ui/golden
git diff --stat test/ui/golden
```
Then open the changed PNGs. An updated golden is a claim that the new
appearance is the intended one — only the catalogue images should move, and
only by the new section. If anything else moved, stop and find out why.

- [ ] **Step 9: Run the whole suite and the analyzer**

```bash
fvm flutter analyze
fvm flutter test
sh tool/format.sh
```
Expected: analyzer clean, suite green.

- [ ] **Step 10: Commit**

```bash
git add lib/ui/groups/ lib/ui/dev/gallery.dart lib/ui/shell/ \
        lib/i18n/es.i18n.json lib/i18n/en.i18n.json lib/i18n/strings*.g.dart \
        test/ui/groups_view_test.dart test/ui/golden/
git commit -m "feat(ui): add the field service groups screen"
```

---

### Task 6: Group on the participant modal and the participants filter

Placing a person happens where the person is edited, and the directory gains a
group filter beside the privilege chips.

**Files:**
- Modify: `lib/ui/participants/participant_modal.dart`
- Modify: `lib/ui/participants/participants_view.dart`
- Modify: `lib/state/people_provider.dart` (`filterPeople` gains `groupId`)
- Modify: `lib/i18n/es.i18n.json`, `lib/i18n/en.i18n.json`
- Test: `test/state/people_filter_group_test.dart`,
  `test/ui/participants_view_test.dart`

**Interfaces:**
- Consumes: `groupsProvider`, `groupActionsProvider` (Task 4).
- Produces: `filterPeople(..., String? groupId)` — a `null` value means "do not
  filter"; the empty string `''` means "no group", so the filter can select the
  ungrouped.

- [ ] **Step 1: Write the failing filter test**

Create `test/state/people_filter_group_test.dart`:

```dart
// filterPeople's group axis: null does not filter, '' selects the ungrouped.

import 'package:flutter_test/flutter_test.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/people_provider.dart';

void main() {
  Person person(String id, String name, {String? groupId}) => Person(
    id: id,
    congregationId: 'c1',
    firstName: '',
    lastName: '',
    displayName: name,
    gender: Gender.male,
    privilege: Role.publisher,
    qualifications: const [],
    originCongregation: '',
    active: true,
    notes: '',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    groupId: groupId,
  );

  final people = [
    person('p1', 'Hugo I.', groupId: 'g1'),
    person('p2', 'Ana L.'),
    person('p3', 'Bruno C.', groupId: 'g2'),
  ];

  test('a null groupId does not filter', () {
    expect(filterPeople(people).map((p) => p.id), ['p1', 'p2', 'p3']);
  });

  test('a group id keeps only that group', () {
    expect(filterPeople(people, groupId: 'g1').map((p) => p.id), ['p1']);
  });

  test('the empty string selects the ungrouped', () {
    expect(filterPeople(people, groupId: '').map((p) => p.id), ['p2']);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `fvm flutter test test/state/people_filter_group_test.dart`
Expected: FAIL — `filterPeople` has no `groupId` parameter.

- [ ] **Step 3: Extend the filter**

In `lib/state/people_provider.dart`, add the parameter and the clause. The
sentinel needs a comment, because an empty string meaning "no group" is not
self-evident:

```dart
List<Person> filterPeople(
  List<Person> all, {
  String query = '',
  Role? privilege,
  String? originCongregation,
  /// null = every group; '' = the ungrouped; otherwise that group's id.
  String? groupId,
  bool includeInactive = false,
}) {
```

and inside the comprehension's condition, beside the other clauses:

```dart
          (groupId == null || (p.groupId ?? '') == groupId) &&
```

- [ ] **Step 4: Run the filter test to verify it passes**

Run: `fvm flutter test test/state/people_filter_group_test.dart`
Expected: PASS.

- [ ] **Step 5: Add the strings**

Add to the existing `participantModal` object in both locale files:

```json
    "group": "Grupo de servicio",
    "groupNone": "Sin grupo",
    "groupRole": "En el grupo es",
```

and to the existing `participants` object:

```json
    "filterGroup": "Grupo",
    "filterUngrouped": "Sin grupo"
```

English: "Field service group", "No group", "In the group he is", "Group",
"No group". Then `fvm dart run slang`.

- [ ] **Step 6: Wire the modal and the filter chips**

In `participant_modal.dart`, add a group dropdown fed by
`ref.watch(groupsProvider)` with "Sin grupo" as the null option, plus a
`GroupRole` segmented control that is disabled while no group is chosen —
`groupRole` is meaningless without a `groupId`. Save through
`ref.read(groupActionsProvider).place(person.id, groupId: …, role: …)`.

In `participants_view.dart`, add a group `FilterPill` row beside the existing
privilege pills, holding `String? _group` in the state and passing it to
`filterPeople`. Follow the existing pill code exactly, including its semantics
labels.

- [ ] **Step 7: Extend the widget test**

Add a case to `test/ui/participants_view_test.dart` that overrides
`groupsProvider` with one group, taps its filter pill, and asserts that only
that group's people remain. Match the file's existing pump helper.

- [ ] **Step 8: Run the tests, the analyzer and the goldens**

```bash
fvm flutter test test/ui/participants_view_test.dart test/i18n_guard_test.dart
fvm flutter analyze
fvm flutter test
sh tool/format.sh
```
Expected: analyzer clean, suite green. If a golden covering the participants
screen or the modal moves, regenerate with
`fvm flutter test --update-goldens test/ui/golden` and inspect the diff before
accepting it.

- [ ] **Step 9: Commit**

```bash
git add lib/ui/participants/ lib/state/people_provider.dart \
        lib/i18n/es.i18n.json lib/i18n/en.i18n.json lib/i18n/strings*.g.dart \
        test/state/people_filter_group_test.dart \
        test/ui/participants_view_test.dart test/ui/golden/
git commit -m "feat(ui): place people in a group and filter by it"
```

---

### Task 7: Group sections in the picker

The payoff: assigning a part shows people under their own group, which is how
the congregation already thinks about them.

**Files:**
- Modify: `lib/ui/picker/person_picker_panel.dart`
- Modify: `lib/state/groups_provider.dart` (add `activePeopleByGroupProvider`)
- Modify: `lib/i18n/es.i18n.json`, `lib/i18n/en.i18n.json`
- Test: `test/ui/person_picker_test.dart`

**Interfaces:**
- Consumes: `activePeopleProvider`, `groupsProvider`,
  `buildGroupsWithMembers`, `ungroupedPeople`.
- Produces: `activePeopleByGroupProvider`
  (`Provider<List<({String label, List<Person> people})>>`) — group name for a
  group's active members, the "Sin grupo" label for the rest. Groups with no
  active member are omitted.

- [ ] **Step 1: Write the failing test**

Add to `test/ui/person_picker_test.dart`, matching the file's existing pump
helper and provider overrides:

```dart
  testWidgets('the list is sectioned by field service group', (tester) async {
    await pumpPicker(
      tester,
      groups: [
        Group(
          id: 'g1',
          congregationId: 'c1',
          name: 'Grupo 1',
          sortIndex: 0,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ],
      people: [
        picked('p1', 'Fabián G.', groupId: 'g1'),
        picked('p2', 'Ana L.'),
      ],
    );

    expect(find.text('Grupo 1'), findsOneWidget);
    expect(find.text('Sin grupo'), findsOneWidget);
    expect(find.text('Fabián G.'), findsOneWidget);
    expect(find.text('Ana L.'), findsOneWidget);
  });
```

Extend that file's `pumpPicker` helper and its person factory with the
`groups` and `groupId` parameters this needs; both default to empty/null so no
existing test in the file changes.

- [ ] **Step 2: Run the test to verify it fails**

Run: `fvm flutter test test/ui/person_picker_test.dart`
Expected: FAIL — no group headings are rendered.

- [ ] **Step 3: Add the sectioning provider**

It goes in `lib/state/groups_provider.dart`, which already imports
`people_provider.dart`. Putting it the other way round would make the two
files import each other; Dart tolerates that, but there is no reason to.

```dart
typedef PeopleSection = ({String label, List<Person> people});

/// Active people sectioned by field service group, in the congregation's own
/// group order, with the ungrouped last. Empty sections are dropped: a group
/// whose members are all inactive is noise in the picker. The "no group"
/// label is left to the caller — it is UI copy, and this file has no
/// [Translations].
final activePeopleByGroupProvider = Provider<List<PeopleSection>>((ref) {
  final active = ref.watch(activePeopleProvider);
  final sections = <PeopleSection>[
    for (final g in buildGroupsWithMembers(ref.watch(groupsProvider), active))
      if (g.members.isNotEmpty) (label: g.group.name, people: g.members),
  ];
  final loose = ungroupedPeople(active);
  return [
    ...sections,
    if (loose.isNotEmpty) (label: '', people: loose),
  ];
});
```

The empty `label` marks the ungrouped section; the widget renders
`context.t.groups.ungrouped` for it. Say so in the doc comment above, because
an empty string as a sentinel is not self-evident.

- [ ] **Step 4: Render the sections**

In `lib/ui/picker/person_picker_panel.dart`, replace the flat "Todos" list with
the sections from `activePeopleByGroupProvider`, keeping the "Recientes" block
above them untouched. A section heading reuses the picker's existing heading
style; do not introduce a new one.

Search must keep working across sections: filter each section's people by the
existing normalized query and drop sections that empty out. The "Sin resultados
para …" state stays as it is when every section empties.

- [ ] **Step 5: Run the tests to verify they pass**

```bash
fvm flutter test test/ui/person_picker_test.dart test/i18n_guard_test.dart
```
Expected: PASS, including every pre-existing test in that file.

- [ ] **Step 6: Run the whole suite, the analyzer and the goldens**

```bash
fvm flutter analyze
fvm flutter test
fvm flutter test --update-goldens test/ui/golden
git diff --stat test/ui/golden
sh tool/format.sh
```
Expected: analyzer clean, suite green. Inspect any moved golden before
accepting it.

- [ ] **Step 7: Run the screen-reader pass**

Follow `docs/A11Y_MANUAL_PASS.md` for the groups screen, the participant modal
and the picker, and fill in the form it defines. Group headings must be
announced as headings, and the warnings must be reachable as text.

- [ ] **Step 8: Commit**

```bash
git add lib/ui/picker/person_picker_panel.dart lib/state/groups_provider.dart \
        lib/i18n/es.i18n.json lib/i18n/en.i18n.json lib/i18n/strings*.g.dart \
        test/ui/person_picker_test.dart test/ui/golden/ \
        docs/A11Y_MANUAL_PASS.md
git commit -m "feat(ui): section the picker by field service group"
```

---

## Phase exit criteria

Phase 0 is done — and phase 1 may open — only when all of these hold:

- [ ] `fvm flutter analyze` is clean
- [ ] `fvm flutter test` is green
- [ ] Every golden that moved has been opened and accepted deliberately
- [ ] The screen-reader pass in `docs/A11Y_MANUAL_PASS.md` has been run for the
      groups screen, the participant modal and the picker, and its form filled
- [ ] A real congregation's groups have been entered and the picker has been
      used from them for one meeting's worth of assignments
- [ ] `graphify update .` has been run so the knowledge graph knows the new
      files
