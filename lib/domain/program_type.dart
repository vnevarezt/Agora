// The program type registry.
//
// `programs.programTypeId` is a plain TEXT column on purpose: a new program
// type must never need a migration. The price is that the id is just a string
// until something resolves it, and the thing that resolves it is here.
//
// Pure: models and i18n only, no drift, no Riverpod, no PDF. Everything a type
// is handed crosses an isolate boundary when the sheet is rendered.

import '../i18n/strings.g.dart';
import '../models/hall.dart';
import '../models/person.dart';
import '../models/position.dart';
import '../models/program_row.dart';
import '../models/week_type.dart';
import 'meeting_calendar.dart';

/// How often a program is *emitted*. Not how often the printed paper is
/// replaced — that is [ReplacementCadence], and the two differ for any type
/// whose sheet covers several emissions.
enum Cadence { weekly, monthly }

/// Whether a slot is filled by a person or by a whole field service group.
enum SlotTarget { person, group }

/// Constraints the autofill engine will honour. Empty today: `mwb-s140`'s
/// eligibility lives in the editor's picker, not in the slot. Phase 4 fills
/// this in, and it exists now so slots do not have to change shape then.
class SlotRules {
  const SlotRules();

  static const none = SlotRules();
}

/// Inclusive range of whole days. [start] and [end] are both part of it, so a
/// one-week period ends on the Sunday, not on the following Monday.
class DateRange {
  final DateTime start;
  final DateTime end;

  DateRange(this.start, this.end) {
    if (end.isBefore(start)) {
      throw ArgumentError('DateRange ends ($end) before it starts ($start)');
    }
  }

  /// Number of days covered, counting both ends.
  int get days => end.difference(start).inDays + 1;
}

/// One fillable post in one emission of a program. **Derived, never a table:**
/// it is recomputed from the program's content every time, so a workbook
/// correction cannot leave orphan slot rows behind.
class ProgramSlot {
  /// Stable within the program. For `mwb-s140` this is already
  /// [ProgramRow.id] (`te0`, `se1`) — the schedule has always had slot
  /// identity, so nothing here invents it.
  ///
  /// **Not unique on its own.** A row with an auxiliary-room parallel is two
  /// slots sharing this key, told apart by [hall]. The pair is the identity,
  /// and it is the same pair `assignments` is keyed by, so a derived slot
  /// resolves to its stored row without translation.
  final String slotKey;

  /// The meeting both this slot and every other program's slot for the same
  /// meeting point at (`<yyyy-MM-dd>|<midweek|weekend>`). Null until the
  /// program's date is known. It is what makes "one person, one post per
  /// meeting" checkable across program types, which no per-program validation
  /// can see.
  final String? meetingKey;

  /// The post this slot is an instance of — `Positions.key` once the
  /// configurable catalogue lands in phase 2.
  final String positionKey;

  final Hall hall;

  /// How many names the slot holds. `mwb-s140`'s student/assistant pair is
  /// min 1, max 2: the sheet prints with only the student filled.
  final int capacityMin;
  final int capacityMax;

  final SlotTarget target;
  final SlotRules rules;

  const ProgramSlot({
    required this.slotKey,
    required this.positionKey,
    required this.hall,
    required this.capacityMin,
    required this.capacityMax,
    this.meetingKey,
    this.target = SlotTarget.person,
    this.rules = SlotRules.none,
  });
}

/// Which meetings a post is filled for. Wider than [MeetingKind] because a
/// post can serve both: an attendant works every meeting, the S-140 chairman
/// only the midweek one.
enum PositionAppliesTo {
  midweek,
  weekend,
  both;

  bool covers(MeetingKind kind) => switch (this) {
    PositionAppliesTo.both => true,
    PositionAppliesTo.midweek => kind == MeetingKind.midweek,
    PositionAppliesTo.weekend => kind == MeetingKind.weekend,
  };
}

/// Whether autofill spreads a post around or keeps whoever held it.
///
/// [repeat] is how "always the same two people" is expressed: the engine
/// reuses last period's holder and falls to the cascade once if there was
/// none. No pinned-person list, no new state, and always hand-editable.
enum PositionRotation { rotate, repeat }

/// A group of posts, and the unit the catalogue screen chunks by: nineteen
/// posts in one list is about five times what a reader holds at once.
///
/// The key is stored and the label is translated, and neither is derived from
/// the other — congregations regroup, and a convention the compiler cannot
/// check is how every defect on this branch has started.
class PositionDepartment {
  final String key;

  /// Resolved rather than named: slang generates no flat map, so a dotted key
  /// string would be a value nothing in the app can read back.
  final String Function(Translations) label;

  const PositionDepartment({required this.key, required this.label});
}

/// A post in the seeded catalogue a congregation prunes (phase 2).
/// Personalisation is subtractive, so the seed is the full realistic list and
/// the congregation removes what it does not use.
///
/// Carries only what a congregation has not yet had a chance to change. The
/// row it seeds owns `id`, `congregationId`, `name` and `active`, because
/// those are answers the congregation gives and the seed must never overwrite.
class PositionSeed {
  /// Stable key, stored and referenced by [ProgramSlot.positionKey].
  final String key;

  /// The catalogue name, not the sheet's row prefix: "Oración" rather than
  /// "Oración:". A function so the compiler checks it — see
  /// [PositionDepartment.label].
  ///
  /// Read once, when the post is seeded into a congregation's catalogue. From
  /// then on the row's own name wins, because the congregation owns it.
  final String Function(Translations) label;

  final PositionDepartment department;

  final SlotTarget target;

  /// How many names the post holds in one meeting. Stacking two or three
  /// attendants in one cell is [maxPerMeeting] and never a second position —
  /// one post is one column, and people stack inside the cell, so the column
  /// count stays stable month to month.
  final int minPerMeeting;
  final int maxPerMeeting;

  final PositionAppliesTo appliesTo;

  /// Null when the post constrains nobody. Only set it where a published
  /// instruction actually does: guessing here silently hides people from the
  /// picker, and the congregation cannot see why.
  final Role? requiresPrivilege;

  final PositionRotation rotation;

  /// Order within [department]. Ties are resolved by [key] so the seed is
  /// deterministic even when two posts share an index.
  final int sortIndex;

  const PositionSeed({
    required this.key,
    required this.label,
    required this.department,
    required this.sortIndex,
    this.target = SlotTarget.person,
    this.minPerMeeting = 1,
    this.maxPerMeeting = 1,
    this.appliesTo = PositionAppliesTo.both,
    this.requiresPrivilege,
    this.rotation = PositionRotation.rotate,
  }) : assert(minPerMeeting >= 0, 'minPerMeeting cannot be negative'),
       assert(
         maxPerMeeting >= minPerMeeting,
         'maxPerMeeting is below minPerMeeting',
       );
}

/// What a type renders. Sealed so adding phase 3's rota is a compile error
/// everywhere that renders a layout, instead of a default branch that quietly
/// prints nothing.
sealed class ProgramLayout {
  const ProgramLayout();
}

/// The S-140 sheet: four named row blocks and the meeting clock, exactly the
/// [ProgramSchedule] the PDF already consumes.
final class ScheduleLayout extends ProgramLayout {
  final ProgramSchedule schedule;

  const ScheduleLayout(this.schedule);
}

/// The monthly rota: **a row per meeting and a column per post**, grouped
/// into one band per department.
///
/// That way round because the source sheet is (`html/01-tareas-agosto.html`)
/// and because of the rule the paper guide states: one post is one column and
/// people stack inside the cell, never "Entrada 1 / Entrada 2". The column
/// count then holds from month to month when the hall adds a third attendant,
/// and a reader looks for their name instead of a slot number.
final class RotaLayout extends ProgramLayout {
  /// The type that built it. Carried because a column stores a key and the
  /// label it falls back to belongs to that type's seed — and the sheet
  /// resolves labels in the render isolate, where only plain data arrives.
  final String programTypeId;

  /// Departments in catalogue order, each with the columns it prints.
  final List<RotaBand> bands;

  /// The rows, in date order. A month, not a week: this is the layout of a
  /// type whose emission covers several meetings.
  final List<RotaMeeting> meetings;

  const RotaLayout({
    required this.programTypeId,
    required this.bands,
    required this.meetings,
  });
}

/// One department's band of columns, in the order the catalogue holds them.
class RotaBand {
  /// Stored on the post, not derived from the seed: a department the code no
  /// longer names still prints, under its stored key.
  final String departmentKey;

  final List<RotaColumn> columns;

  const RotaBand({required this.departmentKey, required this.columns});
}

/// One post as the sheet prints it. Carries the key and the congregation's
/// own name rather than a resolved label, because the fallback label is
/// translated and the layout is built outside the widget tree.
class RotaColumn {
  final String positionKey;

  /// Null while the congregation has not renamed the post — the renderer
  /// falls back to the seed's translated label, as the catalogue screen does.
  final String? name;

  final int capacityMin;
  final int capacityMax;

  /// A column the row's meeting is not covered by prints empty rather than
  /// disappearing: the weekend posts keep their columns on a midweek row so
  /// the table stays rectangular.
  final PositionAppliesTo appliesTo;

  const RotaColumn({
    required this.positionKey,
    required this.capacityMin,
    required this.capacityMax,
    this.name,
    this.appliesTo = PositionAppliesTo.both,
  });
}

/// One meeting of the period, which is one row of the rota.
class RotaMeeting {
  /// `<yyyy-MM-dd>|<midweek|weekend>`, the same key the slots carry, so a
  /// cell resolves to its assignment without translation.
  final String key;

  final DateTime date;
  final MeetingKind kind;

  const RotaMeeting({
    required this.key,
    required this.date,
    required this.kind,
  });
}

/// How often the printed paper is replaced, which is not how often the program
/// is emitted: a weekly program can share a monthly sheet.
enum ReplacementCadence { weekly, monthly }

/// Who the sheet is for. Decides whether two programs can share paper.
enum PrintAudience { congregation, department }

/// What a printed row is indexed by.
///
/// [time] is the clock inside one meeting (the S-140's parts), [meeting] is
/// the meetings of a period (the monthly rota's days) and [position] is the
/// post. The first two are both dates of a sort and would collapse into one
/// value, which is exactly the comparison the paper guide's third test makes:
/// a sheet whose rows are "reuniones del mes" does not share paper with one
/// whose rows are "partes de una semana".
enum PrintRowAxis { time, meeting, position }

/// Whether two programs' sheets can share one piece of paper: they can when
/// every field matches and the result still fits, which `sheet_fit` measures
/// at render time. Phase 5 owns the decision; the value is declared here so
/// the interface is complete.
typedef PrintAffinity = ({
  ReplacementCadence replacement,
  PrintAudience audience,
  PrintRowAxis rowAxis,
});

/// Everything a type needs to derive one emission, already decoded.
///
/// [content] is deliberately untyped: the registry resolves a definition from
/// a string that only exists at runtime, so no generic parameter survives the
/// lookup — Dart's covariant generics would make `ProgramTypeDefinition<Week>`
/// pass as `ProgramTypeDefinition<Object?>` and then fail inside the call. The
/// type that owns the id owns the cast, and it is the only code that can do it
/// correctly. Decoded rather than raw JSON because these contexts are built in
/// providers that rebuild on every keystroke.
class ProgramContext {
  final String programId;

  /// ISO `yyyy-MM-dd` the emission is anchored to. For `mwb-s140` this is the
  /// week's Monday (`programs.weekStart`); a monthly type anchors to its first
  /// day. Empty when the program's date could not be resolved.
  final String anchorDate;

  final WeekType weekType;

  /// Every meeting this emission covers, in date order, from
  /// `meeting_calendar.dart`. Derived by the caller because it needs the
  /// congregation's configured meeting weekdays, which is settings a program
  /// type has no business reading. Empty when the anchor date or those
  /// settings are unusable.
  ///
  /// One entry for a weekly type, a month of them for a monthly one. It is
  /// the only place meeting dates live in a context: [meetingKey] reads off
  /// it rather than being passed beside it, so the two cannot disagree.
  final List<MeetingOccurrence> meetings;

  /// The congregation's own catalogue for this type, in catalogue order and
  /// including the posts it has pruned — `active` is the type's to read, so a
  /// pruned post can be told from one that was never seeded.
  ///
  /// Handed over rather than looked up for the same reason as [meetings]: it
  /// is a table, and this layer has no database.
  final List<Position> positions;

  /// The type's own decoded content snapshot — a `Week` for `mwb-s140`.
  final Object? content;

  final int startMinutes;
  final int durationMinutes;
  final bool auxRoom;

  const ProgramContext({
    required this.programId,
    required this.anchorDate,
    required this.weekType,
    required this.content,
    required this.startMinutes,
    required this.durationMinutes,
    required this.auxRoom,
    this.meetings = const [],
    this.positions = const [],
  });

  /// The one meeting this emission belongs to, for a type that has exactly
  /// one. Null for a type covering several — a rota's slots carry their own
  /// meeting, and a single key would name the wrong one.
  String? get meetingKey => meetings.length == 1 ? meetings.single.key : null;
}

/// One program type, resolved from [id].
abstract interface class ProgramTypeDefinition {
  /// Stable, stored in `programs.programTypeId`. See `ProgramTypeIds`.
  String get id;

  /// What to call this program where a person has to choose one. Resolved
  /// rather than stored, so it follows the interface language — the same
  /// reason a seeded post's name stays null until somebody renames it.
  String label(Translations tr);

  Cadence get cadence;

  /// Which of the congregation's two meetings one emission of this type is
  /// about, or null for a type whose emission covers several.
  ///
  /// Declared rather than inferred from [catalogSeed]'s
  /// [PositionSeed.appliesTo], because the caller needs it before there is a
  /// catalogue to read: it is what decides whether the type is handed one
  /// meeting or a month of them, and a weekly type handed both of its week's
  /// meetings stamps null on every slot it builds.
  MeetingKind? get meetingKind;

  /// The days this emission covers, for `programs.periodStart`/`periodEnd`,
  /// or null when the program's own date is not resolved yet.
  DateRange? periodOf(ProgramContext c);

  List<PositionSeed> get catalogSeed;

  List<ProgramSlot> buildSlots(ProgramContext c);

  ProgramLayout buildLayout(ProgramContext c);

  PrintAffinity get printAffinity;
}

/// Resolves a stored `programTypeId` to the code that understands it.
///
/// **An unknown id returns null and never throws.** The id comes out of the
/// database, and a congregation syncing from a peer on a newer Agora will
/// store one this build has never heard of. Those programs render a read-only
/// placeholder (docs/DATA_ARCHITECTURE.md §2); an exception here would take
/// the whole editor down over a row the user did not ask for.
class ProgramTypeRegistry {
  final Map<String, ProgramTypeDefinition> _byId;

  ProgramTypeRegistry(Iterable<ProgramTypeDefinition> definitions)
    : this._(definitions.toList(growable: false));

  // Materialised once: a lazy iterable read twice can come back empty, and the
  // duplicate check below is the second read.
  ProgramTypeRegistry._(List<ProgramTypeDefinition> definitions)
    : _byId = {for (final d in definitions) d.id: d} {
    // The list is hand-maintained, which is the shape every defect on this
    // branch has taken so far. A duplicate would silently shadow one of the
    // two definitions; this is construction time, not a data path, so it is
    // safe to be loud about it.
    final ids = [for (final d in definitions) d.id];
    if (ids.length != ids.toSet().length) {
      throw ArgumentError('Two program types claim the same id: $ids');
    }
  }

  ProgramTypeDefinition? resolve(String programTypeId) => _byId[programTypeId];

  bool knows(String programTypeId) => _byId.containsKey(programTypeId);

  Iterable<ProgramTypeDefinition> get all => _byId.values;
}
