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
}
