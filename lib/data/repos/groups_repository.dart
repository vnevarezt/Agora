import 'package:uuid/uuid.dart';

import '../../models/group.dart';
import '../db/app_database.dart';
import '../sync/sync_scribe.dart';
import 'congregations_repository.dart';
import 'people_repository.dart';

/// Domain API over the field service groups. THE write path: it stamps HLC
/// and enqueues the outbox in the same transaction as the row write, so
/// providers and UI must never talk to the DAO directly.
class GroupsRepository {
  GroupsRepository(this._db, this._congregations, this._people, this._scribe);

  final AppDatabase _db;
  final CongregationsRepository _congregations;
  final PeopleRepository _people;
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

  /// Soft-deletes the group and clears every person that pointed at it, so no
  /// person is left holding a tombstoned FK — one whose group the provider
  /// filters out disappears from the group filters and the picker sections
  /// (see `peopleOutsideGroups`).
  ///
  /// The cleanup lives here rather than above the repository because this
  /// file is THE write path, and that has to mean the safe one: a caller
  /// reaching for `delete` should not have to know the invariant. Both halves
  /// share one transaction, which the caller-side loop it replaces could not
  /// do — that one could stop between two people and leave exactly the state
  /// it was written to prevent.
  Future<void> delete(String id) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      for (final p in await _people.all()) {
        if (p.groupId == id) await _people.setGroup(p.id, groupId: null);
      }
      await _db.groupsDao.softDelete(id, DateTime.now().toUtc(), hlc: hlc);
      await _scribe.enqueue(SyncEntity.group, id, hlc);
    });
  }
}
