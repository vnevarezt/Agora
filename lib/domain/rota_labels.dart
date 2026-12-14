/// What a rota's columns and rows are called, resolved once for both the
/// screen and the sheet.
///
/// They have to agree: a person assigns a cell on one and looks for the same
/// cell on the other, and a label that differed between them would read as
/// two different posts. Pure — the PDF resolves these inside its render
/// isolate, where only plain data arrives.
library;

import '../i18n/strings.g.dart';
import '../models/congregation_settings.dart';
import 'program_type.dart';
import 'program_types.dart';

/// A column's heading: the congregation's own name for the post, falling back
/// to the seed's translated label and then to the stored key, exactly as the
/// catalogue screen does.
String rotaColumnLabel(
  Translations tr,
  String programTypeId,
  RotaColumn column,
) =>
    column.name ??
    seedOf(programTypeId, column.positionKey)?.label(tr) ??
    column.positionKey;

/// A band's heading. A department the code no longer names still prints,
/// under its stored key: a post must not vanish because its group did.
String rotaBandLabel(Translations tr, String programTypeId, RotaBand band) =>
    departmentOf(programTypeId, band.departmentKey)?.label(tr) ??
    band.departmentKey;

/// The three-letter weekday a row is labelled with. Short forms are spelled
/// out per locale rather than cut from the long ones: a truncation that reads
/// well in Spanish is not guaranteed to in the next language added.
String rotaDayLabel(Translations tr, DateTime date) => switch (date.weekday) {
  DateTime.monday => tr.rota.dayMonday,
  DateTime.tuesday => tr.rota.dayTuesday,
  DateTime.wednesday => tr.rota.dayWednesday,
  DateTime.thursday => tr.rota.dayThursday,
  DateTime.friday => tr.rota.dayFriday,
  DateTime.saturday => tr.rota.daySaturday,
  _ => tr.rota.daySunday,
};

/// A row's label: the weekday and the day of the month, as the sheet prints
/// it ("DOM 2").
String rotaMeetingLabel(Translations tr, RotaMeeting meeting) =>
    '${rotaDayLabel(tr, meeting.date)} ${meeting.date.day}';

/// [rotaMeetingLabel] from a bare meeting key, for a meeting known only by
/// the key a clash carries. The key itself when its date cannot be read.
String meetingKeyLabel(Translations tr, String meetingKey) {
  final date = DateTime.tryParse(meetingKey.split('|').first);
  return date == null ? meetingKey : '${rotaDayLabel(tr, date)} ${date.day}';
}

/// The month a rota covers, as its header prints it ("AGOSTO 2026"), from the
/// ISO first day stored on the program. Empty when the date is unusable — a
/// header saying nothing beats one naming the wrong month.
String rotaPeriodLabel(Translations tr, String? periodStart) {
  final date = periodStart == null ? null : DateTime.tryParse(periodStart);
  if (date == null) return '';
  final months = [
    tr.months.january,
    tr.months.february,
    tr.months.march,
    tr.months.april,
    tr.months.may,
    tr.months.june,
    tr.months.july,
    tr.months.august,
    tr.months.september,
    tr.months.october,
    tr.months.november,
    tr.months.december,
  ];
  return '${months[date.month - 1].toUpperCase()} ${date.year}';
}

/// The congregation's meeting times as the header prints them
/// ("viernes 19:30 · domingo 10:00"). The sheet is read by people deciding
/// when to be there, so the days are spelled out rather than abbreviated.
String rotaScheduleLabel(Translations tr, CongregationSettings settings) {
  final days = [
    tr.days.monday,
    tr.days.tuesday,
    tr.days.wednesday,
    tr.days.thursday,
    tr.days.friday,
    tr.days.saturday,
    tr.days.sunday,
  ];
  String at(int weekday, String time) =>
      weekday < 0 || weekday > 6 ? '' : '${days[weekday].toLowerCase()} $time';
  final midweek = at(settings.midweekDay, settings.midweekTime);
  final weekend = at(settings.weekendDay, settings.weekendTime);
  if (midweek.isEmpty || weekend.isEmpty) return midweek + weekend;
  return '$midweek · $weekend';
}
