// The hard filter: people in, people out, and nothing weighed yet.
//
// Three rules, and each one is proven here by removing it from
// `eligibility.dart` and watching a test fail by name. The cascade that comes
// next only ever chooses among what this returns, so a rule that is not
// load-bearing here is a rule that is not enforced at all.

import 'package:agora/domain/autofill/eligibility.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:flutter_test/flutter_test.dart';

/// Friday 7 August 2026, the midweek meeting of the design package's month.
const _friday = '2026-08-07|midweek';

Person _person(
  String id, {
  Role privilege = Role.publisher,
  List<String> qualifications = const [],
  bool active = true,
  DateTime? deletedAt,
  String congregationId = 'c1',
}) => Person(
  id: id,
  congregationId: congregationId,
  firstName: id,
  lastName: 'X',
  displayName: id,
  gender: Gender.male,
  privilege: privilege,
  qualifications: qualifications,
  originCongregation: '',
  active: active,
  notes: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
  deletedAt: deletedAt,
);

Position _post({
  String key = 'sound',
  Role? requiresPrivilege,
  bool active = true,
}) => Position(
  id: 'pos-$key',
  congregationId: 'c1',
  programTypeId: ProgramTypeIds.attendantsAv,
  key: key,
  department: 'audio-video',
  sortIndex: 0,
  requiresPrivilege: requiresPrivilege,
  active: active,
  createdAt: DateTime.utc(2026, 7, 1),
  updatedAt: DateTime.utc(2026, 7, 1),
);

List<String> _ids(Iterable<Person> people) => [for (final p in people) p.id];

void main() {
  group('rule 1 — enabled for this post', () {
    test('a recorded qualification for another post excludes', () {
      final filter = Eligibility(
        people: [
          _person('ana', qualifications: const ['sound']),
          _person('beto', qualifications: const ['video']),
        ],
      );

      expect(_ids(filter.forPost(_post(key: 'sound'), _friday)), ['ana']);
    });

    test('no qualifications recorded means eligible for everything', () {
      // The maintainer's ruling on 2026-09-23. A congregation whose directory
      // predates the phase-2 picker has an empty column on every row, and a
      // filter that read that as "qualified for nothing" would return nobody
      // on every real database.
      final filter = Eligibility(people: [_person('ana')]);

      expect(_ids(filter.forPost(_post(key: 'sound'), _friday)), ['ana']);
      expect(_ids(filter.forPost(_post(key: 'platform'), _friday)), ['ana']);
    });
  });

  group('rule 2 — not away on the day of that meeting', () {
    Eligibility filterWith(String start, String end) => Eligibility(
      people: [_person('ana')],
      absences: [
        AbsencePeriod(personId: 'ana', startDate: start, endDate: end),
      ],
    );

    test('an absence over the meeting excludes', () {
      final filter = filterWith('2026-08-03', '2026-08-10');

      expect(filter.forPost(_post(), _friday), isEmpty);
    });

    test('one that ends the day before does not', () {
      final filter = filterWith('2026-08-01', '2026-08-06');

      expect(_ids(filter.forPost(_post(), _friday)), ['ana']);
    });

    test('one that starts the day of it does', () {
      final filter = filterWith('2026-08-07', '2026-08-20');

      expect(filter.forPost(_post(), _friday), isEmpty);
    });

    test('one that ends the day of it does — both ends are included', () {
      final filter = filterWith('2026-08-01', '2026-08-07');

      expect(filter.forPost(_post(), _friday), isEmpty);
    });

    test('one that starts the day after does not', () {
      final filter = filterWith('2026-08-08', '2026-08-20');

      expect(_ids(filter.forPost(_post(), _friday)), ['ana']);
    });

    test('another person\'s absence excludes nobody here', () {
      final filter = Eligibility(
        people: [_person('ana')],
        absences: [
          AbsencePeriod(
            personId: 'beto',
            startDate: '2026-08-01',
            endDate: '2026-08-31',
          ),
        ],
      );

      expect(_ids(filter.forPost(_post(), _friday)), ['ana']);
    });

    test('a period nobody can read excludes nobody', () {
      // The column is written by sync and by a restored backup, and neither
      // validates it. Excluding on a date the code cannot parse would empty a
      // rota over one corrupt row.
      final filter = filterWith('agosto', '2026-08-31');

      expect(_ids(filter.forPost(_post(), _friday)), ['ana']);
    });
  });

  group('rule 3 — holds the privilege the post fixes', () {
    final people = [
      _person('ana', privilege: Role.publisher),
      _person('beto', privilege: Role.ministerialServant),
      _person('caleb', privilege: Role.elder),
    ];

    test('a post that fixes none takes everybody', () {
      final filter = Eligibility(people: people);

      expect(_ids(filter.forPost(_post(), _friday)), ['ana', 'beto', 'caleb']);
    });

    test('a post that asks for an elder takes only elders', () {
      final filter = Eligibility(people: people);

      expect(
        _ids(filter.forPost(_post(requiresPrivilege: Role.elder), _friday)),
        ['caleb'],
      );
    });

    test('a post that asks for a servant takes elders too', () {
      // Standing, not an exact match: an elder is at least a servant, and a
      // congregation that wrote "ministerial servant" on a post did not mean
      // to bar the elders from it.
      final filter = Eligibility(people: people);

      expect(
        _ids(
          filter.forPost(
            _post(requiresPrivilege: Role.ministerialServant),
            _friday,
          ),
        ),
        ['beto', 'caleb'],
      );
    });
  });

  group('who is in the directory at all', () {
    test('a person hidden from the picker is not offered by the engine', () {
      final filter = Eligibility(
        people: [_person('ana', active: false), _person('beto')],
      );

      expect(_ids(filter.forPost(_post(), _friday)), ['beto']);
    });

    test('a deleted person is not offered', () {
      final filter = Eligibility(
        people: [
          _person('ana', deletedAt: DateTime.utc(2026, 7, 1)),
          _person('beto'),
        ],
      );

      expect(_ids(filter.forPost(_post(), _friday)), ['beto']);
    });
  });

  group('a slot whose meeting cannot be read is not fillable', () {
    test('a null meeting key returns nobody', () {
      final filter = Eligibility(people: [_person('ana')]);

      expect(filter.forPost(_post(), null), isEmpty);
    });

    test('a key this build did not write returns nobody', () {
      final filter = Eligibility(people: [_person('ana')]);

      expect(filter.forPost(_post(), '2026-8-7|midweek'), isEmpty);
    });
  });
}
