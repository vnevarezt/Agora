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
    final rows =
        await (_alive()..where((t) => t.congregationId.equals(congregationId)))
            .get();
    if (rows.isEmpty) return 0;
    return rows.map((g) => g.sortIndex).reduce((a, b) => a > b ? a : b) + 1;
  }
}
