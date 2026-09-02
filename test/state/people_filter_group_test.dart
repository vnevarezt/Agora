// filterPeople's group axis: null does not filter, '' selects the ungrouped.

import 'package:flutter_test/flutter_test.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/people_provider.dart';

void main() {
  Person person(String id, String name, {String? groupId}) => Person(
    id: id,
    congregationId: 'c1',
    firstName: '',
    lastName: '',
    displayName: name,
    gender: Gender.male,
    privilege: Role.publisher,
    qualifications: const [],
    originCongregation: '',
    active: true,
    notes: '',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    groupId: groupId,
  );

  final people = [
    person('p1', 'Hugo I.', groupId: 'g1'),
    person('p2', 'Ana L.'),
    person('p3', 'Bruno C.', groupId: 'g2'),
  ];

  test('a null groupId does not filter', () {
    expect(filterPeople(people).map((p) => p.id), ['p1', 'p2', 'p3']);
  });

  test('a group id keeps only that group', () {
    expect(filterPeople(people, groupId: 'g1').map((p) => p.id), ['p1']);
  });

  test('the empty string selects the ungrouped', () {
    expect(
      filterPeople(
        people,
        groupId: '',
        knownGroupIds: {'g1', 'g2'},
      ).map((p) => p.id),
      ['p2'],
    );
  });

  test('a dangling groupId counts as ungrouped, not as its own group', () {
    final withDangling = [...people, person('p4', 'Carla D.', groupId: 'gone')];
    expect(
      filterPeople(
        withDangling,
        groupId: '',
        knownGroupIds: {'g1', 'g2'},
      ).map((p) => p.id),
      ['p2', 'p4'],
    );
    // Nor does it ever surface under a live group's pill.
    expect(
      filterPeople(
        withDangling,
        groupId: 'g1',
        knownGroupIds: {'g1', 'g2'},
      ).map((p) => p.id),
      ['p1'],
    );
  });
}
