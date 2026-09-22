// The catalogue seed against the slots the type actually emits. A post that
// buildSlots names but the seed never creates is a slot pointing at a row no
// congregation has — `positionPart` was exactly that until phase 2.

import 'package:agora/domain/mwb_s140_type.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/week.dart';
import 'package:agora/models/week_type.dart';
import 'package:flutter_test/flutter_test.dart';

const _type = MwbS140Type();

Week _week() => Week(
  date: '3-9 DE AGOSTO',
  weekStart: '2026-08-03',
  reading: 'JEREMÍAS 26-28',
  openingSong: '77',
  middleSong: '16',
  closingSong: '71',
  parts: const [
    Part(section: Section.treasures, number: 1, title: 'Tesoro', minutes: 10),
    Part(section: Section.treasures, number: 2, title: 'Perlas', minutes: 10),
    Part(section: Section.treasures, number: 3, title: 'Lectura', minutes: 4),
    Part(section: Section.ministry, number: 4, title: 'Empiece', minutes: 3),
    Part(
      section: Section.ministry,
      number: 5,
      title: 'Explique',
      minutes: 5,
      isTalk: true,
    ),
    Part(
      section: Section.christianLife,
      number: 6,
      title: 'Necesidades',
      minutes: 15,
    ),
    Part(section: Section.christianLife, number: 7, title: 'EBC', minutes: 30),
  ],
);

List<ProgramSlot> _slots(WeekType weekType) => _type.buildSlots(
  ProgramContext(
    programId: 'pg1',
    anchorDate: '2026-08-03',
    weekType: weekType,
    content: _week(),
    startMinutes: 18 * 60 + 30,
    durationMinutes: 105,
    auxRoom: true,
  ),
);

// Both week types, because the overseer's visit is the one that swaps a row's
// role and so the one that can emit a key the normal week never does.
List<ProgramSlot> _everySlot() => [
  ..._slots(WeekType.normal),
  ..._slots(WeekType.circuitOverseerVisit),
];

void main() {
  final seed = _type.catalogSeed;
  final byKey = {for (final s in seed) s.key: s};

  test('the seed covers every post buildSlots can emit', () {
    final emitted = _everySlot().map((s) => s.positionKey).toSet();

    expect(emitted.difference(byKey.keys.toSet()), isEmpty);
  });

  test('no post is seeded twice', () {
    expect(byKey, hasLength(seed.length));
  });

  test('the seeded capacity holds the slots that reference the post', () {
    for (final slot in _everySlot()) {
      final post = byKey[slot.positionKey]!;
      expect(
        slot.capacityMax,
        lessThanOrEqualTo(post.maxPerMeeting),
        reason: '${post.key} is seeded too narrow for its own slot',
      );
      expect(slot.capacityMin, greaterThanOrEqualTo(post.minPerMeeting));
    }
  });

  test('every post is a midweek post and none is left applying to both', () {
    for (final post in seed) {
      expect(post.appliesTo, PositionAppliesTo.midweek, reason: post.key);
      expect(post.appliesTo.covers(MeetingKind.midweek), isTrue);
      expect(post.appliesTo.covers(MeetingKind.weekend), isFalse);
    }
  });

  test('labels are catalogue names, not the sheet row prefixes', () {
    for (final locale in AppLocale.values) {
      final t = locale.buildSync();
      for (final post in seed) {
        final label = post.label(t);
        expect(label, isNotEmpty, reason: '${post.key} in ${locale.name}');
        // 'Oración:' is what the PDF prints in front of a name; a settings
        // list showing it would be reading the wrong block.
        expect(
          label.endsWith(':'),
          isFalse,
          reason: '${post.key} in ${locale.name} is a sheet prefix',
        );
      }
      expect(midweekMeetingDepartment.label(t), isNotEmpty);
    }
  });

  test('a post only fixes a privilege where an instruction does', () {
    expect(byKey[positionChairman]!.requiresPrivilege, isNotNull);
    for (final post in seed.where((p) => p.key != positionChairman)) {
      expect(post.requiresPrivilege, isNull, reason: post.key);
    }
  });

  test('sortIndex orders the department without ties', () {
    final indices = seed.map((p) => p.sortIndex).toList();

    expect(indices.toSet(), hasLength(indices.length));
    expect(seed.map((p) => p.department.key).toSet(), hasLength(1));
  });
}
