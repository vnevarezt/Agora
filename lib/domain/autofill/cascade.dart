// The cascade: who gets each slot, among the people the hard filter let
// through.
//
// A port of `generadores/gen_month.py`, the implementation that produced the
// design package's computed month, with one correction. Organized's cascade
// breaks ties only by "who has gone longest without a turn"; running August
// with that rule as written put five brothers in all nine meetings and the
// elders in two, because whoever is enabled for few posts gets picked every
// time. The period's **accumulated load** goes ahead of that tie-break, and the
// spread comes back to the 3–7 the reference reports. One line, and it is the
// difference between a rota that prints and one corrected by hand.
//
// Pure: models, the meeting key and the hard filter. No drift, no Riverpod, no
// database. The caller reads the rows and writes the answer.

import '../../models/person.dart';
import '../../models/position.dart';
import '../meeting_calendar.dart';
import '../program_type.dart';
import 'eligibility.dart';

/// A name already on a post at a meeting, whether a person put it there or an
/// earlier run of the engine did.
///
/// Both halves of the history are this shape: turns from before the period,
/// which decide who has gone longest, and turns inside it, which are the load
/// the cascade balances and the reason somebody is already busy that meeting.
class ExistingAssignment {
  final String meetingKey;
  final String positionKey;
  final String personId;

  const ExistingAssignment({
    required this.meetingKey,
    required this.positionKey,
    required this.personId,
  });
}

/// One slot the engine would fill, and who with.
class AutofillFilled {
  final ProgramSlot slot;
  final String personId;

  const AutofillFilled(this.slot, this.personId);
}

/// What one run would do. **A proposal, never a write:** the maintainer's
/// ruling on 2026-09-23 is that somebody sees the spread and the holes before
/// any of it becomes the paper.
class AutofillProposal {
  final List<AutofillFilled> filled;

  /// Slots the engine could not fill, with nobody eligible left. Carried
  /// explicitly so the surface can show them as empty rather than skip them
  /// silently.
  final List<ProgramSlot> unfilled;

  /// Turns per person over the period, this run's included, and one entry for
  /// everybody offered to the engine — a zero is a finding, not a gap.
  final Map<String, int> loadByPerson;

  const AutofillProposal({
    required this.filled,
    required this.unfilled,
    required this.loadByPerson,
  });
}

/// Fill [slots] from [people], honouring [eligibility] and what [history]
/// already says.
///
/// [period] decides which of [history] counts as load: a turn inside it is
/// weight the cascade balances, one before it only says how long ago the person
/// last served.
AutofillProposal autofill({
  required List<ProgramSlot> slots,
  required List<Position> catalogue,
  required List<Person> people,
  required Eligibility eligibility,
  required List<ExistingAssignment> history,
  required DateRange period,
}) {
  final postByKey = {for (final post in catalogue) post.key: post};
  final rosterIndex = {for (var i = 0; i < people.length; i++) people[i].id: i};

  // Ordinals over every meeting the engine knows about, the period's and the
  // history's together, so "how long since their last turn" reaches back past
  // the month being filled.
  final ordinalOf = _ordinals([
    for (final slot in slots) slot.meetingKey,
    for (final entry in history) entry.meetingKey,
  ]);

  final state = _State(period: period, people: people);
  for (final entry in history) {
    state.record(
      personId: entry.personId,
      meetingKey: entry.meetingKey,
      positionKey: entry.positionKey,
      ordinal: ordinalOf[entry.meetingKey] ?? _never,
    );
  }

  final filled = <AutofillFilled>[];
  final unfilled = <ProgramSlot>[];

  // One meeting at a time, in date order, and within a meeting the posts that
  // fewest people may fill first. Otherwise a post with six eligible is left
  // empty because a post with fourteen took the names both could have used —
  // and the wide post is the one the catalogue happens to order first.
  final byMeeting = <String, List<ProgramSlot>>{};
  for (final slot in slots) {
    final post = postByKey[slot.positionKey];
    // A slot with no post is a catalogue the caller filtered differently from
    // the type that built the slots; a group-target slot needs
    // `assignments.groupId`, which is schema v10 and nothing seeds one. Neither
    // is "could not fill": there is nothing here to fill with a person.
    if (post == null || slot.target != SlotTarget.person) continue;
    final meetingKey = slot.meetingKey;
    if (meetingKey == null) {
      unfilled.add(slot);
      continue;
    }
    byMeeting.putIfAbsent(meetingKey, () => []).add(slot);
  }

  final meetingsInOrder = byMeeting.keys.toList()
    ..sort(
      (a, b) => (ordinalOf[a] ?? _never).compareTo(ordinalOf[b] ?? _never),
    );

  for (final meetingKey in meetingsInOrder) {
    final ordinal = ordinalOf[meetingKey] ?? _never;
    final queue = _mostConstrainedFirst(
      slots: byMeeting[meetingKey]!,
      meetingKey: meetingKey,
      postByKey: postByKey,
      eligibility: eligibility,
      state: state,
    );

    for (final slot in queue) {
      final post = postByKey[slot.positionKey]!;
      // What the slot still wants. `capacityMin` and not `capacityMax`: the
      // minimum is what the congregation said it needs, and the room above it
      // is there for a hand edit. Three dashed boxes under every attendant post
      // would read as three jobs nobody has done.
      var wanted =
          slot.capacityMin - state.heldAt(meetingKey, slot.positionKey);
      while (wanted > 0) {
        final candidates = _available(
          post: post,
          meetingKey: meetingKey,
          eligibility: eligibility,
          state: state,
        );
        if (candidates.isEmpty) {
          unfilled.add(slot);
          break;
        }
        final chosen = _pick(
          candidates: candidates,
          twoWeeksBefore: _isoDay(_dayOf(meetingKey).subtract(_twoWeeks)),
          week: _weekOf(meetingKey),
          positionKey: slot.positionKey,
          rotation: post.rotation,
          state: state,
          rosterIndex: rosterIndex,
        );
        state.record(
          personId: chosen.id,
          meetingKey: meetingKey,
          positionKey: slot.positionKey,
          ordinal: ordinal,
        );
        filled.add(AutofillFilled(slot, chosen.id));
        wanted--;
      }
    }
  }

  return AutofillProposal(
    filled: filled,
    unfilled: unfilled,
    loadByPerson: {
      for (final person in people) person.id: state.loadOf(person.id),
    },
  );
}

/// This meeting's slots, fewest eligible people first.
///
/// Counted against the meeting the slots belong to rather than against the
/// catalogue, so a post whose people are away that day is treated as the narrow
/// one it has become. Ties keep the order they arrived in, which is the
/// catalogue's, so the same month comes out the same way twice.
List<ProgramSlot> _mostConstrainedFirst({
  required List<ProgramSlot> slots,
  required String meetingKey,
  required Map<String, Position> postByKey,
  required Eligibility eligibility,
  required _State state,
}) {
  final counted = <({ProgramSlot slot, int candidates, int index})>[];
  for (var i = 0; i < slots.length; i++) {
    counted.add((
      slot: slots[i],
      candidates: _available(
        post: postByKey[slots[i].positionKey]!,
        meetingKey: meetingKey,
        eligibility: eligibility,
        state: state,
      ).length,
      index: i,
    ));
  }
  counted.sort((a, b) {
    final byCandidates = a.candidates.compareTo(b.candidates);
    return byCandidates != 0 ? byCandidates : a.index.compareTo(b.index);
  });
  return [for (final entry in counted) entry.slot];
}

/// Everybody who may take [post] at this meeting and is not already on another
/// one.
///
/// One person, one post per meeting — the rule the audited sheet was missing.
/// Applied while choosing and not only checked afterwards, because a cascade
/// that can propose a clash is a cascade whose output has to be corrected by
/// hand.
List<Person> _available({
  required Position post,
  required String meetingKey,
  required Eligibility eligibility,
  required _State state,
}) => [
  for (final person in eligibility.forPost(post, meetingKey))
    if (!state.isBusyAt(meetingKey, person.id)) person,
];

/// The six rules, first one that finds somebody wins.
///
/// In the order the source implementation applies them: never had any part; no
/// part this period; no part in the last two weeks; no part that same week; not
/// the same post twice running; and then everybody, which is rule six — the one
/// who has gone longest.
Person _pick({
  required List<Person> candidates,
  required String twoWeeksBefore,
  required String week,
  required String positionKey,
  required PositionRotation rotation,
  required _State state,
  required Map<String, int> rosterIndex,
}) {
  Person oldest(List<Person> pool) {
    final sorted = [...pool]
      ..sort((a, b) {
        // The correction: load first. Organized compares only the next two.
        final byLoad = state.loadOf(a.id).compareTo(state.loadOf(b.id));
        if (byLoad != 0) return byLoad;
        final byLast = state
            .lastOrdinalOf(a.id)
            .compareTo(state.lastOrdinalOf(b.id));
        if (byLast != 0) return byLast;
        // Roster order, so the same congregation and the same month come out the
        // same way twice.
        return rosterIndex[a.id]!.compareTo(rosterIndex[b.id]!);
      });
    return sorted.first;
  }

  // `repeat` — "always the same two people" — before the six rules rather than
  // among them, because it is the answer to a different question: the rules
  // spread a post around and this post is one the congregation decided not to.
  // Whoever holds it keeps it, this month and the next; when nobody does, the
  // cascade below picks once and from then on there is a holder. No pinned
  // list, no new state, and every cell still editable by hand.
  if (rotation == PositionRotation.repeat) {
    final byId = {for (final p in candidates) p.id: p};
    for (final holder in state.holdersOf(positionKey)) {
      if (byId[holder] case final person?) return person;
    }
  }

  final neverServed = [
    for (final p in candidates)
      if (!state.hasServedEver(p.id)) p,
  ];
  if (neverServed.isNotEmpty) return oldest(neverServed);

  final freeThisPeriod = [
    for (final p in candidates)
      if (state.loadOf(p.id) == 0) p,
  ];
  if (freeThisPeriod.isNotEmpty) return oldest(freeThisPeriod);

  final restedTwoWeeks = [
    for (final p in candidates)
      if (state.lastServedOnOrBefore(p.id, twoWeeksBefore)) p,
  ];
  if (restedTwoWeeks.isNotEmpty) return oldest(restedTwoWeeks);

  final freeThisWeek = [
    for (final p in candidates)
      if (!state.hasServedInWeek(p.id, week)) p,
  ];
  if (freeThisWeek.isNotEmpty) return oldest(freeThisWeek);

  final notTheSamePost = [
    for (final p in candidates)
      if (state.lastPositionOf(p.id) != positionKey) p,
  ];
  if (notTheSamePost.isNotEmpty) return oldest(notTheSamePost);

  return oldest(candidates);
}

/// "No part in two weeks", measured in days.
///
/// The source implementation counts meetings instead — `last_index(p) <= idx -
/// 4`, four being two weeks of a midweek and a weekend meeting — and that only
/// holds while the ordinals cover **every** meeting in a row. Here they do not:
/// a previous month contributes only the meetings somebody was assigned at, so
/// a turn three weeks back can sit one ordinal behind the slot being filled and
/// read as last week's. The calendar is the thing the rule is about, so the
/// calendar is what it reads.
const _twoWeeks = Duration(days: 14);

/// Far enough back that every rule reading it treats the person as rested.
const _never = -1 << 20;

/// Everything the cascade has decided so far, plus everything it was told.
class _State {
  final DateRange period;

  final _load = <String, int>{};
  final _servedEver = <String>{};
  final _lastOrdinal = <String, int>{};
  final _lastDay = <String, String>{};
  final _lastPosition = <String, String>{};
  final _weeksServed = <String, Set<String>>{};
  final _holders =
      <String, List<({int ordinal, bool inPeriod, String personId})>>{};
  final _busyAt = <String, Set<String>>{};
  final _heldAt = <String, int>{};

  _State({required this.period, required List<Person> people});

  void record({
    required String personId,
    required String meetingKey,
    required String positionKey,
    required int ordinal,
  }) {
    _servedEver.add(personId);
    final inPeriod = _inPeriod(meetingKey);
    _holders.putIfAbsent(positionKey, () => []).add((
      ordinal: ordinal,
      inPeriod: inPeriod,
      personId: personId,
    ));
    _busyAt.putIfAbsent(meetingKey, () => {}).add(personId);
    _heldAt.update('$meetingKey|$positionKey', (n) => n + 1, ifAbsent: () => 1);
    // Ordinals rise with the date, so a later turn wins and history handed over
    // in any order still leaves the latest one here.
    if (ordinal > (_lastOrdinal[personId] ?? _never)) {
      _lastOrdinal[personId] = ordinal;
      _lastDay[personId] = parseMeetingKey(meetingKey)?.date ?? '';
      _lastPosition[personId] = positionKey;
    }
    if (_inPeriod(meetingKey)) {
      _load.update(personId, (n) => n + 1, ifAbsent: () => 1);
      _weeksServed.putIfAbsent(personId, () => {}).add(_weekOf(meetingKey));
    }
  }

  /// Whoever holds [positionKey], the established holder first and each person
  /// once.
  ///
  /// Last period's holder comes first, most recent period first, which is how a
  /// repeating post survives the turn of the month. Then this period's, **oldest
  /// turn first**: whoever the cascade picked when nobody held it is the holder,
  /// and somebody who stood in for one meeting the holder was away does not
  /// inherit the post because their turn was the more recent one.
  List<String> holdersOf(String positionKey) {
    final turns = _holders[positionKey];
    if (turns == null) return const [];
    final before = [
      for (final turn in turns)
        if (!turn.inPeriod) turn,
    ]..sort((a, b) => b.ordinal.compareTo(a.ordinal));
    final inside = [
      for (final turn in turns)
        if (turn.inPeriod) turn,
    ]..sort((a, b) => a.ordinal.compareTo(b.ordinal));
    final seen = <String>{};
    return [
      for (final turn in [...before, ...inside])
        if (seen.add(turn.personId)) turn.personId,
    ];
  }

  int loadOf(String personId) => _load[personId] ?? 0;

  /// Whether this person's last turn was on or before [isoDay] — which for
  /// somebody who has never served is vacuously true, and is why rule 3's pool
  /// is never empty on a fresh congregation.
  bool lastServedOnOrBefore(String personId, String isoDay) {
    final last = _lastDay[personId];
    return last == null || last.compareTo(isoDay) <= 0;
  }

  int lastOrdinalOf(String personId) => _lastOrdinal[personId] ?? _never;
  String? lastPositionOf(String personId) => _lastPosition[personId];
  bool hasServedEver(String personId) => _servedEver.contains(personId);
  bool hasServedInWeek(String personId, String week) =>
      _weeksServed[personId]?.contains(week) ?? false;
  bool isBusyAt(String meetingKey, String personId) =>
      _busyAt[meetingKey]?.contains(personId) ?? false;
  int heldAt(String meetingKey, String positionKey) =>
      _heldAt['$meetingKey|$positionKey'] ?? 0;

  bool _inPeriod(String meetingKey) {
    final parsed = parseMeetingKey(meetingKey);
    if (parsed == null) return false;
    final day = DateTime.parse(parsed.date);
    return !day.isBefore(period.start) && !day.isAfter(period.end);
  }
}

/// Meeting keys in date order, mapped to their place in that order.
Map<String, int> _ordinals(Iterable<String?> keys) {
  final parsed = <String, ({String date, MeetingKind kind})>{};
  for (final key in keys) {
    if (key == null || parsed.containsKey(key)) continue;
    final meeting = parseMeetingKey(key);
    if (meeting != null) parsed[key] = meeting;
  }
  final ordered = parsed.keys.toList()
    ..sort((a, b) {
      final byDate = parsed[a]!.date.compareTo(parsed[b]!.date);
      return byDate != 0
          ? byDate
          : parsed[a]!.kind.index.compareTo(parsed[b]!.kind.index);
    });
  return {for (var i = 0; i < ordered.length; i++) ordered[i]: i};
}

/// The ISO Monday of the meeting's week, which is what "that same week" means.
/// A string so two meetings of one week compare equal without arithmetic at
/// every comparison.
String _weekOf(String meetingKey) {
  final day = _dayOf(meetingKey);
  return _isoDay(day.subtract(Duration(days: day.weekday - 1)));
}

/// UTC, like the rest of the branch's date arithmetic, so subtracting days
/// never lands on 23:00 the day before.
DateTime _dayOf(String meetingKey) {
  final parsed = parseMeetingKey(meetingKey);
  if (parsed == null) return DateTime.utc(0);
  final parts = parsed.date.split('-');
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
