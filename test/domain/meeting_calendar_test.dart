// The meeting key is the anchor two different programs share when they land on
// the same meeting. It exists because an audit of a real printed sheet found
// the same brother down as microphone 2 and as chairman on Sunday 9 August:
// two programs, one meeting, and no per-program validation can see it.

import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:flutter_test/flutter_test.dart';

const _settings = CongregationSettings(); // Tuesday midweek, Sunday weekend

void main() {
  group('meetingKeyFor', () {
    test('midweek lands on the configured weekday of that week', () {
      expect(
        meetingKeyFor('2026-08-03', MeetingKind.midweek, _settings),
        '2026-08-04|midweek',
      );
    });

    test('weekend lands on the Sunday that closes the same week', () {
      expect(
        meetingKeyFor('2026-08-03', MeetingKind.weekend, _settings),
        '2026-08-09|weekend',
      );
    });

    test('a Monday midweek meeting lands on the week start itself', () {
      const monday = CongregationSettings(midweekDay: 0);
      expect(
        meetingKeyFor('2026-08-03', MeetingKind.midweek, monday),
        '2026-08-03|midweek',
      );
    });

    test('a Saturday weekend meeting stays inside the week', () {
      const saturday = CongregationSettings(weekendDay: 5);
      expect(
        meetingKeyFor('2026-08-03', MeetingKind.weekend, saturday),
        '2026-08-08|weekend',
      );
    });

    test('a week that spans a month end rolls into the next month', () {
      expect(
        meetingKeyFor('2026-06-29', MeetingKind.weekend, _settings),
        '2026-07-05|weekend',
      );
    });

    test('a week that spans a year end rolls into the next year', () {
      expect(
        meetingKeyFor('2026-12-28', MeetingKind.weekend, _settings),
        '2027-01-03|weekend',
      );
    });

    // Adding days to a LOCAL DateTime can cross a DST boundary and land on
    // 23:00 the day before, which corrupts the day of month. The two dates
    // below are DST transitions in some zones and ordinary Sundays in others,
    // so they alone would prove nothing on a machine that never shifts —
    // asserting the arithmetic happens in UTC is what makes the guard fail
    // everywhere if it is removed.
    test('the week is counted in UTC, so no DST shift can move a day', () {
      expect(
        meetingDateFor('2026-03-23', MeetingKind.weekend, _settings)?.isUtc,
        isTrue,
      );
      expect(
        meetingKeyFor('2026-03-23', MeetingKind.weekend, _settings),
        '2026-03-29|weekend',
      );
      expect(
        meetingKeyFor('2026-10-19', MeetingKind.weekend, _settings),
        '2026-10-25|weekend',
      );
    });

    test('the two meetings of one week are different keys', () {
      expect(
        meetingKeyFor('2026-08-03', MeetingKind.midweek, _settings),
        isNot(meetingKeyFor('2026-08-03', MeetingKind.weekend, _settings)),
      );
    });

    // The whole point: two program types on the same meeting agree here.
    test('two programs on the same meeting derive the same key', () {
      final a = meetingKeyFor('2026-08-03', MeetingKind.weekend, _settings);
      final b = meetingKeyFor('2026-08-03', MeetingKind.weekend, _settings);
      expect(a, b);
      expect(a, isNotNull);
    });

    test('an unusable week start has no key', () {
      expect(meetingKeyFor('', MeetingKind.midweek, _settings), isNull);
      expect(
        meetingKeyFor('not-a-date', MeetingKind.midweek, _settings),
        isNull,
      );
      expect(meetingKeyFor('2026-08', MeetingKind.midweek, _settings), isNull);
    });

    // Settings parsed from JSON are range-checked, but one built in code is
    // not. A key pointing at the wrong day is worse than no key at all.
    test('a weekday outside 0..6 has no key', () {
      expect(
        meetingKeyFor(
          '2026-08-03',
          MeetingKind.midweek,
          const CongregationSettings(midweekDay: 7),
        ),
        isNull,
      );
      expect(
        meetingKeyFor(
          '2026-08-03',
          MeetingKind.weekend,
          const CongregationSettings(weekendDay: -1),
        ),
        isNull,
      );
    });
  });

  group('meetingKeyOn', () {
    test('formats an explicit date', () {
      expect(
        meetingKeyOn(DateTime.utc(2026, 8, 9), MeetingKind.weekend),
        '2026-08-09|weekend',
      );
    });

    test('pads single-digit months and days', () {
      expect(
        meetingKeyOn(DateTime.utc(2026, 1, 5), MeetingKind.midweek),
        '2026-01-05|midweek',
      );
    });
  });

  group('parseMeetingKey', () {
    test('round-trips what meetingKeyOn produced', () {
      final key = meetingKeyOn(DateTime.utc(2026, 8, 9), MeetingKind.weekend);
      final parsed = parseMeetingKey(key);

      expect(parsed?.date, '2026-08-09');
      expect(parsed?.kind, MeetingKind.weekend);
    });

    test('rejects anything it did not produce', () {
      expect(parseMeetingKey(''), isNull);
      expect(parseMeetingKey('2026-08-09'), isNull);
      expect(parseMeetingKey('2026-08-09|assembly'), isNull);
      expect(parseMeetingKey('nope|weekend'), isNull);
      expect(parseMeetingKey('2026-08-09|weekend|extra'), isNull);
    });
  });

  group('meetingsBetween', () {
    // Friday midweek, Sunday weekend: the congregation the design package's
    // computed month was built for.
    const friday = CongregationSettings(midweekDay: 4, weekendDay: 6);

    List<MeetingOccurrence> august() => meetingsBetween(
      DateTime.utc(2026, 8, 1),
      DateTime.utc(2026, 8, 31),
      friday,
    );

    test('a month is its own meetings, not four weeks of them', () {
      final meetings = august();

      // Five Sundays and four Fridays. A month is never "four weeks", and a
      // rota built on that assumption drops the fifth meeting silently.
      expect(meetings, hasLength(9));
      expect(
        meetings.where((m) => m.kind == MeetingKind.weekend),
        hasLength(5),
      );
      expect(
        meetings.where((m) => m.kind == MeetingKind.midweek),
        hasLength(4),
      );
    });

    test('they come back in date order', () {
      final dates = august().map((m) => m.date).toList();

      expect(dates, orderedEquals([...dates]..sort()));
      expect(august().first.date, DateTime.utc(2026, 8, 2));
      expect(august().last.date, DateTime.utc(2026, 8, 30));
    });

    test('the key is the one the rest of the app derives', () {
      final first = august().first;

      expect(first.key, meetingKeyOn(first.date, first.kind));
      expect(first.key, '2026-08-02|weekend');
    });

    test('a meeting in the week that straddles the first is left out', () {
      // August 2026 opens on a Saturday, so the Friday of that same week is
      // 31 July. The range is what decides, not the week.
      expect(
        august().map((m) => m.date),
        isNot(contains(DateTime.utc(2026, 7, 31))),
      );
    });

    test('a single day holds only the meeting that falls on it', () {
      final sunday = meetingsBetween(
        DateTime.utc(2026, 8, 2),
        DateTime.utc(2026, 8, 2),
        friday,
      );

      expect(sunday, hasLength(1));
      expect(sunday.single.kind, MeetingKind.weekend);
    });

    test('a range that ends before it starts is empty, not reversed', () {
      expect(
        meetingsBetween(
          DateTime.utc(2026, 8, 31),
          DateTime.utc(2026, 8, 1),
          friday,
        ),
        isEmpty,
      );
    });

    test('an unusable weekday is no meetings rather than a guess', () {
      // Same ruling as meetingKeyFor: a rota built on the wrong days is worse
      // than one that does not build.
      expect(
        meetingsBetween(
          DateTime.utc(2026, 8, 1),
          DateTime.utc(2026, 8, 31),
          const CongregationSettings(midweekDay: 9),
        ),
        isEmpty,
      );
    });

    test('a year of meetings crosses its months and its DST boundaries', () {
      final year = meetingsBetween(
        DateTime.utc(2026, 1, 1),
        DateTime.utc(2026, 12, 31),
        friday,
      );

      // 52 Fridays and 52 Sundays in 2026, which starts on a Thursday.
      expect(year, hasLength(104));
      expect(year.every((m) => m.date.isUtc), isTrue);
    });
  });
}
