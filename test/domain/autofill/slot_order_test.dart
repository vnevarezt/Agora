// Most-constrained-first, and what it costs not to do it.
//
// A post with fourteen eligible people resolved before a post with six takes
// somebody both could have had. With one slot each that costs nothing, because
// five of the six are still there — the failure needs a post that takes several
// names, which is what the attendant posts do: entrance holds up to three, and
// a congregation that asks for six names on the door has fourteen people who
// could give them and six who could stand on the platform.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/cascade.dart';
import 'package:agora/domain/autofill/eligibility.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:flutter_test/flutter_test.dart';

const _meeting = '2026-08-09|weekend';

/// Fourteen publishers. The first six are the only ones who may take the
/// platform; all fourteen may work the door.
List<Person> _fourteen() => [
  for (var i = 0; i < 14; i++)
    Person(
      id: 'p${i.toString().padLeft(2, '0')}',
      congregationId: 'c1',
      firstName: 'P$i',
      lastName: '',
      displayName: 'P$i',
      gender: Gender.male,
      privilege: Role.publisher,
      qualifications: [positionEntranceAttendant, if (i < 6) positionPlatform],
      originCongregation: '',
      active: true,
      notes: '',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
];

Position _post(String key, {required int min, required int sortIndex}) =>
    Position(
      id: 'pos-$key',
      congregationId: 'c1',
      programTypeId: ProgramTypeIds.attendantsAv,
      key: key,
      department: 'attendants',
      sortIndex: sortIndex,
      minPerMeeting: min,
      maxPerMeeting: min,
      createdAt: DateTime.utc(2026, 7, 1),
      updatedAt: DateTime.utc(2026, 7, 1),
    );

ProgramSlot _slot(Position post) => ProgramSlot(
  slotKey: rotaSlotKey(_meeting, post.key),
  positionKey: post.key,
  hall: Hall.main,
  capacityMin: post.minPerMeeting,
  capacityMax: post.maxPerMeeting,
  meetingKey: _meeting,
);

void main() {
  test('the narrow post is filled although the wide one comes first', () {
    // Six names on the door, one on the platform. The door's slot is built
    // first, as the catalogue orders it, and picks by roster order — which is
    // exactly the six people the platform could have used.
    final door = _post(positionEntranceAttendant, min: 6, sortIndex: 0);
    final platform = _post(positionPlatform, min: 1, sortIndex: 8);
    final people = _fourteen();

    final proposal = autofill(
      slots: [_slot(door), _slot(platform)],
      catalogue: [door, platform],
      people: people,
      eligibility: Eligibility(people: people),
      history: const [],
      period: DateRange(DateTime.utc(2026, 8, 1), DateTime.utc(2026, 8, 31)),
    );

    expect(
      proposal.filled.where((f) => f.slot.positionKey == positionPlatform),
      hasLength(1),
      reason: 'resolved last, the platform has nobody left who may take it',
    );
    expect(
      proposal.filled.where(
        (f) => f.slot.positionKey == positionEntranceAttendant,
      ),
      hasLength(6),
    );
    expect(proposal.unfilled, isEmpty);
  });

  test('the order is by how few may fill the post, not by the catalogue', () {
    final door = _post(positionEntranceAttendant, min: 6, sortIndex: 0);
    final platform = _post(positionPlatform, min: 1, sortIndex: 8);
    final people = _fourteen();

    final proposal = autofill(
      slots: [_slot(door), _slot(platform)],
      catalogue: [door, platform],
      people: people,
      eligibility: Eligibility(people: people),
      history: const [],
      period: DateRange(DateTime.utc(2026, 8, 1), DateTime.utc(2026, 8, 31)),
    );

    expect(
      proposal.filled.first.slot.positionKey,
      positionPlatform,
      reason: 'six eligible before fourteen, whatever order they arrived in',
    );
  });
}
