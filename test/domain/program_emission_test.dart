// The two types have to agree about which meeting is which.
//
// `mwb-s140` stamps `ProgramContext.meetingKey` on every slot it builds and
// the rota stamps its own meeting's key, so the only thing that can make a
// brother booked twice visible is the two of them deriving the same string
// for the same meeting. Until now nothing did: the dashboard handed a weekly
// program both of its week's meetings, so `meetingKey` came back null and
// every S-140 slot carried nothing.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_emission.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week.dart';
import 'package:agora/models/week_type.dart';
import 'package:flutter_test/flutter_test.dart';

/// Friday midweek, Sunday weekend: the congregation the design package's
/// computed month was built for.
const _friday = CongregationSettings(midweekDay: 4, weekendDay: 6);

/// The same congregation after it moved the midweek meeting to Tuesday.
const _tuesday = CongregationSettings(midweekDay: 1, weekendDay: 6);

Week _week() => Week(
  date: '3-9 DE AGOSTO',
  weekStart: '2026-08-03',
  reading: 'JEREMÍAS 26-28',
  openingSong: '77',
  middleSong: '16',
  closingSong: '71',
  parts: const [
    Part(section: Section.treasures, number: 1, title: 'Tesoro', minutes: 10),
    Part(section: Section.ministry, number: 2, title: 'Empiece', minutes: 3),
    Part(section: Section.christianLife, number: 3, title: 'EBC', minutes: 30),
  ],
);

Position _post(PositionSeed seed) => Position(
  id: 'pos-${seed.key}',
  congregationId: 'c1',
  programTypeId: ProgramTypeIds.attendantsAv,
  key: seed.key,
  department: seed.department.key,
  sortIndex: seed.sortIndex,
  minPerMeeting: seed.minPerMeeting,
  maxPerMeeting: seed.maxPerMeeting,
  appliesTo: seed.appliesTo,
  requiresPrivilege: seed.requiresPrivilege,
  targetKind: seed.target,
  rotation: seed.rotation,
  createdAt: DateTime.utc(2026, 7, 1),
  updatedAt: DateTime.utc(2026, 7, 1),
);

List<Position> _rotaCatalogue() => [
  for (final seed in const AttendantsAvType().catalogSeed) _post(seed),
];

/// The S-140 of the week beginning Monday 3 August 2026.
List<ProgramSlot> _weekSlots(CongregationSettings settings) {
  final definition = programTypes.resolve(ProgramTypeIds.mwbS140)!;
  return definition.buildSlots(
    programContextFor(
      definition: definition,
      programId: 'week-1',
      anchorDate: '2026-08-03',
      weekType: WeekType.normal,
      settings: settings,
      content: _week(),
      startMinutes: 19 * 60,
      durationMinutes: 105,
    ),
  );
}

/// The rota of August 2026, which covers that same week.
List<ProgramSlot> _monthSlots(CongregationSettings settings) {
  final definition = programTypes.resolve(ProgramTypeIds.attendantsAv)!;
  return definition.buildSlots(
    programContextFor(
      definition: definition,
      programId: 'rota-1',
      anchorDate: '2026-08-01',
      weekType: WeekType.normal,
      settings: settings,
      positions: _rotaCatalogue(),
    ),
  );
}

void main() {
  group('a weekly emission is handed one meeting', () {
    test('its own, and not the two its week contains', () {
      final definition = programTypes.resolve(ProgramTypeIds.mwbS140)!;
      final context = programContextFor(
        definition: definition,
        programId: 'week-1',
        anchorDate: '2026-08-03',
        weekType: WeekType.normal,
        settings: _friday,
        content: _week(),
      );

      expect(context.meetings.length, 1);
      expect(context.meetings.single.kind, MeetingKind.midweek);
      expect(context.meetingKey, '2026-08-07|midweek');
    });

    test('every slot carries it', () {
      final slots = _weekSlots(_friday);

      expect(slots, isNotEmpty);
      expect(slots.map((s) => s.meetingKey).toSet(), {
        '2026-08-07|midweek',
      }, reason: 'a null key here is the defect this task exists to close');
    });

    test('unusable settings leave it null rather than guessing', () {
      final definition = programTypes.resolve(ProgramTypeIds.mwbS140)!;
      final context = programContextFor(
        definition: definition,
        programId: 'week-1',
        anchorDate: '',
        weekType: WeekType.normal,
        settings: _friday,
        content: _week(),
      );

      expect(context.meetings, isEmpty);
      expect(context.meetingKey, isNull);
    });
  });

  group('a monthly emission is handed its whole month', () {
    test('August 2026 is nine meetings', () {
      final definition = programTypes.resolve(ProgramTypeIds.attendantsAv)!;
      final context = programContextFor(
        definition: definition,
        programId: 'rota-1',
        anchorDate: '2026-08-01',
        weekType: WeekType.normal,
        settings: _friday,
        positions: _rotaCatalogue(),
      );

      expect(context.meetings.length, 9);
      // Several meetings, so no single key can name the emission.
      expect(context.meetingKey, isNull);
    });
  });

  group('the two types agree on the meeting they share', () {
    test('the S-140 week and the rota month meet on one key', () {
      final weekKeys = _weekSlots(_friday).map((s) => s.meetingKey).toSet();
      final monthKeys = _monthSlots(_friday).map((s) => s.meetingKey).toSet();

      expect(weekKeys, {'2026-08-07|midweek'});
      expect(monthKeys.intersection(weekKeys), {
        '2026-08-07|midweek',
      }, reason: 'the key is the whole seam phase 4 resolves clashes through');
    });

    test('moving the midweek day moves both sides together', () {
      final weekKeys = _weekSlots(_tuesday).map((s) => s.meetingKey).toSet();
      final monthKeys = _monthSlots(_tuesday).map((s) => s.meetingKey).toSet();

      expect(weekKeys, {'2026-08-04|midweek'});
      expect(monthKeys, contains('2026-08-04|midweek'));
      expect(monthKeys, isNot(contains('2026-08-07|midweek')));
      expect(monthKeys.intersection(weekKeys), {'2026-08-04|midweek'});
    });
  });
}
