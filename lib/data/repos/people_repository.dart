import '../../domain/autofill/eligibility.dart';
import '../../models/group.dart';
import '../../models/person.dart';
import '../db/app_database.dart';
import '../sync/sync_scribe.dart';
import 'congregations_repository.dart';

/// Domain API over the person directory. THE write path for people: it
/// stamps HLC + outbox (docs/PHASE3_SYNC_SCAFFOLDING.md), so providers/UI
/// must never talk to the DAO directly.
class PeopleRepository {
  PeopleRepository(this._db, this._congregations, this._scribe);

  final AppDatabase _db;
  final CongregationsRepository _congregations;
  final SyncScribe _scribe;

  Stream<List<Person>> watchAll() => _db.peopleDao.watchAll();

  /// Everybody's time away, reactive.
  ///
  /// **Nothing in the app writes this table yet.** It is declared, migrated,
  /// indexed, synced and backed up, and its own doc comment has claimed since
  /// phase 2 that the picker excludes people absent on the program date — which
  /// never happened. The autofill engine is its first reader, so a period that
  /// arrives from a peer or from a restored backup now keeps somebody out of a
  /// meeting. A congregation still has no screen to record one.
  Stream<List<AbsencePeriod>> watchAbsences() =>
      (_db.select(
        _db.personAbsences,
      )..where((t) => t.deletedAt.isNull())).watch().map(
        (rows) => [
          for (final row in rows)
            AbsencePeriod(
              personId: row.personId,
              startDate: row.startDate,
              endDate: row.endDate,
            ),
        ],
      );

  Future<List<Person>> all() => _db.peopleDao.all();

  /// User edit: stamps `updatedAt` and resolves the congregation FK when
  /// the caller doesn't know it yet ('' = "my congregation").
  Future<void> save(Person p) async {
    final congregationId = p.congregationId.isEmpty
        ? await _congregations.ensureDefault()
        : p.congregationId;
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await _db.peopleDao.upsert(
        p.copyWith(
          congregationId: congregationId,
          updatedAt: DateTime.now().toUtc(),
          hlc: hlc,
        ),
      );
      await _scribe.enqueue(SyncEntity.person, p.id, hlc);
    });
  }

  /// Bookkeeping, NOT an edit: only `lastUsed` moves (see PeopleDao) and
  /// no outbox entry — it travels with the row's next real edit.
  Future<void> markUsed(String id) =>
      _db.peopleDao.markUsed(id, DateTime.now().toUtc());

  Future<void> setActive(String id, bool v) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await _db.peopleDao.setActive(id, v, DateTime.now().toUtc(), hlc: hlc);
      await _scribe.enqueue(SyncEntity.person, id, hlc);
    });
  }

  Future<void> delete(String id) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await _db.peopleDao.softDelete(id, DateTime.now().toUtc(), hlc: hlc);
      await _scribe.enqueue(SyncEntity.person, id, hlc);
    });
  }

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
}
