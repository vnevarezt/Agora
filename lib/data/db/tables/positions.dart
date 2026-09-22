import 'package:drift/drift.dart';

import '../../../domain/program_type.dart';
import '../../../models/person.dart';
import '../../../models/position.dart';
import 'congregations.dart';
import 'sync_columns.dart';

/// The congregation's own catalogue of posts (phase 2). Seeded from a program
/// type's `catalogSeed`, then owned by the congregation: it prunes, renames
/// and reorders, and Agora never writes over that.
///
/// Pruning is [active] = false, never a delete. The rows are synced and a
/// printed sheet references them, so a post that stops being used must still
/// resolve.
@UseRowClass(Position, generateInsertable: true)
@TableIndex(name: 'positions_congregation_idx', columns: {#congregationId})
class Positions extends Table with SyncColumns {
  TextColumn get congregationId => text().references(Congregations, #id)();

  /// Plain TEXT for the same reason `programs.program_type_id` is: a new
  /// program type must never need a migration.
  TextColumn get programTypeId => text()();

  /// Stable across renames. `ProgramSlot.positionKey` resolves to it.
  TextColumn get key => text()();

  /// Null until the congregation renames the post — the seed's translated
  /// label is used until then, so an untouched catalogue follows the
  /// interface language instead of freezing in the locale that seeded it.
  TextColumn get name => text().withLength(min: 1, max: 60).nullable()();

  TextColumn get department => text()();

  IntColumn get minPerMeeting => integer().withDefault(const Constant(1))();
  IntColumn get maxPerMeeting => integer().withDefault(const Constant(1))();

  /// Spelled out rather than written as `PositionAppliesTo.both.name` — see
  /// the note on `People.groupRole`. `drift_dev schema generate` re-emits this
  /// expression into a file importing only drift, where an enum reference does
  /// not compile. A test in `test/drift/migration_test.dart` keeps the link.
  TextColumn get appliesTo =>
      textEnum<PositionAppliesTo>().withDefault(const Constant('both'))();

  /// Null = the post constrains nobody.
  TextColumn get requiresPrivilege => textEnum<Role>().nullable()();

  /// Spelled out for the same reason as [appliesTo].
  TextColumn get targetKind =>
      textEnum<SlotTarget>().withDefault(const Constant('person'))();

  /// Spelled out for the same reason as [appliesTo].
  TextColumn get rotation =>
      textEnum<PositionRotation>().withDefault(const Constant('rotate'))();

  BoolColumn get active => boolean().withDefault(const Constant(true))();

  IntColumn get sortIndex => integer().withDefault(const Constant(0))();
}
