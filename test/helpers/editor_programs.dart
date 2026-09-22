import 'package:agora/data/db/app_database.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';

/// Program rows for tests that override `weeksProvider` directly.
///
/// The editor derives its weeks FROM these rows, so week i and program i are
/// the same program — which is how anything can say which program type built a
/// week. A test that supplies the weeks itself has to supply their programs
/// too, or every week's type is unknown and its schedule is empty.
List<ProgramRecord> fakePrograms(
  int count, {
  String typeId = ProgramTypeIds.mwbS140,
}) => [
  for (var i = 0; i < count; i++)
    ProgramRecord(
      id: 'p$i',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      projectId: 'proj',
      programTypeId: typeId,
      revision: 0,
      weekType: WeekType.normal,
      date: 'semana $i',
      sortIndex: i,
      label: '',
      titleOverridesJson: '{}',
    ),
];
