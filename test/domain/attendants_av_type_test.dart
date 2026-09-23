// The seed of `attendants-av`, before it emits any slot. What is checkable at
// this point is the catalogue itself: the sixteen posts of the source
// catalogue, their departments, and the invariants phase 2 proved a seed can
// break silently — a duplicate key, a label read out of the sheet's block
// instead of the catalogue's, a privilege nobody published.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:flutter_test/flutter_test.dart';

const _type = AttendantsAvType();

ProgramContext _context({String anchorDate = '2026-08-01'}) => ProgramContext(
  programId: 'pg1',
  anchorDate: anchorDate,
  weekType: WeekType.normal,
  content: null,
  startMinutes: 19 * 60 + 30,
  durationMinutes: 105,
  auxRoom: false,
);

// Friday midweek, Sunday weekend, which is the congregation the design
// package's computed month was built for.
const _settings = CongregationSettings(midweekDay: 4, weekendDay: 6);

/// August 2026: five Sundays and four Fridays, the nine meetings
/// `generadores/month.json` fills.
List<MeetingOccurrence> _august() => meetingsBetween(
  DateTime.utc(2026, 8, 1),
  DateTime.utc(2026, 8, 31),
  _settings,
);

/// A catalogue as seeding leaves it: one row per seeded post, all alive.
Position _post(
  PositionSeed seed, {
  bool active = true,
  String? name,
  int? minPerMeeting,
  int? maxPerMeeting,
  String? programTypeId,
}) => Position(
  id: 'pos-${seed.key}',
  congregationId: 'c1',
  programTypeId: programTypeId ?? ProgramTypeIds.attendantsAv,
  key: seed.key,
  name: name,
  department: seed.department.key,
  sortIndex: seed.sortIndex,
  minPerMeeting: minPerMeeting ?? seed.minPerMeeting,
  maxPerMeeting: maxPerMeeting ?? seed.maxPerMeeting,
  appliesTo: seed.appliesTo,
  requiresPrivilege: seed.requiresPrivilege,
  targetKind: seed.target,
  rotation: seed.rotation,
  active: active,
  createdAt: DateTime.utc(2026, 7, 1),
  updatedAt: DateTime.utc(2026, 7, 1),
);

List<Position> _catalogue({Set<String> pruned = const {}}) => [
  for (final seed in _type.catalogSeed)
    _post(seed, active: !pruned.contains(seed.key)),
];

ProgramContext _month({
  List<MeetingOccurrence>? meetings,
  List<Position>? positions,
}) => ProgramContext(
  programId: 'pg1',
  anchorDate: '2026-08-01',
  weekType: WeekType.normal,
  content: null,
  startMinutes: 19 * 60 + 30,
  durationMinutes: 105,
  auxRoom: false,
  meetings: meetings ?? _august(),
  positions: positions ?? _catalogue(),
);

void main() {
  final seed = _type.catalogSeed;
  final byKey = {for (final s in seed) s.key: s};

  group('the catalogue seed', () {
    test('is the sixteen posts of the source catalogue', () {
      expect(seed, hasLength(16));
    });

    test('no post is seeded twice', () {
      expect(byKey, hasLength(seed.length));
    });

    test('is chunked into the three departments the sheet prints', () {
      final byDepartment = <String, int>{};
      for (final post in seed) {
        byDepartment[post.department.key] =
            (byDepartment[post.department.key] ?? 0) + 1;
      }

      expect(byDepartment, {
        attendantsDepartment.key: 4,
        audioVideoDepartment.key: 6,
        weekendDepartment.key: 6,
      });
    });

    test('sortIndex orders the whole catalogue without ties', () {
      final indices = seed.map((p) => p.sortIndex).toList();

      expect(indices.toSet(), hasLength(indices.length));
      // sortIndex is per congregation and type, not per department: the
      // settings card reindexes the full list, so two departments sharing an
      // index would collide the first time a post is moved.
      expect(indices, List.generate(seed.length, (i) => i));
    });

    test('the weekend department is the only one restricted to a meeting', () {
      for (final post in seed) {
        final expected = post.department.key == weekendDepartment.key
            ? PositionAppliesTo.weekend
            : PositionAppliesTo.both;
        expect(post.appliesTo, expected, reason: post.key);
      }
    });

    test('an attendant covers both meetings and a weekend post does not', () {
      final entrance = byKey[positionEntranceAttendant]!;
      expect(entrance.appliesTo.covers(MeetingKind.midweek), isTrue);
      expect(entrance.appliesTo.covers(MeetingKind.weekend), isTrue);

      final chairman = byKey[positionWeekendChairman]!;
      expect(chairman.appliesTo.covers(MeetingKind.midweek), isFalse);
      expect(chairman.appliesTo.covers(MeetingKind.weekend), isTrue);
    });

    test('only entrance and auditorium stack more than one name', () {
      for (final post in seed) {
        final stacks =
            post.key == positionEntranceAttendant ||
            post.key == positionAuditoriumAttendant;
        expect(post.minPerMeeting, 1, reason: post.key);
        expect(post.maxPerMeeting, stacks ? 3 : 1, reason: post.key);
      }
    });

    test('no post fixes a privilege nobody published', () {
      for (final post in seed) {
        expect(post.requiresPrivilege, isNull, reason: post.key);
      }
    });

    test('every post is filled by a person, none by a group', () {
      // The cleaning rota is the one assigned by group, and it is a separate
      // program: a group target appearing here means its strip was folded
      // into this catalogue by mistake.
      for (final post in seed) {
        expect(post.target, SlotTarget.person, reason: post.key);
      }
    });

    test('labels are catalogue names, not the sheet row prefixes', () {
      for (final locale in AppLocale.values) {
        final t = locale.buildSync();
        for (final post in seed) {
          final label = post.label(t);
          expect(label, isNotEmpty, reason: '${post.key} in ${locale.name}');
          expect(
            label.endsWith(':'),
            isFalse,
            reason: '${post.key} in ${locale.name} is a sheet prefix',
          );
        }
        for (final department in [
          attendantsDepartment,
          audioVideoDepartment,
          weekendDepartment,
        ]) {
          expect(
            department.label(t),
            isNotEmpty,
            reason: '${department.key} in ${locale.name}',
          );
        }
      }
    });

    test('no key collides with another post of the same type', () {
      // Keys are stored, and the catalogue is keyed by (congregation, type,
      // key). A collision inside one type would silently merge two posts.
      expect(
        byKey.keys,
        containsAll(<String>[
          positionEntranceAttendant,
          positionAuditoriumAttendant,
          positionParkingAttendant,
          positionSecurity,
          positionSound,
          positionVideo,
          positionMicrophone1,
          positionMicrophone2,
          positionPlatform,
          positionVideoConference,
          positionWeekendChairman,
          positionOpeningPrayer,
          positionPublicTalkSpeaker,
          positionWatchtowerConductor,
          positionWatchtowerReader,
          positionClosingPrayer,
        ]),
      );
    });
  });

  group('periodOf', () {
    test('a month runs from its first day to its last', () {
      final period = _type.periodOf(_context())!;

      expect(period.start, DateTime.utc(2026, 8, 1));
      expect(period.end, DateTime.utc(2026, 8, 31));
      expect(period.days, 31);
    });

    test('an anchor inside the month still covers the whole month', () {
      final period = _type.periodOf(_context(anchorDate: '2026-08-17'))!;

      expect(period.start, DateTime.utc(2026, 8, 1));
      expect(period.end, DateTime.utc(2026, 8, 31));
    });

    test('February is read off the calendar, not a table', () {
      expect(_type.periodOf(_context(anchorDate: '2028-02-09'))!.days, 29);
      expect(_type.periodOf(_context(anchorDate: '2027-02-09'))!.days, 28);
    });

    test('December does not roll into month thirteen', () {
      final period = _type.periodOf(_context(anchorDate: '2026-12-05'))!;

      expect(period.end, DateTime.utc(2026, 12, 31));
    });

    test('a program whose date was never resolved has no period', () {
      expect(_type.periodOf(_context(anchorDate: '')), isNull);
      expect(_type.periodOf(_context(anchorDate: '2026-13-01')), isNull);
    });
  });

  group('the registry', () {
    test('resolves the stored id to this type', () {
      expect(
        programTypes.resolve(ProgramTypeIds.attendantsAv),
        isA<AttendantsAvType>(),
      );
    });

    test('it is monthly, and its sheet is replaced monthly', () {
      expect(_type.cadence, Cadence.monthly);
      expect(_type.printAffinity.replacement, ReplacementCadence.monthly);
      expect(_type.printAffinity.audience, PrintAudience.congregation);
    });

    test('its rows are meetings, which is not the S-140 axis', () {
      // The paper guide's third test: a sheet whose rows are the meetings of
      // a month does not share paper with one whose rows are the parts of a
      // week.
      expect(_type.printAffinity.rowAxis, PrintRowAxis.meeting);
      expect(
        programTypes.resolve(ProgramTypeIds.mwbS140)!.printAffinity.rowAxis,
        isNot(PrintRowAxis.meeting),
      );
    });

    test('registering a second type did not shadow the first', () {
      expect(programTypes.all, hasLength(2));
      expect(programTypes.knows(ProgramTypeIds.mwbS140), isTrue);
      expect(programTypes.knows(ProgramTypeIds.attendantsAv), isTrue);
    });

    test('a duplicate id is still refused at construction', () {
      expect(
        () =>
            ProgramTypeRegistry(const [AttendantsAvType(), AttendantsAvType()]),
        throwsArgumentError,
      );
    });
  });

  group('buildSlots over a month', () {
    test('August is nine meetings and every one of them carries slots', () {
      final slots = _type.buildSlots(_month());
      final keys = slots.map((s) => s.meetingKey).toSet();

      expect(_august(), hasLength(9));
      expect(keys, hasLength(9));
      expect(keys, contains('2026-08-02|weekend'));
      expect(keys, contains('2026-08-07|midweek'));
      expect(keys, contains('2026-08-30|weekend'));
    });

    test('a month with five midweek meetings carries five of them', () {
      // January 2026 opens on a Thursday, so it holds five Fridays. The count
      // is the month's, never four-because-a-month-has-four-weeks.
      final january = meetingsBetween(
        DateTime.utc(2026, 1, 1),
        DateTime.utc(2026, 1, 31),
        _settings,
      );
      final slots = _type.buildSlots(_month(meetings: january));
      final midweek = slots
          .where((s) => s.meetingKey!.endsWith('|midweek'))
          .map((s) => s.meetingKey)
          .toSet();

      expect(midweek, hasLength(5));
    });

    test('a weekend post gets no slot on a midweek meeting', () {
      final slots = _type.buildSlots(_month());
      final chairman = slots.where(
        (s) => s.positionKey == positionWeekendChairman,
      );

      expect(chairman, hasLength(5));
      expect(chairman.every((s) => s.meetingKey!.endsWith('|weekend')), isTrue);
    });

    test('an attendant gets a slot at every meeting of the month', () {
      final slots = _type.buildSlots(_month());

      expect(
        slots.where((s) => s.positionKey == positionEntranceAttendant),
        hasLength(9),
      );
    });

    test('the whole month is four midweek rows and five weekend ones', () {
      final slots = _type.buildSlots(_month());
      // Ten posts cover both meetings, six only the weekend.
      expect(slots, hasLength(4 * 10 + 5 * 16));
    });

    test('a pruned post yields no slot, and un-pruning brings it back', () {
      final without = _type.buildSlots(
        _month(positions: _catalogue(pruned: {positionSecurity})),
      );
      final with_ = _type.buildSlots(_month());

      expect(without.where((s) => s.positionKey == positionSecurity), isEmpty);
      // The post covers both meetings, so restoring it is worth nine slots.
      expect(with_.length - without.length, 9);
    });

    test('a tombstoned row is not a pruned one and still yields nothing', () {
      final positions = [
        for (final seed in _type.catalogSeed)
          if (seed.key == positionParkingAttendant)
            _post(seed).copyWith(deletedAt: DateTime.utc(2026, 7, 2))
          else
            _post(seed),
      ];

      expect(
        _type
            .buildSlots(_month(positions: positions))
            .where((s) => s.positionKey == positionParkingAttendant),
        isEmpty,
      );
    });

    test('capacity comes from the congregation row, not from the seed', () {
      final positions = [
        for (final seed in _type.catalogSeed)
          if (seed.key == positionEntranceAttendant)
            _post(seed, minPerMeeting: 2, maxPerMeeting: 2)
          else
            _post(seed),
      ];
      final entrance = _type
          .buildSlots(_month(positions: positions))
          .firstWhere((s) => s.positionKey == positionEntranceAttendant);

      expect(entrance.capacityMin, 2);
      expect(entrance.capacityMax, 2);
    });

    test('another type\'s catalogue is not printed as rota columns', () {
      final positions = [
        for (final seed in _type.catalogSeed)
          _post(seed, programTypeId: ProgramTypeIds.mwbS140),
      ];

      expect(_type.buildSlots(_month(positions: positions)), isEmpty);
    });

    test('a slot key is unique across the whole month', () {
      final slots = _type.buildSlots(_month());
      final keys = slots.map((s) => (s.slotKey, s.hall)).toSet();

      expect(keys, hasLength(slots.length));
    });

    test('the slot key is the meeting and the post, in that order', () {
      final slots = _type.buildSlots(_month());
      final first = slots.first;

      expect(first.slotKey, rotaSlotKey(first.meetingKey!, first.positionKey));
      expect(first.slotKey, startsWith(first.meetingKey!));
    });

    test('a month whose meetings could not be resolved has no slots', () {
      expect(_type.buildSlots(_month(meetings: const [])), isEmpty);
    });

    test('an empty catalogue is no slots rather than the seed', () {
      // The seed is a starting point for a congregation's catalogue, never a
      // fallback for one: printing it would put back posts somebody removed.
      expect(_type.buildSlots(_month(positions: const [])), isEmpty);
    });
  });

  group('buildLayout', () {
    test('the bands are the three departments, in catalogue order', () {
      final layout = _type.buildLayout(_month()) as RotaLayout;

      expect(layout.bands.map((b) => b.departmentKey), [
        attendantsDepartment.key,
        audioVideoDepartment.key,
        weekendDepartment.key,
      ]);
      expect(layout.bands.map((b) => b.columns.length), [4, 6, 6]);
    });

    test('the rows are the meetings of the month, in date order', () {
      final layout = _type.buildLayout(_month()) as RotaLayout;

      expect(layout.meetings, hasLength(9));
      expect(layout.meetings.first.key, '2026-08-02|weekend');
      expect(layout.meetings.last.key, '2026-08-30|weekend');
      expect(layout.meetings[1].kind, MeetingKind.midweek);
    });

    test('a column carries the name only once the congregation renamed it', () {
      final positions = [
        for (final seed in _type.catalogSeed)
          if (seed.key == positionSound)
            _post(seed, name: 'Consola')
          else
            _post(seed),
      ];
      final layout =
          _type.buildLayout(_month(positions: positions)) as RotaLayout;
      final columns = layout.bands
          .firstWhere((b) => b.departmentKey == audioVideoDepartment.key)
          .columns;

      expect(
        columns.firstWhere((c) => c.positionKey == positionSound).name,
        'Consola',
      );
      expect(
        columns.firstWhere((c) => c.positionKey == positionVideo).name,
        isNull,
      );
    });

    test('a pruned post loses its column, not just its cells', () {
      final layout =
          _type.buildLayout(
                _month(positions: _catalogue(pruned: {positionSecurity})),
              )
              as RotaLayout;
      final attendants = layout.bands.firstWhere(
        (b) => b.departmentKey == attendantsDepartment.key,
      );

      expect(attendants.columns, hasLength(3));
      expect(
        attendants.columns.map((c) => c.positionKey),
        isNot(contains(positionSecurity)),
      );
    });

    test('a weekend column keeps its place on a midweek row', () {
      // The table stays rectangular: the column says which meetings it
      // covers, and the renderer prints an empty cell rather than dropping it.
      final layout = _type.buildLayout(_month()) as RotaLayout;
      final weekend = layout.bands.firstWhere(
        (b) => b.departmentKey == weekendDepartment.key,
      );

      expect(
        weekend.columns.every((c) => c.appliesTo == PositionAppliesTo.weekend),
        isTrue,
      );
    });
  });

  group('what the sheet resolves from ids alone', () {
    // The PDF is built in a background isolate: only plain data crosses, so
    // the label and the colour of a column have to be findable from the type
    // id and the stored key.
    test('a seed is found by its type and key', () {
      expect(
        seedOf(ProgramTypeIds.attendantsAv, positionSound)?.key,
        positionSound,
      );
      expect(seedOf(ProgramTypeIds.attendantsAv, 'no-such-post'), isNull);
      expect(seedOf('cleaning-rota', positionSound), isNull);
    });

    test('a department is found by its stored key', () {
      expect(
        departmentOf(
          ProgramTypeIds.attendantsAv,
          audioVideoDepartment.key,
        )?.key,
        audioVideoDepartment.key,
      );
      expect(departmentOf(ProgramTypeIds.attendantsAv, 'gone'), isNull);
    });

    test('a department keeps its place when another is pruned away', () {
      // The sheet colours a band by this order. Colouring by the band's
      // position on the page instead would recolour every band after a
      // department the congregation stopped using, and a reader finds their
      // department by that colour from across the hall.
      expect(
        departmentOrderOf(
          ProgramTypeIds.attendantsAv,
          attendantsDepartment.key,
        ),
        0,
      );
      expect(
        departmentOrderOf(
          ProgramTypeIds.attendantsAv,
          audioVideoDepartment.key,
        ),
        1,
      );
      expect(
        departmentOrderOf(ProgramTypeIds.attendantsAv, weekendDepartment.key),
        2,
      );
      expect(departmentOrderOf(ProgramTypeIds.attendantsAv, 'gone'), -1);
    });
  });
}
