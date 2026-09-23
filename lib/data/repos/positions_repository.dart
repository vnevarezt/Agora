import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/program_type.dart';
import '../../models/position.dart';
import '../db/app_database.dart';
import '../sync/sync_scribe.dart';

/// Domain API over a congregation's position catalogue. THE write path: it
/// stamps HLC and enqueues the outbox in the same transaction as the row
/// write, so providers and UI must never touch the table directly.
class PositionsRepository {
  PositionsRepository(this._db, this._scribe);

  final AppDatabase _db;
  final SyncScribe _scribe;

  static const _uuid = Uuid();

  /// Alive posts of one congregation and program type, in catalogue order.
  /// Includes pruned ones: pruning is `active = false`, and the editor has to
  /// show what was pruned for it to be un-prunable.
  Future<List<Position>> byType(
    String congregationId,
    String programTypeId,
  ) async =>
      (await (_db.select(_db.positions)
                ..where(
                  (t) =>
                      t.congregationId.equals(congregationId) &
                      t.programTypeId.equals(programTypeId) &
                      t.deletedAt.isNull(),
                )
                ..orderBy([
                  (t) => OrderingTerm.asc(t.sortIndex),
                  // Ties resolved by key so the order is the same on every
                  // device, which a sorted-by-index-only list is not.
                  (t) => OrderingTerm.asc(t.key),
                ]))
              .get())
          .toList();

  Stream<List<Position>> watchByType(
    String congregationId,
    String programTypeId,
  ) =>
      (_db.select(_db.positions)
            ..where(
              (t) =>
                  t.congregationId.equals(congregationId) &
                  t.programTypeId.equals(programTypeId) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.sortIndex),
              (t) => OrderingTerm.asc(t.key),
            ]))
          .watch();

  /// Every alive post of one congregation, all program types.
  ///
  /// Ordered by type first so a congregation running several programs reads
  /// one catalogue per program rather than an interleaved list. Within a type
  /// the order is the catalogue's own, which is what [reorder] writes.
  Stream<List<Position>> watchAll(String congregationId) =>
      (_db.select(_db.positions)
            ..where(
              (t) =>
                  t.congregationId.equals(congregationId) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.programTypeId),
              (t) => OrderingTerm.asc(t.sortIndex),
              (t) => OrderingTerm.asc(t.key),
            ]))
          .watch();

  /// Every alive post of every congregation on this device.
  ///
  /// For the dashboard, which is already a whole-database view: sizing a
  /// month's rota needs the catalogue it is drawn from, and the cards span
  /// congregations.
  Stream<List<Position>> watchEvery() =>
      (_db.select(_db.positions)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.sortIndex),
              (t) => OrderingTerm.asc(t.key),
            ]))
          .watch();

  /// Writes [definition]'s preset into [congregationId]'s catalogue, once.
  ///
  /// **Idempotent, and that is the whole contract.** A congregation that
  /// pruned `video` away must not get it back on the next open, so a key this
  /// congregation already has for this type is skipped — including one it
  /// tombstoned, which is why the existence check ignores `deletedAt`. Only
  /// keys that have never existed here are inserted.
  ///
  /// Returns how many posts were created, which is zero on every call after
  /// the first.
  ///
  /// No translation is read here: the row's `name` stays null until the
  /// congregation renames the post, and the seed's label is resolved at
  /// display time against the interface language of the moment.
  Future<int> seed(
    String congregationId,
    ProgramTypeDefinition definition,
  ) async {
    final seeds = definition.catalogSeed;
    if (seeds.isEmpty) return 0;

    return _db.transaction(() async {
      // Tombstones included: a post the congregation deleted stays deleted.
      final known = {
        for (final r
            in await (_db.select(_db.positions)..where(
                  (p) =>
                      p.congregationId.equals(congregationId) &
                      p.programTypeId.equals(definition.id),
                ))
                .get())
          r.key,
      };

      final missing = [
        for (final s in seeds)
          if (!known.contains(s.key)) s,
      ];
      if (missing.isEmpty) return 0;

      final now = DateTime.now().toUtc();
      final hlc = await _scribe.nextHlc();
      for (final s in missing) {
        final id = _uuid.v4();
        await _db
            .into(_db.positions)
            .insert(
              Position(
                id: id,
                congregationId: congregationId,
                programTypeId: definition.id,
                key: s.key,
                department: s.department.key,
                minPerMeeting: s.minPerMeeting,
                maxPerMeeting: s.maxPerMeeting,
                appliesTo: s.appliesTo,
                requiresPrivilege: s.requiresPrivilege,
                targetKind: s.target,
                rotation: s.rotation,
                sortIndex: s.sortIndex,
                createdAt: now,
                updatedAt: now,
                hlc: hlc,
              ).toInsertable(),
            );
        await _scribe.enqueue(SyncEntity.position, id, hlc);
      }
      return missing.length;
    });
  }

  Future<void> save(Position p) async {
    final hlc = await _scribe.nextHlc();
    await _db.transaction(() async {
      await _db
          .into(_db.positions)
          .insertOnConflictUpdate(
            p
                .copyWith(updatedAt: DateTime.now().toUtc(), hlc: hlc)
                .toInsertable(),
          );
      await _scribe.enqueue(SyncEntity.position, p.id, hlc);
    });
  }

  /// Prunes or restores a post. Never a delete: the rows are synced and a
  /// printed sheet references them, so a post that stops being used must stay
  /// resolvable.
  Future<void> setActive(Position p, bool active) =>
      save(p.copyWith(active: active));

  /// Writes a whole ordering in one transaction, so a reorder cannot land
  /// half-applied and leave two posts claiming the same index.
  Future<void> reorder(List<Position> ordered) async {
    final hlc = await _scribe.nextHlc();
    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      for (var i = 0; i < ordered.length; i++) {
        final p = ordered[i];
        if (p.sortIndex == i) continue;
        await _db
            .into(_db.positions)
            .insertOnConflictUpdate(
              p.copyWith(sortIndex: i, updatedAt: now, hlc: hlc).toInsertable(),
            );
        await _scribe.enqueue(SyncEntity.position, p.id, hlc);
      }
    });
  }
}
