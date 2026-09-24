// The hard filter: who *may* hold a post at a meeting. Nothing is weighed
// here — the cascade chooses among what this returns, and it can only choose
// among people this lets through.
//
// Pure: models and the meeting key, no drift, no Riverpod. The caller reads the
// directory and the absences and hands them over, for the same reason a program
// type is handed its meetings.

import '../../models/person.dart';
import '../../models/position.dart';
import '../meeting_calendar.dart';

/// A person's time away, in whole calendar days, both ends included.
///
/// ISO `yyyy-MM-dd`, as `person_absences` stores it: these are calendar days
/// and not instants, so nothing here does timezone math and the comparison is
/// on the strings.
class AbsencePeriod {
  final String personId;
  final String startDate;
  final String endDate;

  const AbsencePeriod({
    required this.personId,
    required this.startDate,
    required this.endDate,
  });

  /// Whether this period covers the calendar day [isoDay].
  ///
  /// **A period whose bounds are not canonical ISO days covers nothing.** The
  /// column is written by the sync engine and by a restored backup, neither of
  /// which validates it, and excluding on a date the code cannot read would
  /// empty a whole rota over one corrupt row. The opposite failure — one
  /// absence missed — is visible to whoever reads the sheet.
  bool coversDay(String isoDay) {
    if (!_isIsoDay(startDate) || !_isIsoDay(endDate)) return false;
    return startDate.compareTo(isoDay) <= 0 && endDate.compareTo(isoDay) >= 0;
  }
}

/// The hard filter over one congregation's directory.
///
/// Built once and asked many times: a month of the design package's own
/// catalogue is 106 slots, and every one of them asks.
class Eligibility {
  /// In the order the caller handed them over, which is the order every answer
  /// comes back in. The cascade needs its own order and applies it itself; a
  /// filter that reordered would hide which rule produced which list.
  final List<Person> _people;

  final Map<String, List<AbsencePeriod>> _absencesByPerson;

  Eligibility({
    required Iterable<Person> people,
    Iterable<AbsencePeriod> absences = const [],
  }) : _people = [
         for (final person in people)
           // Not one of the three rules: a hidden or deleted person is not in
           // the directory to be chosen from at all, and the picker already
           // treats them that way.
           if (person.active && person.deletedAt == null) person,
       ],
       _absencesByPerson = {} {
    for (final absence in absences) {
      _absencesByPerson.putIfAbsent(absence.personId, () => []).add(absence);
    }
  }

  /// Everybody who may hold [post] at the meeting [meetingKey] names.
  ///
  /// Empty when the key is null or not one `meeting_calendar.dart` wrote: the
  /// day is what rule 2 reads, so a slot whose meeting cannot be named is not
  /// a slot the engine may fill. It stays visibly unfilled instead, which is
  /// the honest answer — filling it would put somebody on a day nothing can
  /// check them against.
  List<Person> forPost(Position post, String? meetingKey) {
    if (meetingKey == null) return const [];
    final meeting = parseMeetingKey(meetingKey);
    if (meeting == null) return const [];
    return [
      for (final person in _people)
        if (_qualified(person, post) &&
            !_away(person, meeting.date) &&
            _privileged(person, post))
          person,
    ];
  }

  /// Rule 1 — enabled for this post.
  ///
  /// **An empty list means "not recorded yet", not "qualified for nothing".**
  /// The picker that writes the column landed in phase 2 and backfilled
  /// nothing, so every row written before it is empty; reading that as a
  /// restriction would return nobody on every congregation's real database.
  /// The ruling is the maintainer's, 2026-09-23: autofill works on day one and
  /// narrows as the congregation records what people actually do.
  bool _qualified(Person person, Position post) =>
      person.qualifications.isEmpty || person.qualifications.contains(post.key);

  /// Rule 2 — not away on the day of that meeting.
  ///
  /// The meeting's own date, never the week's: a brother away the Friday is
  /// available on the Sunday, and a filter that discarded the whole week is
  /// the difference between a rota that prints and one corrected by hand.
  bool _away(Person person, String isoDay) {
    final periods = _absencesByPerson[person.id];
    if (periods == null) return false;
    for (final period in periods) {
      if (period.coversDay(isoDay)) return true;
    }
    return false;
  }

  /// Rule 3 — holds the privilege the post fixes.
  ///
  /// A minimum standing rather than an exact match: an elder is at least a
  /// ministerial servant, and a congregation that wrote "servant" on a post
  /// meant that nobody below it may hold it, not that the elders may not.
  /// Keeping an elder out of a post he in fact serves would be Agora inventing
  /// a restriction; keeping him *busy* is the cascade's accumulated-load rule,
  /// not this one's.
  bool _privileged(Person person, Position post) {
    final required = post.requiresPrivilege;
    if (required == null) return true;
    return _standing(person.privilege) >= _standing(required);
  }
}

/// Ascending standing. A switch rather than the enum's own index, so adding a
/// privilege is a compile error here instead of an ordering nobody chose.
int _standing(Role role) => switch (role) {
  Role.publisher => 0,
  Role.ministerialServant => 1,
  Role.elder => 2,
};

bool _isIsoDay(String value) {
  if (value.length != 10) return false;
  final parsed = parseMeetingKey('$value|midweek');
  return parsed != null;
}
