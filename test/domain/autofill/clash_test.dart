// One person, one post per meeting — checked against what the assignments
// actually hold, not against what the cascade would have proposed.
//
// This is the gap against Organized, which validates nothing on a manual edit.
// The defect that started this branch is in here twice: the audited sheet had
// the same brother down as microphone 2 and as chairman on Sunday 9 August, and
// no per-program validation could see it because the two posts can live in two
// programs, of two types, in two different projects.

import 'package:agora/domain/autofill/clash.dart';
import 'package:agora/models/hall.dart';
import 'package:flutter_test/flutter_test.dart';

const _sunday = '2026-08-09|weekend';
const _friday = '2026-08-07|midweek';

MeetingAssignment _at(
  String meetingKey,
  String positionKey,
  String displayName, {
  String programId = 'pg1',
  String? personId,
  Hall hall = Hall.main,
}) => MeetingAssignment(
  programId: programId,
  meetingKey: meetingKey,
  positionKey: positionKey,
  slotKey: '$meetingKey|$positionKey',
  hall: hall,
  displayName: displayName,
  personId: personId,
);

void main() {
  test('nobody twice, nothing to report', () {
    final clashes = clashesAmong([
      _at(_sunday, 'microphone-2', 'Bruno C.'),
      _at(_sunday, 'weekend-chairman', 'Fabián G.'),
      _at(_friday, 'microphone-2', 'Bruno C.'),
    ]);

    expect(clashes, isEmpty);
  });

  test('the audited defect: microphone 2 and the chairman, same Sunday', () {
    final clashes = clashesAmong([
      _at(_sunday, 'microphone-2', 'Bruno C.'),
      _at(_sunday, 'weekend-chairman', 'Bruno C.'),
    ]);

    expect(clashes, hasLength(1));
    expect(clashes.single.meetingKey, _sunday);
    expect(clashes.single.displayName, 'Bruno C.');
    expect(clashes.single.posts.map((p) => p.positionKey), [
      'microphone-2',
      'weekend-chairman',
    ]);
  });

  test('it reaches across two programs', () {
    final clashes = clashesAmong([
      _at(_friday, 'chairman', 'Bruno C.', programId: 'week-of-3-august'),
      _at(_friday, 'microphone-2', 'Bruno C.', programId: 'rota-august'),
    ]);

    expect(clashes, hasLength(1));
    expect(clashes.single.posts.map((p) => p.programId), [
      'week-of-3-august',
      'rota-august',
    ]);
  });

  test('a person linked to the directory is matched by id, not by name', () {
    // Two brothers called Bruno are two people; the same person entered twice
    // under two spellings is one.
    final clashes = clashesAmong([
      _at(_sunday, 'microphone-2', 'Bruno C.', personId: 'p01'),
      _at(_sunday, 'weekend-chairman', 'Bruno C.', personId: 'p09'),
      _at(_sunday, 'platform', 'bruno c.', personId: 'p01'),
    ]);

    expect(clashes, hasLength(1));
    expect(clashes.single.posts.map((p) => p.positionKey), [
      'microphone-2',
      'platform',
    ]);
  });

  test('free text is matched by name, ignoring case and padding', () {
    // `assignments.personId` is nullable and null is the phase-2 default, so a
    // congregation's whole history can be free text. A check that only matched
    // ids would see none of it.
    final clashes = clashesAmong([
      _at(_sunday, 'microphone-2', 'Bruno C.'),
      _at(_sunday, 'platform', '  bruno c. '),
    ]);

    expect(clashes, hasLength(1));
    expect(clashes.single.displayName, 'Bruno C.');
  });

  test('the same name twice in one cell is a clash too', () {
    final clashes = clashesAmong([
      _at(_sunday, 'entrance-attendant', 'Bruno C.'),
      _at(_sunday, 'entrance-attendant', 'Bruno C.'),
    ]);

    expect(clashes, hasLength(1));
    expect(clashes.single.posts, hasLength(2));
  });

  test('an empty cell is not a person', () {
    final clashes = clashesAmong([
      _at(_sunday, 'microphone-2', ''),
      _at(_sunday, 'platform', '   '),
    ]);

    expect(clashes, isEmpty);
  });

  test('the same post in two halls is one person doing one job', () {
    // The S-140's auxiliary room: a row and its parallel are two slots sharing
    // a key, and the same student cannot be in both — that IS a clash. The
    // point of the test is that the hall does not hide it.
    final clashes = clashesAmong([
      _at(_friday, 'student', 'Bruno C.'),
      _at(_friday, 'student', 'Bruno C.', hall: Hall.aux),
    ]);

    expect(clashes, hasLength(1));
    expect(clashes.single.posts.map((p) => p.hall), [Hall.main, Hall.aux]);
  });

  test('clashes come back in meeting order, then by name', () {
    final clashes = clashesAmong([
      _at(_sunday, 'platform', 'Zoe'),
      _at(_sunday, 'microphone-2', 'Zoe'),
      _at(_friday, 'platform', 'Ana'),
      _at(_friday, 'microphone-2', 'Ana'),
    ]);

    expect(clashes.map((c) => (c.meetingKey, c.displayName)), [
      (_friday, 'Ana'),
      (_sunday, 'Zoe'),
    ]);
  });

  group('the cell a clash flags', () {
    final clash = clashesAmong([
      _at(_sunday, 'microphone-2', 'Bruno C.', programId: 'rota'),
      _at(_sunday, 'weekend-chairman', 'Bruno C.', programId: 'weekend'),
    ]).single;

    test('is each of its rows, in its own program', () {
      expect(
        clash.covers(
          programId: 'rota',
          slotKey: '$_sunday|microphone-2',
          displayName: 'Bruno C.',
        ),
        isTrue,
      );
      expect(
        clash.covers(
          programId: 'weekend',
          slotKey: '$_sunday|weekend-chairman',
          displayName: 'Bruno C.',
        ),
        isTrue,
      );
    });

    test('ignores case and stray spaces, as the rule does', () {
      expect(
        clash.covers(
          programId: 'rota',
          slotKey: '$_sunday|microphone-2',
          displayName: ' bruno c. ',
        ),
        isTrue,
      );
    });

    test('is not the other names sharing the slot', () {
      // Microphone 2 can hold more than one name; only his is flagged.
      expect(
        clash.covers(
          programId: 'rota',
          slotKey: '$_sunday|microphone-2',
          displayName: 'Fabián G.',
        ),
        isFalse,
      );
    });

    test('is not the same slot key in another program', () {
      expect(
        clash.covers(
          programId: 'weekend',
          slotKey: '$_sunday|microphone-2',
          displayName: 'Bruno C.',
        ),
        isFalse,
      );
    });

    test('never an empty cell', () {
      expect(
        clash.covers(
          programId: 'rota',
          slotKey: '$_sunday|microphone-2',
          displayName: '  ',
        ),
        isFalse,
      );
    });
  });

  test('a clash joined by id flags each spelling where it is written', () {
    final clash = clashesAmong([
      _at(_sunday, 'microphone-2', 'Bruno C.', personId: 'p1'),
      _at(_sunday, 'platform', 'Bruno Castro', personId: 'p1'),
    ]).single;

    expect(
      clash.covers(
        programId: 'pg1',
        slotKey: '$_sunday|platform',
        displayName: 'Bruno Castro',
      ),
      isTrue,
    );
  });
}
