/// The registry the app resolves `programs.programTypeId` through.
///
/// Adding a type is adding it here and nowhere else; an id that is not in
/// this list resolves to null and renders read-only rather than crashing the
/// editor.
library;

import 'attendants_av_type.dart';
import 'mwb_s140_type.dart';
import 'program_type.dart';

final programTypes = ProgramTypeRegistry(const [
  MwbS140Type(),
  AttendantsAvType(),
]);

/// Whether this build renders [programTypeId] as a week.
///
/// False for a monthly type and **false for one the registry does not know**:
/// the caller asking is always about to do something a week's worth of work
/// (diff a project's weeks, walk the week editor), and doing it to a program
/// this build cannot read is how a rota gets deleted by an edit that never
/// mentioned it.
bool isWeeklyProgramType(String programTypeId) =>
    programTypes.resolve(programTypeId)?.cadence == Cadence.weekly;

/// Whether the week editor walks [programTypeId].
///
/// True for a weekly type and **true for one the registry does not know**,
/// which is the opposite of [isWeeklyProgramType] and deliberate: the editor
/// renders an unknown type as the placeholder saying why it cannot open it,
/// and filtering it out would take that explanation away. The two callers
/// differ because one only reads and the other deletes.
bool isWeekEditorProgramType(String programTypeId) {
  final definition = programTypes.resolve(programTypeId);
  return definition == null || definition.cadence == Cadence.weekly;
}

/// The seed a stored post came from, or null once the code no longer has one.
///
/// Takes ids rather than a `Position` so the PDF isolate can call it: only
/// plain data crosses that boundary, and the label it resolves is translated
/// there, against the locale of the moment.
PositionSeed? seedOf(String programTypeId, String key) {
  final definition = programTypes.resolve(programTypeId);
  if (definition == null) return null;
  for (final seed in definition.catalogSeed) {
    if (seed.key == key) return seed;
  }
  return null;
}

/// The seeded department behind a stored department key, or null when the
/// code no longer names it — then the stored key is the last thing left to
/// call it, exactly as with a post.
PositionDepartment? departmentOf(String programTypeId, String key) {
  final definition = programTypes.resolve(programTypeId);
  if (definition == null) return null;
  for (final seed in definition.catalogSeed) {
    if (seed.department.key == key) return seed.department;
  }
  return null;
}

/// Where [key] sits among the departments [programTypeId] seeds, or -1 when
/// neither the type nor the department is one this build knows.
///
/// The sheet colours a band by this rather than by its position on the page:
/// a congregation that prunes a whole department would otherwise recolour
/// every band after it, and the colour is part of how a reader finds their
/// department from across the hall.
int departmentOrderOf(String programTypeId, String key) {
  final definition = programTypes.resolve(programTypeId);
  if (definition == null) return -1;
  final seen = <String>[];
  for (final seed in definition.catalogSeed) {
    if (!seen.contains(seed.department.key)) seen.add(seed.department.key);
  }
  return seen.indexOf(key);
}
