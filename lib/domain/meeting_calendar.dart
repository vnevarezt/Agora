/// Pure helpers for the congregation's own meeting calendar, sibling of
/// `mwb_calendar.dart`.
///
/// A program knows which week it is for; it does not know which *meeting*.
/// Two program types can land on the same meeting — the midweek sheet and an
/// attendants rota, a weekend program and a sound rota — and nothing that
/// validates one program can see a person booked twice across them. An audit
/// of a real printed sheet found the same brother down as microphone 2 and as
/// chairman on Sunday 9 August. [meetingKeyFor] is the anchor that makes "one
/// person, one post per meeting" checkable.
///
/// No Flutter, no database, no sync: the key is derived, never stored as a
/// column, so changing the congregation's meeting day re-derives every key
/// instead of leaving stale ones behind.
library;

import '../models/congregation_settings.dart';

/// Which of the congregation's two weekly meetings.
enum MeetingKind { midweek, weekend }

/// `<yyyy-MM-dd>|<midweek|weekend>` for the meeting of [kind] in the week
/// beginning on ISO Monday [weekStart], or null when it cannot be derived.
///
/// Null rather than a guess: a key pointing at the wrong day would silently
/// join two meetings that never met, which is worse than no key at all.
String? meetingKeyFor(
  String weekStart,
  MeetingKind kind,
  CongregationSettings settings,
) {
  final date = meetingDateFor(weekStart, kind, settings);
  return date == null ? null : meetingKeyOn(date, kind);
}

/// Date the [kind] meeting falls on in the week beginning on ISO Monday
/// [weekStart]. UTC, so the days added never cross a DST boundary and land on
/// 23:00 the day before.
DateTime? meetingDateFor(
  String weekStart,
  MeetingKind kind,
  CongregationSettings settings,
) {
  final monday = _parseIsoDate(weekStart);
  final offset = _weekdayOffset(settings, kind);
  if (monday == null || offset == null) return null;
  return monday.add(Duration(days: offset));
}

/// The key for a date that is already known.
String meetingKeyOn(DateTime date, MeetingKind kind) =>
    '${_isoDate(date)}|${kind.name}';

/// One meeting on the congregation's calendar. The key is derived from the
/// pair rather than stored beside it, so the two can never drift apart.
class MeetingOccurrence {
  final DateTime date;
  final MeetingKind kind;

  const MeetingOccurrence(this.date, this.kind);

  String get key => meetingKeyOn(date, kind);
}

/// Every meeting from [start] to [end] inclusive, in date order, midweek
/// before weekend on a day that somehow holds both.
///
/// This is what a program covering more than one meeting is handed: a monthly
/// rota has no week to ask about, and deriving the dates itself would mean
/// reading the congregation's settings, which is exactly what a program type
/// must not do.
///
/// Empty when the configured weekdays are outside 0..6, for the same reason
/// [meetingKeyFor] returns null rather than guessing: a rota built on the
/// wrong days is worse than one that does not build.
List<MeetingOccurrence> meetingsBetween(
  DateTime start,
  DateTime end,
  CongregationSettings settings,
) {
  if (end.isBefore(start)) return const [];
  final offsets = <MeetingKind, int>{};
  for (final kind in MeetingKind.values) {
    final offset = _weekdayOffset(settings, kind);
    if (offset == null) return const [];
    offsets[kind] = offset;
  }

  final from = DateTime.utc(start.year, start.month, start.day);
  final to = DateTime.utc(end.year, end.month, end.day);
  // ISO Monday of the week [from] falls in. `weekday` is 1..7 with Monday 1,
  // so this lands on Monday for any day of the week.
  var monday = from.subtract(Duration(days: from.weekday - 1));

  final meetings = <MeetingOccurrence>[];
  while (!monday.isAfter(to)) {
    for (final kind in MeetingKind.values) {
      final date = monday.add(Duration(days: offsets[kind]!));
      if (!date.isBefore(from) && !date.isAfter(to)) {
        meetings.add(MeetingOccurrence(date, kind));
      }
    }
    monday = monday.add(const Duration(days: 7));
  }
  meetings.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.kind.index.compareTo(b.kind.index);
  });
  return meetings;
}

/// Reads a key back, or null if it is not one this library produced —
/// including a date that is real but not written canonically, because the key
/// is a storage format and two spellings of one meeting would not match.
({String date, MeetingKind kind})? parseMeetingKey(String key) {
  final parts = key.split('|');
  if (parts.length != 2) return null;
  final date = _parseIsoDate(parts[0]);
  if (date == null || _isoDate(date) != parts[0]) return null;
  for (final kind in MeetingKind.values) {
    if (kind.name == parts[1]) return (date: parts[0], kind: kind);
  }
  return null;
}

/// Days from the week's Monday to the [kind] meeting, or null when the stored
/// weekday is outside 0..6. `CongregationSettings.fromJson` range-checks it,
/// but one built in code does not.
int? _weekdayOffset(CongregationSettings settings, MeetingKind kind) {
  final day = switch (kind) {
    MeetingKind.midweek => settings.midweekDay,
    MeetingKind.weekend => settings.weekendDay,
  };
  return day >= 0 && day <= 6 ? day : null;
}

DateTime? _parseIsoDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  return DateTime.utc(year, month, day);
}

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
