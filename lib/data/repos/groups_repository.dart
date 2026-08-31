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
