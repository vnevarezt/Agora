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

    // + a default congregation, auto-created by ensureDefault() and
    // enqueued under its own entity kind (see outbox_test.dart).
    final outbox = await db.select(db.outbox).get();
    final groupEntries = outbox.where(
      (e) => e.entityId == first.id || e.entityId == second.id,
    );
    expect(groupEntries.map((e) => e.entity), everyElement('group'));
    expect(outbox.map((e) => e.entityId), containsAll([first.id, second.id]));
  });

  test('delete is a tombstone, not a row removal', () async {
    final repo = container.read(groupsRepositoryProvider);
    final g = await repo.create('Grupo 1');

    await repo.delete(g.id);

    expect(await repo.all(), isEmpty);
    expect(await db.select(db.groups).get(), hasLength(1));
  });

  test('delete clears the members, so nobody holds a tombstoned group '
      'id', () async {
    final people = container.read(peopleRepositoryProvider);
    final groups = container.read(groupsRepositoryProvider);
    await people.save(person('p1', 'Hugo I.'));
    await people.save(person('p2', 'Ana L.'));
    final g = await groups.create('Grupo 1');
    final other = await groups.create('Grupo 2');
    await people.setGroup('p1', groupId: g.id, role: GroupRole.overseer);
    await people.setGroup('p2', groupId: other.id);

    Future<int> queuedForP1() async => (await db.select(db.outbox).get())
        .where((e) => e.entityId == 'p1')
        .length;
    final before = await queuedForP1();

    await groups.delete(g.id);

    final stored = {for (final p in await people.all()) p.id: p};
    expect(stored['p1']!.groupId, isNull);
    expect(stored['p1']!.groupRole, GroupRole.member);
    // Only the deleted group's members move.
    expect(stored['p2']!.groupId, other.id);
    // The clearing write is enqueued too, or the peer keeps the dangling id.
    expect(await queuedForP1(), before + 1);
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
