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
