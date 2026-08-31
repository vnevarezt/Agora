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
