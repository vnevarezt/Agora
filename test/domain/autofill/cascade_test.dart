// The cascade, graded against the implementation it is a port of.
//
// `generadores/gen_month.py` fills August 2026 for the congregation in
// `reference_congregation.dart`: nine meetings, no clashes, and a per-person
// load between 3 and 7. That band is the whole point of the one correction the
// port makes to Organized's rule set — putting the period's accumulated load
// *ahead* of the "who has gone longest" tie-break. Without it five brothers end
// up in all nine meetings, because whoever is enabled for few posts gets picked
// every time.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/cascade.dart';
import 'package:agora/domain/autofill/eligibility.dart';
import 'package:agora/domain/program_emission.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reference_congregation.dart';

/// Friday midweek, Sunday weekend: August 2026 is four and five.
const _settings = CongregationSettings(midweekDay: 4, weekendDay: 6);

List<ProgramSlot> _augustSlots({List<Position>? catalogue}) {
  final definition = programTypes.resolve(ProgramTypeIds.attendantsAv)!;
  return definition.buildSlots(
    programContextFor(
      definition: definition,
      programId: 'rota-august',
      anchorDate: '2026-08-01',
      weekType: WeekType.normal,
      settings: _settings,
      positions: catalogue ?? referenceCatalogue(),
    ),
  );
}

AutofillProposal _fillAugust({
  List<ExistingAssignment> history = const [],
  List<Position>? catalogue,
}) {
  final posts = catalogue ?? referenceCatalogue();
  return autofill(
    slots: _augustSlots(catalogue: posts),
    catalogue: posts,
    people: referencePeople,
    eligibility: Eligibility(people: referencePeople),
    history: history,
    period: DateRange(DateTime.utc(2026, 8, 1), DateTime.utc(2026, 8, 31)),
  );
}

/// A two-person congregation and one post, which is the smallest input where a
/// single rule of the cascade decides the answer on its own.
///
/// August 2026 with Friday/Sunday meetings: `2026-08-07` and `2026-08-09` are
/// the same ISO week (Monday the 3rd), `2026-08-14`/`2026-08-16` the next, and
/// `2026-08-21`/`2026-08-23` the one after. That is what lets a test put two
/// turns in one week or three weeks apart.
Person _twoPerson(String id, List<String> qualifications) => Person(
  id: id,
  congregationId: 'c1',
  firstName: id,
  lastName: '',
  displayName: id,
  gender: Gender.male,
  privilege: Role.publisher,
  qualifications: qualifications,
  originCongregation: '',
  active: true,
  notes: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

Position _soundPost() => Position(
  id: 'pos-sound',
  congregationId: 'c1',
  programTypeId: ProgramTypeIds.attendantsAv,
  key: positionSound,
  department: 'audio-video',
  sortIndex: 0,
  createdAt: DateTime.utc(2026, 7, 1),
  updatedAt: DateTime.utc(2026, 7, 1),
);

ProgramSlot _soundSlot(String meetingKey) => ProgramSlot(
  slotKey: rotaSlotKey(meetingKey, positionSound),
  positionKey: positionSound,
  hall: Hall.main,
  capacityMin: 1,
  capacityMax: 1,
  meetingKey: meetingKey,
);

ExistingAssignment _turn(String meetingKey, String positionKey, String who) =>
    ExistingAssignment(
      meetingKey: meetingKey,
      positionKey: positionKey,
      personId: who,
    );

/// Fills one sound slot at [meetingKey] for `a` and `b`, in that roster order,
/// after [history]. `a` first, so a rule that changes nothing leaves `a` —
/// which is how each test below tells the rules apart.
String _whoGetsSound(String meetingKey, List<ExistingAssignment> history) {
  final people = [
    _twoPerson('a', const [positionSound, positionVideo]),
    _twoPerson('b', const [positionSound, positionVideo]),
  ];
  final proposal = autofill(
    slots: [_soundSlot(meetingKey)],
    catalogue: [_soundPost()],
    people: people,
    eligibility: Eligibility(people: people),
    history: history,
    period: DateRange(DateTime.utc(2026, 8, 1), DateTime.utc(2026, 8, 31)),
  );
  return proposal.filled.single.personId;
}

void main() {
  group('August 2026 for the reference congregation', () {
    test('nine meetings and every slot filled', () {
      final proposal = _fillAugust();

      expect(proposal.filled.map((f) => f.slot.meetingKey).toSet().length, 9);
      expect(
        proposal.unfilled,
        isEmpty,
        reason: 'the reference leaves no post empty on this congregation',
      );
    });

    test('nobody is on two posts at the same meeting', () {
      final proposal = _fillAugust();

      final perMeeting = <String, List<String>>{};
      for (final filled in proposal.filled) {
        perMeeting
            .putIfAbsent(filled.slot.meetingKey!, () => [])
            .add(filled.personId);
      }
      for (final entry in perMeeting.entries) {
        expect(
          entry.value.length,
          entry.value.toSet().length,
          reason: 'clash at ${entry.key}: ${entry.value}',
        );
      }
    });

    test('the load lands in the reference band, 3 to 7', () {
      final proposal = _fillAugust();
      final load = proposal.loadByPerson;

      // Printed rather than eyeballed: the band is the finding, and phase 2
      // learned to measure instead of squinting at the artefact.
      // ignore: avoid_print
      print('load: ${load.values.toList()..sort()}');
      expect(load.length, referencePeople.length);
      expect(
        load.values.reduce((a, b) => a < b ? a : b),
        greaterThanOrEqualTo(3),
      );
      expect(load.values.reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(7));
    });

    test('nobody is in all nine meetings', () {
      // The failure mode the correction exists to prevent.
      final proposal = _fillAugust();
      final meetingsPerPerson = <String, Set<String>>{};
      for (final filled in proposal.filled) {
        meetingsPerPerson
            .putIfAbsent(filled.personId, () => {})
            .add(filled.slot.meetingKey!);
      }

      expect(meetingsPerPerson.values.where((m) => m.length == 9), isEmpty);
    });
  });

  // Each of these is the smallest input where one rule decides, because on the
  // reference month none of the five decides anything: the load-first
  // correction picks the same person they would. That is measured, not assumed
  // — removing any of rules 1-5 leaves August's spread bit for bit identical,
  // while removing the correction takes it to 2..9 with two brothers in all
  // nine meetings. The rules are kept and tested here because the correction is
  // a correction *to* them, and a congregation whose loads sit differently does
  // reach them.
  group('the rules, each where it decides alone', () {
    test('rule 3 — two weeks rested goes before a lighter load', () {
      // `a` carried two turns three weeks ago, `b` one turn last week. Rule 3
      // takes `a`, the only one rested two weeks, although `b` is lighter.
      final who = _whoGetsSound('2026-08-23|weekend', [
        _turn('2026-08-07|midweek', positionSound, 'a'),
        _turn('2026-08-09|weekend', positionSound, 'a'),
        _turn('2026-08-16|weekend', positionVideo, 'b'),
      ]);

      expect(who, 'a');
    });

    test('rule 4 — free that week goes before a lighter load', () {
      // Both are past rule 3. `b` is heavier but has nothing that week, and
      // that is what rule 4 weighs.
      final who = _whoGetsSound('2026-08-16|weekend', [
        _turn('2026-08-07|midweek', positionSound, 'b'),
        _turn('2026-08-09|weekend', positionSound, 'b'),
        _turn('2026-08-14|midweek', positionVideo, 'a'),
      ]);

      expect(who, 'b');
    });

    test('rule 5 — not the same post two meetings running', () {
      // Same week, same load, same last meeting: only the post they held tells
      // them apart, and `a` held this one.
      final who = _whoGetsSound('2026-08-09|weekend', [
        _turn('2026-08-07|midweek', positionSound, 'a'),
        _turn('2026-08-07|midweek', positionVideo, 'b'),
      ]);

      expect(who, 'b');
    });
  });

  group('what the engine does not touch', () {
    test('a post the congregation pruned gets no slot and no name', () {
      final catalogue = [
        for (final post in referenceCatalogue())
          if (post.key != positionPlatform) post,
      ];
      final proposal = _fillAugust(catalogue: catalogue);

      expect(
        proposal.filled.where((f) => f.slot.positionKey == positionPlatform),
        isEmpty,
      );
    });

    test('a slot already held by a person keeps them', () {
      final slots = _augustSlots();
      final first = slots.first;
      final proposal = _fillAugust(
        history: [
          ExistingAssignment(
            meetingKey: first.meetingKey!,
            positionKey: first.positionKey,
            personId: 'p01',
          ),
        ],
      );

      final same = proposal.filled.where(
        (f) =>
            f.slot.meetingKey == first.meetingKey &&
            f.slot.positionKey == first.positionKey,
      );
      expect(
        same,
        isEmpty,
        reason: 'a slot somebody already holds is not proposed again',
      );
      // And the person who holds it is not offered a second post that meeting.
      expect(
        proposal.filled
            .where((f) => f.slot.meetingKey == first.meetingKey)
            .map((f) => f.personId),
        isNot(contains('p01')),
      );
    });
  });
}
