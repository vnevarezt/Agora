/// Pure helpers for the bimonthly Meeting Workbook (mwb) calendar.
///
/// Each issue is identified by `YYYYMM`, where MM is the **odd** starting month
/// of a two-month period: 01 (Jan–Feb), 03 (Mar–Apr), 05 (May–Jun),
/// 07 (Jul–Aug), 09 (Sep–Oct), 11 (Nov–Dec). An issue covers its month and the
/// following one. No Flutter / network dependencies: testable in isolation, like
/// `schedule_rules.dart`.
library;

/// Odd starting month of the period that contains [month] (1..12).
int _oddMonth(int month) => month - ((month - 1) % 2);

String _pad4(int v) => v.toString().padLeft(4, '0');
String _pad2(int v) => v.toString().padLeft(2, '0');

int _year(String issue) => int.parse(issue.substring(0, 4));
int _month(String issue) => int.parse(issue.substring(4, 6));

/// Issue (`YYYYMM`) that contains date [d]. E.g. 2026-06-14 -> '202605'.
String issueForDate(DateTime d) =>
    '${_pad4(d.year)}${_pad2(_oddMonth(d.month))}';

/// First day of the issue's period: (year, oddMonth, 1).
DateTime issueStart(String issue) => DateTime(_year(issue), _month(issue), 1);

/// First day **after** the issue's period (== start of the next issue).
DateTime issueEnd(String issue) => DateTime(_year(issue), _month(issue) + 2, 1);

/// Issue of the following two-month period (rolls the year over: 11 -> 01).
String nextIssue(String issue) {
  final m = _month(issue);
  return m == 11
      ? '${_pad4(_year(issue) + 1)}01'
      : '${_pad4(_year(issue))}${_pad2(m + 2)}';
}

/// Issue of the previous two-month period (rolls the year back: 01 -> 11).
String prevIssue(String issue) {
  final m = _month(issue);
  return m == 1
      ? '${_pad4(_year(issue) - 1)}11'
      : '${_pad4(_year(issue))}${_pad2(m - 2)}';
}

/// Ordered list of issues needed to cover from [from] through
/// [from] + [monthsAhead] months. Always includes the current issue and adds
/// following issues until coverage reaches the horizon.
///
/// E.g. `requiredIssues(2026-06-14, monthsAhead: 2) == ['202605', '202607']`.
List<String> requiredIssues(DateTime from, {int monthsAhead = 2}) {
  final horizon = DateTime(from.year, from.month + monthsAhead, from.day);
  final issues = <String>[issueForDate(from)];
  while (!issueEnd(issues.last).isAfter(horizon)) {
    issues.add(nextIssue(issues.last));
  }
  return issues;
}

/// Human label for an issue, e.g. '202605' -> 'Mayo–Junio 2026' (es) or
/// 'May–June 2026' (en). The second month is always within the same year
/// (odd month + 1 is at most December).
///
/// [monthNames] must be the 12 month names of the target language, January
/// first. It is passed in rather than looked up so this library stays pure
/// (no i18n/Flutter imports) and the caller decides *which* language applies:
/// the notebook catalog follows the app language, the printed program follows
/// the meeting language. See [NotebookX.label] for the app-language wrapper.
String labelForIssue(String issue, List<String> monthNames) {
  final m = _month(issue);
  return '${monthNames[m - 1]}–${monthNames[m]} ${_year(issue)}';
}

/// The starting month of an issue (1..12), for callers that format the period
/// themselves instead of using [labelForIssue].
int issueMonth(String issue) => _month(issue);

/// The year of an issue.
int issueYear(String issue) => _year(issue);

/// ISO Monday (`yyyy-MM-dd`) a workbook week starts on, or null when the
/// heading does not fit the issue.
///
/// Derived from the DIGITS of the week heading, which are language-invariant
/// where the words are not: Spanish `6-12 DE JULIO` and English `JULY 6-12`
/// both open with 6, and a week spanning two months reads `29 DE JUNIO A 5 DE
/// JULIO` / `JUNE 29–JULY 5` — same numbers, same order. [startDay] is that
/// first number.
///
/// Resolution is two-pass, and the order matters. Mondays inside the issue's
/// own two months come first; only if none has that day of month does the
/// search widen by a week on each side, which is where the crossover week that
/// opens a workbook lives (`202605` can start on 27 April). Widening first
/// would be wrong: two Mondays share a day of month exactly when they are 28
/// or 56 days apart, and the one pair of consecutive months that can manage it
/// is February→March in a common year — so a Jan–Feb issue asked for day 2 in
/// 2026 sees both 2 February and 2 March, and only the period tells them apart.
///
/// [previous] is the ISO Monday of the preceding week of the same workbook.
/// Weeks are exactly seven days apart, so passing it turns the search into an
/// equality check: an unexpected heading is then rejected rather than guessed.
String? weekStartFor(String issue, int startDay, {String? previous}) {
  final prior = _parseIsoDate(previous);
  if (prior != null) {
    final next = prior.add(const Duration(days: 7));
    return next.day == startDay ? _isoDate(next) : null;
  }

  final periodStart = DateTime.utc(_year(issue), _month(issue), 1);
  final periodEnd = DateTime.utc(_year(issue), _month(issue) + 2, 1);
  return _mondayWithDay(periodStart, periodEnd, startDay) ??
      _mondayWithDay(
        periodStart.subtract(const Duration(days: 7)),
        periodStart,
        startDay,
      ) ??
      _mondayWithDay(
        periodEnd,
        periodEnd.add(const Duration(days: 7)),
        startDay,
      );
}

/// First Monday in `[from, to)` whose day of month is [day], as ISO text.
String? _mondayWithDay(DateTime from, DateTime to, int day) {
  for (var d = from; d.isBefore(to); d = d.add(const Duration(days: 1))) {
    if (d.weekday == DateTime.monday && d.day == day) return _isoDate(d);
  }
  return null;
}

/// UTC on purpose: adding days to a local DateTime can cross a DST boundary
/// and land on 23:00 the day before, which would corrupt the day of month.
DateTime? _parseIsoDate(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  final parts = iso.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  return DateTime.utc(year, month, day);
}

String _isoDate(DateTime d) =>
    '${_pad4(d.year)}-${_pad2(d.month)}-${_pad2(d.day)}';

/// Last day of the workbook week that starts on ISO Monday [weekStart]: the
/// Sunday six days later, as ISO text. Null when [weekStart] is not a date.
///
/// This is `mwb-s140`'s period end, and it has three callers that must agree —
/// the v7 -> v8 migration's backfill (in SQL), the insert that creates a
/// program, and the update that resolves a week's identity later. One
/// derivation so a row's period never depends on which of them wrote it.
String? weekEndFor(String weekStart) {
  final monday = _parseIsoDate(weekStart);
  return monday == null ? null : _isoDate(monday.add(const Duration(days: 6)));
}

/// Issue (`YYYYMM`) whose workbook carries the week starting on [weekStart].
///
/// [issueForDate] alone is not enough: a workbook opens with the week that
/// starts up to six days BEFORE its period, so 2026-04-27 belongs to `202605`
/// while its date says `202603`. Reading a week out of the wrong issue is a
/// silent miss, so both candidates are offered and the caller takes the first
/// that actually contains the week.
List<String> issuesForWeekStart(String weekStart) {
  final date = _parseIsoDate(weekStart);
  if (date == null) return const [];
  final own = issueForDate(date);
  return [own, nextIssue(own)];
}
