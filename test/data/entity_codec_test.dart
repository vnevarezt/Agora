// The wire format for programs gained weekStart and contentLang in v6. Both
// are nullable and read by name, so devices on either side of the upgrade keep
// syncing with each other — which is the only reason `v` did not have to move.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/data/db/app_database.dart';
import 'package:agora/data/sync/entity_codec.dart';
import 'package:agora/data/sync/sync_scribe.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/position.dart';

void main() {
  late AppDatabase db;
  late EntityCodec codec;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    codec = EntityCodec(db);
  });
  tearDown(() => db.close());

  /// The rows a program hangs off, so the FKs hold.
  Future<void> seedProject() async {
    final now = DateTime.utc(2026, 1, 10);
    await db
        .into(db.congregations)
        .insert(
          CongregationsCompanion.insert(
            id: 'c1',
            name: 'Norte',
            color: 1,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.projects)
        .insert(
          ProjectsCompanion.insert(
            id: 'pr1',
            congregationId: 'c1',
            name: 'Julio',
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Map<String, dynamic> v5Payload() => {
    'v': 1,
    'projectId': 'pr1',
    'programTypeId': 'mwb-s140',
    'weekType': 'normal',
    'date': '7-13 DE JULIO',
    'sortIndex': 0,
    'label': '',
    'contentJson': null,
    'titleOverridesJson': '{}',
    'startTime': null,
    'durationMinutes': null,
    'auxRoom': null,
    'createdAt': '2026-01-10T10:00:00.000Z',
    'updatedAt': '2026-01-10T10:00:00.000Z',
    'deletedAt': null,
  };

  test('a payload from a peer that predates v6 applies cleanly', () async {
    await seedProject();

    await codec.apply(SyncEntity.program, 'pg1', v5Payload(), 'hlc1');

    final row = await db.select(db.programs).getSingle();
    expect(row.date, '7-13 DE JULIO');
    expect(row.weekStart, isNull);
    expect(row.contentLang, isNull);
  });

  test('the new fields round-trip', () async {
    await seedProject();
    await codec.apply(SyncEntity.program, 'pg1', {
      ...v5Payload(),
      'weekStart': '2026-07-06',
      'contentLang': 'E',
      'contentJson': '{"date":"JULY 6-12","weekStart":"2026-07-06"}',
    }, 'hlc1');

    final encoded = await codec.encode(SyncEntity.program, 'pg1');
    expect(encoded!['weekStart'], '2026-07-06');
    expect(encoded['contentLang'], 'E');
  });

  test('a payload from a peer that predates v8 applies cleanly', () async {
    await seedProject();

    // No periodStart, no periodEnd, no revision. The first two are nullable
    // and arrive null; revision is NOT nullable, so a missing one has to read
    // as the column's default rather than throwing on the cast — one bad cast
    // rejects the doc, and one rejected doc fails the whole batch.
    await codec.apply(SyncEntity.program, 'pg1', {
      ...v5Payload(),
      'weekStart': '2026-07-06',
    }, 'hlc1');

    final row = await db.select(db.programs).getSingle();
    expect(row.periodStart, isNull);
    expect(row.periodEnd, isNull);
    expect(row.revision, 0);
  });

  test('the period and the revision round-trip', () async {
    await seedProject();
    await codec.apply(SyncEntity.program, 'pg1', {
      ...v5Payload(),
      'weekStart': '2026-07-06',
      'periodStart': '2026-07-06',
      'periodEnd': '2026-07-12',
      'revision': 2,
    }, 'hlc1');

    final encoded = await codec.encode(SyncEntity.program, 'pg1');
    expect(encoded!['periodStart'], '2026-07-06');
    expect(encoded['periodEnd'], '2026-07-12');
    expect(encoded['revision'], 2);
  });

  test('a v6 payload keeps every field a v5 reader looks for', () async {
    await seedProject();
    await codec.apply(SyncEntity.program, 'pg1', v5Payload(), 'hlc1');

    final encoded = await codec.encode(SyncEntity.program, 'pg1');

    // A peer still on v5 reads by name and ignores what it does not know, so
    // the guarantee that matters is that nothing it needs went missing.
    expect(encoded!.keys, containsAll(v5Payload().keys));
  });

  test('a person payload from a peer that predates the groups applies '
      'cleanly', () async {
    await db
        .into(db.congregations)
        .insert(
          CongregationsCompanion.insert(
            id: 'c1',
            name: 'Norte',
            color: 1,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

    // Exactly what a v6 device sends: no groupId, no groupRole, no
    // groupSortIndex. Decoding must read "never placed in a group" rather
    // than throw, or one peer left behind on v6 wedges every pull that
    // carries a person.
    await codec.apply(SyncEntity.person, 'p1', {
      'v': 1,
      'congregationId': 'c1',
      'firstName': 'Hugo',
      'lastName': 'I.',
      'displayName': 'Hugo I.',
      'gender': 'male',
      'privilege': 'publisher',
      'qualifications': <String>[],
      'originCongregation': '',
      'active': true,
      'notes': '',
      'createdAt': '2026-01-10T10:00:00.000Z',
      'updatedAt': '2026-01-10T10:00:00.000Z',
      'lastUsed': null,
      'deletedAt': null,
    }, 'hlc1');

    final row = await db.select(db.people).getSingle();
    expect(row.displayName, 'Hugo I.');
    expect(row.groupId, isNull);
    expect(row.groupRole, GroupRole.member);
    expect(row.groupSortIndex, 0);
  });

  // The field is synced today and has NEVER carried a value: every write
  // site passed `const []` until phase 2's catalogue screen. Nothing had
  // therefore exercised this path with data in it.
  test('the posts a person can hold cross the wire', () async {
    await db
        .into(db.congregations)
        .insert(
          CongregationsCompanion.insert(
            id: 'c1',
            name: 'Norte',
            color: 1,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
    await db
        .into(db.people)
        .insert(
          Person(
            id: 'p1',
            congregationId: 'c1',
            firstName: 'Ana',
            lastName: 'L.',
            displayName: 'Ana L.',
            gender: Gender.female,
            privilege: Role.publisher,
            qualifications: const ['chairman', 'student-assistant'],
            originCongregation: '',
            active: true,
            notes: '',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 2),
          ).toInsertable(),
        );

    final payload = await codec.encode(SyncEntity.person, 'p1');
    expect(payload!['qualifications'], ['chairman', 'student-assistant']);

    await db.delete(db.people).go();
    await codec.apply(SyncEntity.person, 'p1', payload, 'hlc-1');

    expect((await db.select(db.people).getSingle()).qualifications, [
      'chairman',
      'student-assistant',
    ]);
    expect(await codec.encode(SyncEntity.person, 'p1'), payload);
  });

  test('group round-trips through encode and apply', () async {
    await db
        .into(db.congregations)
        .insert(
          CongregationsCompanion.insert(
            id: 'c1',
            name: 'Norte',
            color: 1,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
    await db
        .into(db.groups)
        .insert(
          Group(
            id: 'g1',
            congregationId: 'c1',
            name: 'Grupo 1',
            sortIndex: 2,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 2),
          ).toInsertable(),
        );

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

  // Every field, and deliberately every field set AWAY from its column
  // default: a value the codec forgets to carry reads back as the default
  // and a round-trip that used defaults would pass anyway. This is how a
  // silently-dropped column was caught in phase 1.
  test('a position survives encode → apply with every field intact', () async {
    await seedProject();
    final original = Position(
      id: 'po1',
      congregationId: 'c1',
      programTypeId: 'mwb-s140',
      key: 'chairman',
      name: 'Presidente de la reunión',
      department: 'midweek-meeting',
      minPerMeeting: 2,
      maxPerMeeting: 3,
      appliesTo: PositionAppliesTo.weekend,
      requiresPrivilege: Role.ministerialServant,
      targetKind: SlotTarget.group,
      rotation: PositionRotation.repeat,
      active: false,
      sortIndex: 7,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    await db.into(db.positions).insert(original.toInsertable());

    final payload = await codec.encode(SyncEntity.position, 'po1');
    expect(payload, isNotNull);

    await db.delete(db.positions).go();
    await codec.apply(SyncEntity.position, 'po1', payload!, 'hlc-1');

    final restored = await db.select(db.positions).getSingle();
    expect(restored.congregationId, 'c1');
    expect(restored.programTypeId, 'mwb-s140');
    expect(restored.key, 'chairman');
    expect(restored.name, 'Presidente de la reunión');
    expect(restored.department, 'midweek-meeting');
    expect(restored.minPerMeeting, 2);
    expect(restored.maxPerMeeting, 3);
    expect(restored.appliesTo, PositionAppliesTo.weekend);
    expect(restored.requiresPrivilege, Role.ministerialServant);
    expect(restored.targetKind, SlotTarget.group);
    expect(restored.rotation, PositionRotation.repeat);
    expect(restored.active, isFalse);
    expect(restored.sortIndex, 7);
    expect(restored.createdAt, DateTime.utc(2026, 1, 1));
    expect(restored.updatedAt, DateTime.utc(2026, 1, 2));
    expect(restored.hlc, 'hlc-1');

    // Re-encoding the restored row must give the same wire map, or one of
    // the two directions is lossy in a way the row alone cannot show.
    expect(await codec.encode(SyncEntity.position, 'po1'), payload);
  });

  test('a position that nobody renamed keeps its null name', () async {
    await seedProject();
    await db
        .into(db.positions)
        .insert(
          Position(
            id: 'po1',
            congregationId: 'c1',
            programTypeId: 'mwb-s140',
            key: 'prayer',
            department: 'midweek-meeting',
            sortIndex: 0,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ).toInsertable(),
        );

    final payload = await codec.encode(SyncEntity.position, 'po1');
    await db.delete(db.positions).go();
    await codec.apply(SyncEntity.position, 'po1', payload!, 'hlc-1');

    // Null must cross the wire as null: a '' would look like a rename to
    // nothing and freeze the label out of the interface language.
    expect((await db.select(db.positions).getSingle()).name, isNull);
  });

  test('a position routes to its own scope and its program type', () async {
    await seedProject();
    await db
        .into(db.positions)
        .insert(
          Position(
            id: 'po1',
            congregationId: 'c1',
            programTypeId: 'mwb-s140',
            key: 'chairman',
            department: 'midweek-meeting',
            sortIndex: 0,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ).toInsertable(),
        );

    expect(await codec.congregationOf(SyncEntity.position, 'po1'), 'c1');
    // Not null: the push drops a doc whose type is unknown, and the rules
    // demand `programTypeId is string` for this kind.
    expect(await codec.programTypeOf(SyncEntity.position, 'po1'), 'mwb-s140');
    expect(await codec.scopeOf(SyncEntity.position, 'po1'), 'positions');
    expect(await codec.hlcOf(SyncEntity.position, 'po1'), isNull);
  });
}
