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
