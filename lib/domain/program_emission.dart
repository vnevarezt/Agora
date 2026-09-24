// Deriving one emission of a program: the half of a program type's input the
// type is not allowed to compute for itself.
//
// A type never reads the congregation's settings, so its meetings are handed
// over (`meeting_calendar.dart` holds the doctrine: the key is derived, never
// stored). That leaves every caller wanting slots to derive the same meetings,
// and two callers deriving them differently is exactly the defect this file
// closes — the dashboard handed a weekly program *both* of its week's
// meetings, so `ProgramContext.meetingKey` came back null and every `mwb-s140`
// slot carried no meeting at all, while the rota's carried real ones. The two
// could not have been compared.
//
// Pure: models and the meeting calendar, no drift and no Riverpod.

import '../models/congregation_settings.dart';
import '../models/position.dart';
import '../models/week_type.dart';
import 'meeting_calendar.dart';
import 'program_type.dart';

/// A context for one emission of [definition], with its meetings derived.
///
/// Everything else is passed through: the caller owns the content snapshot,
/// the clock and the catalogue, and this function adds only the one thing that
/// needs the congregation's weekdays. [anchorDate] is the week's ISO Monday
/// for a weekly type and any day of the month for a monthly one.
///
/// Meetings come back empty — and [ProgramContext.meetingKey] null — when the
/// anchor date or the configured weekdays cannot be read. Null rather than a
/// guess, for the reason `meetingKeyFor` gives: a key on the wrong day joins
/// two meetings that never met.
ProgramContext programContextFor({
  required ProgramTypeDefinition definition,
  required String programId,
  required String anchorDate,
  required WeekType weekType,
  required CongregationSettings settings,
  Object? content,
  List<Position> positions = const [],
  int startMinutes = 0,
  int durationMinutes = 0,
  bool auxRoom = false,
}) {
  // Built twice on purpose: a monthly type's period is the type's own answer
  // (`periodOf`), so the meetings cannot be derived before there is a context
  // to ask it with. The first one has no meetings and is never returned.
  final bare = ProgramContext(
    programId: programId,
    anchorDate: anchorDate,
    weekType: weekType,
    content: content,
    startMinutes: startMinutes,
    durationMinutes: durationMinutes,
    auxRoom: auxRoom,
    positions: positions,
  );
  return ProgramContext(
    programId: programId,
    anchorDate: anchorDate,
    weekType: weekType,
    content: content,
    startMinutes: startMinutes,
    durationMinutes: durationMinutes,
    auxRoom: auxRoom,
    positions: positions,
    meetings: meetingsOfEmission(definition, bare, settings),
  );
}

/// The meetings one emission of [definition] covers, from the dates in [c].
///
/// A type that names a [ProgramTypeDefinition.meetingKind] gets exactly that
/// meeting of the anchor week — one, not the two the week contains, because a
/// single key is what its slots stamp. A type that names none is covering
/// several, so it gets every meeting in the period it declares.
List<MeetingOccurrence> meetingsOfEmission(
  ProgramTypeDefinition definition,
  ProgramContext c,
  CongregationSettings settings,
) {
  final kind = definition.meetingKind;
  if (kind != null) {
    final date = meetingDateFor(c.anchorDate, kind, settings);
    return date == null ? const [] : [MeetingOccurrence(date, kind)];
  }
  final period = definition.periodOf(c);
  if (period == null) return const [];
  return meetingsBetween(period.start, period.end, settings);
}
