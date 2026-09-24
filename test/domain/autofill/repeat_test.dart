// `PositionRotation.repeat`: "always the same two people".
//
// One branch in the cascade and no new state — the engine reuses whoever holds
// the post already and falls to the cascade once when nobody does. A
// congregation sets it in the position editor, which has offered the switch
// since phase 2 while nothing read it.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/cascade.dart';
import 'package:agora/domain/autofill/eligibility.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:flutter_test/flutter_test.dart';

/// Three meetings of August 2026: two in one week, one in the next.
const _meetings = [
  '2026-08-07|midweek',
  '2026-08-09|weekend',
  '2026-08-14|midweek',
];

List<Person> _four() => [
  for (var i = 0; i < 4; i++)
    Person(
      id: 'p$i',
      congregationId: 'c1',
      firstName: 'P$i',
      lastName: '',
      displayName: 'P$i',
      gender: Gender.male,
      privilege: Role.publisher,
      qualifications: const [positionSound],
      originCongregation: '',
      active: true,
      notes: '',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
];

Position _sound(PositionRotation rotation) => Position(
  id: 'pos-sound',
  congregationId: 'c1',
  programTypeId: ProgramTypeIds.attendantsAv,
  key: positionSound,
  department: 'audio-video',
  sortIndex: 0,
  rotation: rotation,
  createdAt: DateTime.utc(2026, 7, 1),
  updatedAt: DateTime.utc(2026, 7, 1),
);

/// Who gets the sound desk at each of the three meetings, in order.
List<String> _run(
  PositionRotation rotation, {
  List<ExistingAssignment> history = const [],
  List<AbsencePeriod> absences = const [],
}) {
  final post = _sound(rotation);
  final people = _four();
  final proposal = autofill(
    slots: [
      for (final meeting in _meetings)
        ProgramSlot(
          slotKey: rotaSlotKey(meeting, positionSound),
          positionKey: positionSound,
          hall: Hall.main,
          capacityMin: 1,
          capacityMax: 1,
          meetingKey: meeting,
        ),
    ],
    catalogue: [post],
    people: people,
    eligibility: Eligibility(people: people, absences: absences),
    history: history,
    period: DateRange(DateTime.utc(2026, 8, 1), DateTime.utc(2026, 8, 31)),
  );
  return [for (final filled in proposal.filled) filled.personId];
}

void main() {
  test('rotate spreads the post around, which is the default', () {
    expect(_run(PositionRotation.rotate), ['p0', 'p1', 'p2']);
  });

  test('repeat keeps whoever the cascade picked first', () {
    expect(_run(PositionRotation.repeat), ['p0', 'p0', 'p0']);
  });

  test('repeat reuses last period\'s holder rather than the roster', () {
    // July's sound desk was p2. A new month starts with him, not with p0 —
    // which is the whole of "always the same two people": no pinned list, no
    // new state, just the turn before this one.
    expect(
      _run(
        PositionRotation.repeat,
        history: const [
          ExistingAssignment(
            meetingKey: '2026-07-31|midweek',
            positionKey: positionSound,
            personId: 'p2',
          ),
        ],
      ),
      ['p2', 'p2', 'p2'],
    );
  });

  test('repeat falls to the cascade for a meeting its holder is away', () {
    // Away for the second meeting only. The post does not go empty and it does
    // not change hands for the rest of the month either.
    expect(
      _run(
        PositionRotation.repeat,
        absences: const [
          AbsencePeriod(
            personId: 'p0',
            startDate: '2026-08-09',
            endDate: '2026-08-09',
          ),
        ],
      ),
      ['p0', 'p1', 'p0'],
    );
  });

  test('repeat is per post, not per congregation', () {
    // Two posts, one of each rotation, sharing four people: the repeating one
    // keeps its holder while the other moves on.
    final repeating = _sound(PositionRotation.repeat);
    final rotating = Position(
      id: 'pos-video',
      congregationId: 'c1',
      programTypeId: ProgramTypeIds.attendantsAv,
      key: positionVideo,
      department: 'audio-video',
      sortIndex: 1,
      createdAt: DateTime.utc(2026, 7, 1),
      updatedAt: DateTime.utc(2026, 7, 1),
    );
    final people = [
      for (final person in _four())
        person.copyWith(qualifications: const [positionSound, positionVideo]),
    ];

    final proposal = autofill(
      slots: [
        for (final meeting in _meetings)
          for (final post in [repeating, rotating])
            ProgramSlot(
              slotKey: rotaSlotKey(meeting, post.key),
              positionKey: post.key,
              hall: Hall.main,
              capacityMin: 1,
              capacityMax: 1,
              meetingKey: meeting,
            ),
      ],
      catalogue: [repeating, rotating],
      people: people,
      eligibility: Eligibility(people: people),
      history: const [],
      period: DateRange(DateTime.utc(2026, 8, 1), DateTime.utc(2026, 8, 31)),
    );

    final sound = [
      for (final f in proposal.filled)
        if (f.slot.positionKey == positionSound) f.personId,
    ];
    final video = [
      for (final f in proposal.filled)
        if (f.slot.positionKey == positionVideo) f.personId,
    ];
    expect(sound, ['p0', 'p0', 'p0']);
    expect(video.toSet(), hasLength(greaterThan(1)));
  });
}
