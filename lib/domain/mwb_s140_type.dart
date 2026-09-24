// `mwb-s140` behind the program type interface.
//
// This type is what already prints: the schedule, the slot identity and the
// sheet all predate the registry. Nothing here re-derives them —
// `schedule_rules.dart` is untouched and `ProgramRow.id` is reused verbatim as
// the slot key, because the proof that the abstraction fits is that the output
// does not move.

import '../i18n/strings.g.dart';
import '../models/hall.dart';
import '../models/person.dart';
import '../models/program_row.dart';
import '../models/program_type_ids.dart';
import '../models/week.dart';
import '../models/week_type.dart';
import 'meeting_calendar.dart';
import 'mwb_calendar.dart';
import 'program_type.dart';
import 'schedule_rules.dart';

/// The chairman is the one slot with no row of its own: he presides over the
/// whole meeting rather than over a part, and the sheet prints him in the
/// header. The key is the one the editor and the PDF have always used.
const chairmanSlotKey = 'chairman';

/// Position keys for the posts this program fills, seeded into the
/// configurable catalogue in phase 2. Stable: they are stored.
const positionChairman = 'chairman';
const positionPrayer = 'prayer';
const positionSpeaker = 'speaker';
const positionStudent = 'student';
const positionStudentAssistant = 'student-assistant';
const positionConductorReader = 'conductor-reader';
const positionPart = 'part';

/// Everything this type fills belongs to the midweek meeting, so its catalogue
/// is one chunk. Types that span departments declare several.
const midweekMeetingDepartment = PositionDepartment(
  key: 'midweek-meeting',
  label: _deptMidweek,
);

// Top-level rather than closures because the seed is const. They read the
// `positions` block, not `program`: the sheet's prefixes carry a colon
// ("Oración:") and a catalogue entry must not.
String _deptMidweek(Translations t) => t.positions.deptMidweek;
String _chairman(Translations t) => t.positions.chairman;
String _part(Translations t) => t.positions.part;
String _student(Translations t) => t.positions.student;
String _studentAssistant(Translations t) => t.positions.studentAssistant;
String _conductorReader(Translations t) => t.positions.conductorReader;
String _prayer(Translations t) => t.positions.prayer;
String _speaker(Translations t) => t.positions.speaker;

final class MwbS140Type implements ProgramTypeDefinition {
  const MwbS140Type();

  @override
  String get id => ProgramTypeIds.mwbS140;

  @override
  String label(Translations tr) => tr.programTypes.mwbS140;

  @override
  Cadence get cadence => Cadence.weekly;

  /// Everything this sheet prints is the midweek meeting — every seeded post
  /// below is `appliesTo: midweek` — so one emission is one meeting, and that
  /// is the meeting its slots stamp.
  @override
  MeetingKind? get meetingKind => MeetingKind.midweek;

  @override
  DateRange? periodOf(ProgramContext c) {
    final end = weekEndFor(c.anchorDate);
    if (end == null) return null;
    return DateRange(DateTime.parse(c.anchorDate), DateTime.parse(end));
  }

  /// The posts a congregation prunes rather than builds. `positionPart` covers
  /// every talk and discussion the sheet prints without a role prefix.
  @override
  List<PositionSeed> get catalogSeed => const [
    PositionSeed(
      key: positionChairman,
      label: _chairman,
      department: midweekMeetingDepartment,
      sortIndex: 0,
      appliesTo: PositionAppliesTo.midweek,
      // S-38: an elder chairs the midweek meeting. The only privilege on this
      // sheet a published instruction actually fixes.
      requiresPrivilege: Role.elder,
    ),
    PositionSeed(
      key: positionPart,
      label: _part,
      department: midweekMeetingDepartment,
      sortIndex: 1,
      appliesTo: PositionAppliesTo.midweek,
    ),
    PositionSeed(
      key: positionStudent,
      label: _student,
      department: midweekMeetingDepartment,
      sortIndex: 2,
      appliesTo: PositionAppliesTo.midweek,
    ),
    PositionSeed(
      key: positionStudentAssistant,
      label: _studentAssistant,
      department: midweekMeetingDepartment,
      sortIndex: 3,
      // The pair prints usable with only the student filled.
      minPerMeeting: 1,
      maxPerMeeting: 2,
      appliesTo: PositionAppliesTo.midweek,
    ),
    PositionSeed(
      key: positionConductorReader,
      label: _conductorReader,
      department: midweekMeetingDepartment,
      sortIndex: 4,
      // Conductor and reader are two names in one cell. The privilege the
      // conductor needs is not the reader's, so the post fixes neither.
      minPerMeeting: 1,
      maxPerMeeting: 2,
      appliesTo: PositionAppliesTo.midweek,
    ),
    PositionSeed(
      key: positionPrayer,
      label: _prayer,
      department: midweekMeetingDepartment,
      sortIndex: 5,
      appliesTo: PositionAppliesTo.midweek,
    ),
    PositionSeed(
      key: positionSpeaker,
      label: _speaker,
      department: midweekMeetingDepartment,
      sortIndex: 6,
      appliesTo: PositionAppliesTo.midweek,
    ),
  ];

  @override
  List<ProgramSlot> buildSlots(ProgramContext c) {
    final schedule = _scheduleOf(c);
    return [
      ProgramSlot(
        slotKey: chairmanSlotKey,
        positionKey: positionChairman,
        hall: Hall.main,
        capacityMin: 1,
        capacityMax: 1,
        meetingKey: c.meetingKey,
      ),
      for (final row in schedule.rows) ...[
        if (row.slots > 0)
          ProgramSlot(
            slotKey: row.id,
            positionKey: _positionKeyFor(row),
            hall: Hall.main,
            // A pair prints with only the student filled, so one name is
            // enough for the slot to be usable.
            capacityMin: 1,
            capacityMax: row.slots,
            meetingKey: c.meetingKey,
          ),
        if (row.auxSlots > 0)
          ProgramSlot(
            slotKey: row.id,
            positionKey: _positionKeyFor(row),
            hall: Hall.aux,
            capacityMin: 1,
            capacityMax: row.auxSlots,
            meetingKey: c.meetingKey,
          ),
      ],
    ];
  }

  @override
  ProgramLayout buildLayout(ProgramContext c) => ScheduleLayout(_scheduleOf(c));

  @override
  PrintAffinity get printAffinity => (
    replacement: ReplacementCadence.weekly,
    audience: PrintAudience.congregation,
    rowAxis: PrintRowAxis.time,
  );

  /// The existing calculation, called with the existing arguments. A
  /// circuit overseer's visit is the one week type that changes the rows.
  ProgramSchedule _scheduleOf(ProgramContext c) {
    final week = c.content;
    if (week is! Week) {
      throw ArgumentError(
        'mwb-s140 needs a Week snapshot, got ${c.content.runtimeType}',
      );
    }
    return buildSchedule(
      week,
      c.startMinutes,
      c.durationMinutes,
      circuitOverseer: c.weekType == WeekType.circuitOverseerVisit,
    );
  }
}

/// Switch rather than a map, so a new [SlotRole] is a compile error here
/// instead of a slot silently filed under the wrong post.
String _positionKeyFor(ProgramRow row) => switch (row.role) {
  SlotRole.none => positionPart,
  SlotRole.student => positionStudent,
  SlotRole.studentAssistant => positionStudentAssistant,
  SlotRole.conductorReader => positionConductorReader,
  SlotRole.prayer => positionPrayer,
  SlotRole.speaker => positionSpeaker,
};
