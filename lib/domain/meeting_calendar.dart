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
