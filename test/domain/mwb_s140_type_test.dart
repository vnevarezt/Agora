// The whole point of phase 1: putting mwb-s140 behind the interface must not
// change what it produces. The sheet regression net proves the PDF does not
// move given a schedule; this proves the schedule the registry hands over is
// the one `buildSchedule` has always returned.

import 'package:agora/domain/mwb_s140_type.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/domain/schedule_rules.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week.dart';
import 'package:agora/models/week_type.dart';
import 'package:flutter_test/flutter_test.dart';

const _type = MwbS140Type();

Week _week() => Week(
  date: '3-9 DE AGOSTO',
  weekStart: '2026-08-03',
  reading: 'JEREMÍAS 26-28',
  openingSong: '77',
  middleSong: '16',
  closingSong: '71',
  parts: const [
    Part(section: Section.treasures, number: 1, title: 'Tesoro', minutes: 10),
    Part(section: Section.treasures, number: 2, title: 'Perlas', minutes: 10),
    Part(section: Section.treasures, number: 3, title: 'Lectura', minutes: 4),
    Part(section: Section.ministry, number: 4, title: 'Empiece', minutes: 3),
    Part(
      section: Section.ministry,
      number: 5,
      title: 'Explique',
      minutes: 5,
      isTalk: true,
    ),
    Part(
      section: Section.christianLife,
      number: 6,
      title: 'Necesidades',
      minutes: 15,
    ),
    Part(section: Section.christianLife, number: 7, title: 'EBC', minutes: 30),
  ],
);

ProgramContext _context({
  WeekType weekType = WeekType.normal,
  int startMinutes = 18 * 60 + 30,
  int durationMinutes = 105,
  Object? content,
  String anchorDate = '2026-08-03',
  List<MeetingOccurrence> meetings = const [],
}) => ProgramContext(
  programId: 'pg1',
  anchorDate: anchorDate,
  weekType: weekType,
  content: content ?? _week(),
  startMinutes: startMinutes,
  durationMinutes: durationMinutes,
  auxRoom: false,
  meetings: meetings,
);

void _expectSameSchedule(ProgramSchedule actual, ProgramSchedule expected) {
  expect(actual.actualMinutes, expected.actualMinutes);
  expect(actual.rows.length, expected.rows.length);
  for (var i = 0; i < expected.rows.length; i++) {
    final a = actual.rows[i];
    final e = expected.rows[i];
    expect(a.id, e.id);
    expect(a.time, e.time);
    expect(a.kind, e.kind);
    expect(a.title, e.title);
    expect(a.songNumber, e.songNumber);
    expect(a.minutes, e.minutes);
    expect(a.titleOverride, e.titleOverride);
    expect(a.role, e.role);
    expect(a.slots, e.slots);
    expect(a.auxSlots, e.auxSlots);
    expect(a.auxEligible, e.auxEligible);
  }
  // The block split is part of the layout, not just the row order.
  expect(actual.opening.map((r) => r.id), expected.opening.map((r) => r.id));
  expect(
    actual.treasures.map((r) => r.id),
    expected.treasures.map((r) => r.id),
  );
  expect(actual.ministry.map((r) => r.id), expected.ministry.map((r) => r.id));
  expect(
    actual.christianLife.map((r) => r.id),
    expected.christianLife.map((r) => r.id),
  );
}

void main() {
  group('buildLayout is buildSchedule', () {
    for (final start in [18 * 60, 18 * 60 + 30, 19 * 60]) {
      for (final duration in [100, 105, 110]) {
        for (final weekType in [
          WeekType.normal,
          WeekType.circuitOverseerVisit,
        ]) {
          test('$start/$duration/${weekType.name}', () {
            final layout =
                _type.buildLayout(
                      _context(
                        startMinutes: start,
                        durationMinutes: duration,
                        weekType: weekType,
                      ),
                    )
                    as ScheduleLayout;

            _expectSameSchedule(
              layout.schedule,
              buildSchedule(
                _week(),
                start,
                duration,
                circuitOverseer: weekType == WeekType.circuitOverseerVisit,
              ),
            );
          });
        }
      }
    }

    // Every other week type leaves the rows alone, exactly as the bool the
    // editor used to pass did.
    test('a week type that is not the visit builds the normal schedule', () {
      final assembly =
          _type.buildLayout(_context(weekType: WeekType.assembly))
              as ScheduleLayout;

      _expectSameSchedule(
        assembly.schedule,
        buildSchedule(_week(), 18 * 60 + 30, 105),
      );
    });

    test(
      'content that is not a Week is a programming error, not a blank sheet',
      () {
        expect(
          () => _type.buildLayout(_context(content: 'not a week')),
          throwsArgumentError,
        );
      },
    );
  });

  group('buildSlots', () {
    test('every row slot becomes a slot, plus the chairman', () {
      final schedule = buildSchedule(_week(), 18 * 60 + 30, 105);
      final slots = _type.buildSlots(_context());

      final expected =
          1 + schedule.rows.fold<int>(0, (n, r) => n + (r.slots > 0 ? 1 : 0));
      expect(slots.where((s) => s.hall == Hall.main).length, expected);
    });

    test('the chairman comes first and has no row', () {
      final slots = _type.buildSlots(_context());
      expect(slots.first.slotKey, chairmanSlotKey);
      expect(slots.first.positionKey, positionChairman);
      expect(slots.first.capacityMax, 1);
    });

    // ProgramRow.id has always been the slot key, and it stays the whole key:
    // the hall rides beside it, the way `assignments` stores the pair.
    test('an aux-eligible row yields a second slot in the other hall', () {
      final pair = _type
          .buildSlots(_context())
          .where((s) => s.slotKey == 'te2')
          .toList();

      expect(pair.map((s) => s.hall), [Hall.main, Hall.aux]);
      expect(pair.map((s) => s.positionKey).toSet(), hasLength(1));
    });

    test('the student pair holds two names and is usable with one', () {
      final pair = _type
          .buildSlots(_context())
          .firstWhere((s) => s.positionKey == positionStudentAssistant);

      expect(pair.capacityMin, 1);
      expect(pair.capacityMax, 2);
    });

    test('the overseer talk is one speaker, not a conductor and a reader', () {
      final slots = _type.buildSlots(
        _context(weekType: WeekType.circuitOverseerVisit),
      );
      final talk = slots.where((s) => s.positionKey == positionSpeaker);

      expect(talk.length, 1);
      expect(talk.single.capacityMax, 1);
      expect(
        slots.any((s) => s.positionKey == positionConductorReader),
        isFalse,
      );
    });

    test('the meeting key rides on every slot', () {
      final slots = _type.buildSlots(
        _context(
          meetings: [
            MeetingOccurrence(DateTime.utc(2026, 8, 4), MeetingKind.midweek),
          ],
        ),
      );
      expect(slots.every((s) => s.meetingKey == '2026-08-04|midweek'), isTrue);
    });

    test('a week handed no meeting stamps no key', () {
      // The context derives the key from the meetings it was handed, so a
      // caller that could not resolve them leaves the slots unkeyed rather
      // than pointing them at a day nobody met.
      expect(
        _type.buildSlots(_context()).every((s) => s.meetingKey == null),
        isTrue,
      );
    });

    // The dashboard counts chairman + row.slots + row.auxSlots. The slots have
    // to add up to the same number or the progress meters move.
    test('the capacities add up to what the dashboard counts', () {
      final schedule = buildSchedule(_week(), 18 * 60 + 30, 105);
      final slots = _type.buildSlots(_context());

      var base = 1;
      var aux = 0;
      for (final r in schedule.rows) {
        base += r.slots;
        aux += r.auxSlots;
      }

      expect(
        slots
            .where((s) => s.hall == Hall.main)
            .fold<int>(0, (n, s) => n + s.capacityMax),
        base,
      );
      expect(
        slots
            .where((s) => s.hall == Hall.aux)
            .fold<int>(0, (n, s) => n + s.capacityMax),
        aux,
      );
    });
  });

  group('periodOf', () {
    test('a week runs Monday through Sunday', () {
      final period = _type.periodOf(_context())!;
      expect(period.start, DateTime(2026, 8, 3));
      expect(period.end, DateTime(2026, 8, 9));
      expect(period.days, 7);
    });

    test('a week whose start was never resolved has no period', () {
      expect(_type.periodOf(_context(anchorDate: '')), isNull);
    });
  });

  group('the registry', () {
    test('resolves the stored id to this type', () {
      expect(programTypes.resolve(ProgramTypeIds.mwbS140), isA<MwbS140Type>());
    });

    test('a type this build has never heard of resolves to nothing', () {
      expect(programTypes.resolve('cleaning-rota'), isNull);
    });

    test('it is weekly, and its sheet is replaced weekly', () {
      expect(_type.cadence, Cadence.weekly);
      expect(_type.printAffinity.replacement, ReplacementCadence.weekly);
      expect(_type.printAffinity.rowAxis, PrintRowAxis.time);
    });
  });
}
