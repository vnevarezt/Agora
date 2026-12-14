# Multi-program architecture — design

Status: **approved design, not implemented**. Written 2026-08-30.

Supersedes nothing; refines [DATA_ARCHITECTURE.md](../../DATA_ARCHITECTURE.md) §2
("Program types as a code registry") from a one-paragraph sketch into a
buildable contract, and adds the field service group layer that document never
had.

This is the architecture for supporting **several program types at once**. It
covers subsystem **A** (the type registry) in full and fixes the contracts that
subsystems **B** (eligibility), **C** (autofill) and **D** (print) implement
against. It is deliberately too large for a single implementation plan: each
phase in §11 gets its own.

---

## 1. Goal

Agora prints one program type today (`mwb-s140`). The congregation needs
several — attendants and audio/video, public talks, cleaning, meetings for
field service — and they are not independent: the same person appears across
programs on the same day, and a clash between two of them is invisible to both.

The goal is the structure that lets a second, third and fourth program type
ship without a schema migration each time, and without the programs drifting
apart from one another.

## 2. Constraints

These are hard. Every decision below is downstream of them.

1. **Every program must be ultra-configurable per congregation.** Congregations
   differ: some have too few publishers for a full attendant rota; in some, one
   person covers both audio and video, so a separate "audio and video" program
   is meaningless there; in others two people cover it but always the same two,
   so rotation is wrong. Agora adapts to the congregation, never the reverse.
   A fixed position catalogue in code, a fixed column count, or mandatory
   rotation makes the app unusable for part of its audience.
2. **The set of program types stays closed.** Agora ships the types; a
   congregation bends them but does not invent new ones. Chosen over a generic
   sheet builder because the PDF is the product: a free-form builder hands every
   congregation a worse sheet than the Word document they already have.
3. **The PDF is the product; the app is the means** — principle 1 of
   `DESIGN_SYSTEM.md`. Anything widening the gap between screen and printer is a
   defect.
4. **Local-first, one code path.** Principles 1 and 2 of `DATA_ARCHITECTURE.md`
   hold unchanged: SQLite is the source of truth, and no feature code branches
   on cloud mode.
5. **Field service groups are the congregation's real organising unit.** The
   app must reflect the arrangement that already exists, not impose another.

## 3. Prior art

### Field service groups (source of truth)

From *The Watchtower*, June 2026 study edition, "Benefit From the Field Service
Group Arrangement":

- Baptised publishers belong to a group; the body of elders makes the
  assignment.
- The group overseer is an elder. Where elders are few, "a ministerial servant
  with the necessary qualities may serve as a group servant".
- He has an assistant who cares for the group when he cannot.
- Groups are "relatively small". **No formal reorganisation cycle** is
  specified — groups are rearranged when the body of elders decides.
- Organised per group: weekly meetings for field service, preaching together,
  shepherding visits, training.

### Organized (sws2apps/organized-app, v3.38.1, MIT)

What is worth copying:

- **The role is data, not a column.** `AssignmentCode` is a stable numeric enum
  (100–130) and each assignment carries metadata: `assignable`, `maleOnly`,
  `linkTo`, `type`. Sheet columns derive from the catalogue.
- **Date-based absences.** People absent on the meeting's date are dropped
  before assigning, not on a vague "that week".
- **The autofill cascade.** A hard filter, then six rules; the first that finds
  someone wins.
- **Their attendant vocabulary is already Spanish and already right**: Audio,
  Video, Micrófonos, Plataforma, Acomodador de auditorio, Acomodador de entrada.
  Adopted verbatim.

What to improve on:

- Their `FieldServiceGroupType` puts `isOverseer` / `isAssistant` as loose
  booleans on each member row: nothing prevents a group with three overseers or
  none.
- Their cascade breaks ties only by "who has gone longest without a turn".
  Running August with that rule as-is put five brothers in all nine meetings and
  the elders in two — whoever is qualified for few positions is picked every
  time. Putting **accumulated load for the period ahead of the tie-break** puts
  the same month between 3 and 7 assignments per person. One line, and it is the
  difference between a printable rota and one corrected by hand.
- **They do not validate clashes on manual edit.** The cascade does not produce
  them; hand editing does.
- As of this snapshot, their Duties feature has the labels and the icon but no
  screen: the vocabulary exists, the sheet does not.

### New World Scheduler

Independent confirmation of the position taxonomy. Six categories; the sixth,
*Duties & Maintenance*, carries eight meeting-duty slots (Attendants, Security,
Zoom, Microphones, Sound, Video, Platform, Custom) plus six cleaning types.
Eligibility is a per-person binary per assignment, with inactive / removed /
moved / away as automatic exclusions.

### What jw.org does not publish

The detailed attendant instructions live in *od* 119–120 and the Kingdom Hall
security plan (S-288), neither of which is on the open web. The public library
gives only general guidance: enough attendants for the attendance, brothers
watching the parking area where the hall needs it, doors and gates secured.

**Consequence, and it is load-bearing:** the position catalogue cannot be a
closed enum in code claiming to be authoritative. It ships as a seed the
congregation prunes, and the app never presents it as published policy. This
is the same caveat the design package already carried.

## 4. Domain model

### Field service group

```
Groups   id, congregationId, name, sortIndex        + SyncColumns
```

Membership lives **on `Person`**, not in a join table: `groupId` (nullable FK),
`groupRole` (`member` | `overseer` | `assistant`), `groupSortIndex`.

Organized keeps an array inside the group document because its store is
document-shaped; ours is relational, and a publisher belongs to exactly one
field service group. With columns the picker groups and filters without a join,
and LWW settles it by itself when two elders move the same person. The role
lives on the person because that is where the constraint is checkable: one
overseer per group, warned (not blocked) when he is not an elder — the source
permits a ministerial servant as group servant, but marks it the exception.

Cost, accepted: a person who ever needs a language group *in addition to* the
service group is a migration. Language groups are out of scope.

### Meeting occurrence

A **derived value**, not a table: `lib/domain/meeting_calendar.dart`, sibling of
the existing `mwb_calendar.dart`. From the congregation settings (meeting
weekday and time) it yields

```
meetingKey = '<yyyy-MM-dd>|<midweek|weekend>'
```

Every program anchors its slots to a `meetingKey`. This is the shared key that
makes cross-program clash detection possible at all (§6). No rows, no sync, no
migration; exceptions (assembly week, Memorial, circuit overseer visit) already
live in `programs.weekType`.

### Position catalogue

Where constraint 1 is satisfied.

```
Positions   id, congregationId, programTypeId, key, name,
            department, minPerMeeting, maxPerMeeting,
            appliesTo (midweek|weekend|both), requiresPrivilege?,
            targetKind (person|group), rotation (rotate|repeat),
            active, sortIndex                        + SyncColumns
```

Shipped as schema v9. `name` is NULLABLE, which this list does not show:
null means the congregation has not renamed the post, so the seed's
translated label is used and an untouched catalogue follows the interface
language instead of freezing in whichever locale seeded it.

Seeded from a code preset the first time a congregation enables the type; from
then on it is the congregation's data. "Enables the type" means creating a
project, since there is no per-type toggle. The seed skips any key the
congregation already has for that type, **tombstones included** — a check that
only looked at alive rows would insert a fresh post beside a tombstone and
undo a deletion.

- **Merging audio and video needs no dedicated operation**: deactivate `video`,
  rename `audio` to "Audio y vídeo". Rename plus deactivate covers every merge
  anyone has asked for.
- **Stacking two or three attendants in one cell is `maxPerMeeting`**, never new
  columns. One position, one column; people stack inside the cell. This keeps
  the column count stable from month to month, so the sheet is not redrawn when
  the hall adds a third attendant, and a reader looks for their name rather than
  a slot number.
- `rotation = repeat` covers "always the same two people": autofill reuses
  whoever held the position last period, falling to the cascade once if nobody
  did. No pinned-person list, no new state, always hand-editable.

### Eligibility: nothing new

`Person.qualifications` is already `List<String>` of slot-kind ids. Those ids
become the `Positions.key` values. No new table.

**Structurally true, and it was practically false.** The field was declared,
persisted and synced from the first schema and no write site in the app ever
put a value in it — every one passed `const []`, so the column was empty in
every row of every database that existed. Phase 2 gave it a writer
(`QualificationPicker`, in the participant modal); without one this section's
"nothing new" would have meant the hard filter below excluding everybody.

### Changes to existing tables

```
programs      + periodStart?, periodEnd?, revision
assignments   + groupId?  (nullable FK to Groups)
```

`periodStart` / `periodEnd` are BACKFILLED for `mwb-s140` from `weekStart`,
not left null. This design said the opposite; the implementation reversed it
in schema v8 and the implementation is right — leaving them null makes
"derive it from `weekStart` when it is missing" a fallback every consumer
carries forever, which is the cost the uniform `period` exists to avoid. The
registry still exposes `period` uniformly and each type still says where its
own comes from; only the storage changed. `weekStart` keeps its
current meaning and its current owner (the MWB reconciler); this design does
not touch it.

Assignment targets are polymorphic: exactly one of `personId` / `groupId` is
set, or neither for free text (visiting speakers, as today). **Expansion to a
group's members is derived at read time** by joining `Person.groupId`; no
fanned-out rows to keep in sync.

## 5. The program type registry

`ProgramRow` is shaped around S-140 — `time`, `songNumber`, `minutes`,
`auxSlots`, a `RowKind` of workbook parts. Forcing an attendant rota into it
would break it. **The registry does not unify the row. It unifies the slot.**

```dart
/// Virtual and derived, never a table — the PHASE2 decision stands.
class ProgramSlot {
  final String  slotKey;      // stable within the program
  final String? meetingKey;   // shared anchor: '2026-08-09|weekend'
  final String  positionKey;  // -> Positions.key
  final Hall    hall;
  final int     capacityMin, capacityMax;
  final SlotTarget target;    // person | group
  final SlotRules rules;      // privilege, gender, qualification
}

abstract interface class ProgramTypeDefinition {
  String get id;
  Cadence get cadence;                          // weekly | monthly
  DateRange periodOf(ProgramRecord p);
  List<PositionSeed> get catalogSeed;
  List<ProgramSlot> buildSlots(ProgramContext c);
  ProgramLayout buildLayout(ProgramContext c);
  PrintAffinity get printAffinity;              // §7
}
```

`ProgramContext` carries what every type needs: the `ProgramRecord`, the
congregation settings, the `MeetingCalendar` for the period, the active
`Positions` catalogue and the `weekType`.

| Shared by every type | Owned by each type |
|---|---|
| `ProgramSlot` feeding autofill | The layout structure |
| `meetingKey` feeding clash detection | The PDF |
| `Positions` as the configurable catalogue | The on-screen editor |
| `assignments` rows | Where the content comes from |

**What changes for `mwb-s140`:** almost nothing. `ProgramRow.id` already *is*
the `slotKey` (`te0`, `se1`, `chairman`) since phase 2. It gains a `meetingKey`
— the midweek meeting of its week — and with that it joins clash detection
without `schedule_rules.dart` being touched. Its `buildLayout` returns the
existing `ProgramSchedule`.

**What `attendants-av` implements:** `cadence = monthly`; `periodOf` reads the
new columns; `catalogSeed` is the 19 positions in three departments;
`buildSlots` crosses the month's meeting calendar with the active catalogue;
`buildLayout` returns a `RotaSheet` (rows = meetings, columns = active positions
grouped by department).

**Unknown type id** (an older app pulling a newer congregation's data) already
has its answer in `DATA_ARCHITECTURE.md` §2: a read-only placeholder, never a
crash. The registry inherits it.

## 6. Eligibility and autofill

### Hard filter, before the cascade is consulted

1. `Person.active`, not tombstoned
2. `positionKey` present in `Person.qualifications`
3. `Person.privilege` satisfies `Positions.requiresPrivilege`, when set
4. Not absent **on that meeting's date** — `PersonAbsences` already stores
   `startDate` / `endDate` as ISO calendar days
5. **Nobody twice in the same `meetingKey`** — and this now crosses programs

Rule 5 is the reason `meetingKey` exists. The observed defect it prevents: on
Sunday 9 August the same brother was down as microphone 2 (attendants program)
and as chairman (weekend program). Two different programs, one meeting. No
per-program validation can see it.

### The cascade

Organized's six rules, with the tie-break corrected:

```
1  never had any part
2  no part this month
3  no part in two weeks
4  no part that same week
5  has not repeated the same position back to back
6  longest since they last did it

tie-break: (accumulated load for the period, recency, stable order)
```

The first term of the tie-break is the correction described in §3. Without it
the rota is not printable.

### Slot resolution order

Positions are filled **most-constrained-first**: fewest eligible candidates
first. Otherwise a position with six eligible people is left empty because a
position with fourteen took the only person who could do both.

### History: no new table

Organized keeps `AssignmentHistoryType` as a separate flat list. We do not need
one — `assignments` joined through `programs.periodStart` up to the congregation
**is** the history. At congregation scale (hundreds of assignments a month) a
three-hop join is fine. If autofill measures slow, denormalise `congregationId`
onto `assignments`; not before.

### Clash detection on manual edit

The thing Organized does not do. A `ConflictService` walks the programs of a
project sharing a `meetingKey`, marks the offending cells, and blocks silent
export. In an app whose product is the PDF, the warning belongs before the
printer, not after.

## 7. Print

### Tokens: none new

The three department colours are already the VMC ones in `pdf_theme.dart`
(`#575A5D`, `#BE8900`, `#7E0024`, rules `#A6A6A6`), on the existing 16.5 / 12 /
10.5 / 8 pt scale in Carlito. The attendant sheet inherits; it does not open a
palette. `DESIGN_SYSTEM.md` §3's rule that colour is never the only signal holds
because each row also reads `Vie` or `Dom`, so the sheet survives a black and
white photocopy.

### Sheet sharing becomes computed, not written down

Two programs share one face of paper only if all four tests pass:

```dart
class PrintAffinity {
  final ReplacementCadence replacement;  // test 1 - how often the PAPER is
                                         // replaced, which is not the type's
                                         // emission cadence: the noticeboard
                                         // is reprinted weekly from a monthly
                                         // program
  final Audience audience;     // test 2 - hand | noticeboard | distributed
  final RowAxis  axis;         // test 3 - meetingsOfMonth
}                              //          partsOfWeek
                               //          daysOfWeek

// `Cadence` (weekly | monthly) says how often a program is EMITTED.
// `ReplacementCadence` says how often the printed sheet is REPLACED.
// Keep them separate types: the weekly noticeboard is replaced every week
// from a program emitted once a month, and conflating the two would make it
// share a face with the monthly sheet.
```

Tests 1–3 are equality on those three fields; test 4 is `sheet_fit` at render
time: it fits without dropping below 10 pt or eating the margins. Shrinking the
type to make something fit is not saving paper, it is wasting it.

The verdicts stop being authored. "Monthly duties + S-140 → separate" falls out
on its own: different axis, and it does not fit.

### `sheet_fit` gains the rota case

Each stacked name costs roughly 4 mm; the monthly sheet takes about eight extra
lines before it reaches the footer. That is the threshold at which the engine
should offer to split across two faces or move to the card-per-meeting layout.
A numeric rule, in code, with a test.

### New document furniture

Neither exists in any Agora PDF today:

- Header with the date range and a **revision**: `Program.revision` (int).
- Footer with who to notify about changes:
  `Congregation.settings.changesContact`.

Without them two versions of the sheet circulate at once. The revision is bumped
**by hand** — inferring it would be inventing when somebody reprinted. What the
app does is count and prompt: "5 changes since rev. 1" beside the export button,
following the rule that a reprint is worth it from three changed assignments up.

### Layouts are per-type, not per-format

`buildLayout` returns structure, not widgets. `mwb-s140` keeps returning
`ProgramSchedule`; `attendants-av` returns a `RotaSheet`.
`program_document.dart` gains a branch per layout, not a conditional per type.

The three sheet formats explored in the design package — table by department,
card per meeting, weekly noticeboard — are **three layouts of one type**,
selectable by the congregation. Not three types.

## 8. First run

Derived from the onboarding, Jakob's Law, Miller's Law, peak-end, Zeigarnik and
feedback-pattern skills, against the real audience: an elder or ministerial
servant who makes the sheet by hand in Word today, has little patience for
configuration, and wants his sheet printed.

```
1. Congregation + field service groups     the structure they already have
2. People, inside their groups             import or quick entry
3. SHEET GENERATED FROM THE SEED -> PDF    <- peak, and the end of the session
4. Prune / rename / merge positions        from the sheet, in context
```

The findings that shaped it:

- **Jakob's Law**: the audience's mental model does not come from another app.
  It comes from how their congregation is already organised. Groups and
  publishers first.
- **Onboarding**: a blank catalogue is an empty state that defeats
  comprehension. Rejected.
- **Peak-end**: a setup wizard ends on a configuration screen — the worst
  possible ending. Rejected. The session ends on the printed sheet.
- **Miller**: 19 positions is roughly five times the realistic working-memory
  limit for chunks. They must be chunked by department: three chunks.
- **Zeigarnik**: at most two open loops surfaced at once.

Configuration is therefore **progressive and contextual**, triggered from an
already-printed sheet — merging audio and video happens by touching the two
columns, not in a settings screen. A congregation with one person on sound
reaches the PDF as fast as one with twelve attendants, and constraint 1 costs
nothing at first run.

## 9. Schema v7

Additive, non-destructive, no mandatory backfill.

```
+ Groups        id, congregationId, name, sortIndex        + SyncColumns
+ Positions     id, congregationId, programTypeId, key, name,
                department, minPerMeeting, maxPerMeeting, appliesTo,
                requiresPrivilege?, targetKind, rotation,
                active, sortIndex                          + SyncColumns

people      + groupId?  (FK Groups), groupRole, groupSortIndex
programs    + periodStart?, periodEnd?, revision
assignments + groupId?  (FK Groups)
```

`changesContact` goes into the congregation's `settingsJson`: JSON, so no
migration.

Existing `mwb-s140` programs have `periodStart` / `periodEnd` filled in from
`weekStart` by the migration (see the correction above); a row whose
`weekStart` was never resolved has no period to compute and stays null. Existing people keep `groupId` null, which the UI
shows as "no group".

The three-step ritual from `CLAUDE.md` applies in full: bump `schemaVersion` to
7, write the migration, then `schema dump`, `schema generate`,
`test/drift/migration_test.dart`.

## 10. Testing

| Test | What it pins |
|---|---|
| `migration_test` v6→v7 | no existing congregation loses anything |
| `meeting_calendar_test` | `meetingKey` as pure logic, no database |
| `conflict_test` | microphone 2 and chairman on 2026-08-09 across two programs must be reported. A real observed defect turned into a regression test |
| `autofill_test` | the August fixture: 116 assignments, zero clashes, load between 3 and 7 per person |
| `print_affinity_test` | the seven sheet-sharing verdicts, computed rather than written |
| `RotaSheet` golden | under fvm, on macOS, with the diff reviewed |

`test/i18n_guard_test.dart` already enforces `context.t` in widgets and needs no
extension.

## 11. Work plan

One phase at a time; the next does not open until the current one is finished.

```
Phase 0  Field service groups     enabler; no new program type yet
Phase 1  Registry + schema v7     mwb-s140 goes THROUGH the registry and the
                                  PDF comes out identical
Phase 2  Position catalogue       seeded preset + contextual pruning
Phase 3  attendants-av            buildSlots + department layout + PDF
Phase 4  Autofill engine          cascade + load + clash detection
Phase 5  Layouts B and C          card per meeting, noticeboard, PrintAffinity
```

**Phase 1 is the safety phase**, and it comes before any new program type on
purpose: putting S-140 through the registry without moving a pixel of the PDF is
what demonstrates the abstraction holds. If the goldens move, the abstraction is
wrong and we find out before building on it.

Done, per phase: `fvm flutter analyze` clean, `fvm flutter test` green, goldens
reviewed one by one, the screen-reader walk in `A11Y_MANUAL_PASS.md`, and — from
phase 3 on — **the sheet printed and used for a real month** before the next
phase opens.

**Where it stands (2026-12-13).** Phases 0–3 are done in code, and so is phase 4:
autofill proposes and writes only on acceptance, a clash is flagged on both
sides and asked about before any export. The real-month trial was not met for
phase 3 — the September to November sheets were made by hand, outside Agora —
so it runs for phases 3 and 4 together on **January 2027**, the first whole
month still ahead. Phase 5 does not open until that month and the
screen-reader walk are done.

## 12. Out of scope

- **Language groups.** A person belongs to one field service group here. A
  congregation needing a language group as well is a migration, accepted.
- **Group membership history.** Only the current group matters to autofill and
  to the cleaning rota. Dated membership is speculative; `PersonAbsences`
  already covers the dated case that exists.
- **A congregation inventing its own program type** (constraint 2).
- **Public talks, cleaning and meetings for field service as shipped types.**
  They are the reason the registry exists, but each is its own design once
  phase 3 has proven the shape.
- **`personId` linking from the picker**, still open from phase 2.

## 13. Known weakness

The 19-position catalogue rests on secondary sources. jw.org does not publish
*od* 119–120 or the S-288 security plan openly — this was checked, not assumed.
As a seed the congregation prunes, that is safe. As published policy it is not,
and no Agora surface may present it as such. The position names and the required
minimum vary from hall to hall, and the elders' current instructions win.

## 14. Sources

- *The Watchtower*, June 2026 study edition — "Benefit From the Field Service
  Group Arrangement": https://wol.jw.org/es/wol/d/r4/lp-s/2026444
- Watchtower Online Library — Attendants:
  https://wol.jw.org/es/wol/d/r4/lp-s/1200270573
- Watchtower Online Library — Security:
  https://wol.jw.org/es/wol/d/r4/lp-s/1200275145
- sws2apps/organized-app (MIT), v3.38.1: https://github.com/sws2apps/organized-app
- New World Scheduler — Assign Privileges and Duties:
  https://nwscheduler.com/how-to/members/assign-privileges-and-duties/
