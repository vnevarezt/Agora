// The seed of `attendants-av`, before it emits any slot. What is checkable at
// this point is the catalogue itself: the sixteen posts of the source
// catalogue, their departments, and the invariants phase 2 proved a seed can
// break silently — a duplicate key, a label read out of the sheet's block
// instead of the catalogue's, a privilege nobody published.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:flutter_test/flutter_test.dart';

const _type = AttendantsAvType();

ProgramContext _context({String anchorDate = '2026-08-01'}) => ProgramContext(
  programId: 'pg1',
  anchorDate: anchorDate,
  weekType: WeekType.normal,
  content: null,
  startMinutes: 19 * 60 + 30,
  durationMinutes: 105,
  auxRoom: false,
);

void main() {
  final seed = _type.catalogSeed;
  final byKey = {for (final s in seed) s.key: s};

  group('the catalogue seed', () {
    test('is the sixteen posts of the source catalogue', () {
      expect(seed, hasLength(16));
    });

    test('no post is seeded twice', () {
      expect(byKey, hasLength(seed.length));
    });

    test('is chunked into the three departments the sheet prints', () {
      final byDepartment = <String, int>{};
      for (final post in seed) {
        byDepartment[post.department.key] =
            (byDepartment[post.department.key] ?? 0) + 1;
      }

      expect(byDepartment, {
        attendantsDepartment.key: 4,
        audioVideoDepartment.key: 6,
        weekendDepartment.key: 6,
      });
    });

    test('sortIndex orders the whole catalogue without ties', () {
      final indices = seed.map((p) => p.sortIndex).toList();

      expect(indices.toSet(), hasLength(indices.length));
      // sortIndex is per congregation and type, not per department: the
      // settings card reindexes the full list, so two departments sharing an
      // index would collide the first time a post is moved.
      expect(indices, List.generate(seed.length, (i) => i));
    });

    test('the weekend department is the only one restricted to a meeting', () {
      for (final post in seed) {
        final expected = post.department.key == weekendDepartment.key
            ? PositionAppliesTo.weekend
            : PositionAppliesTo.both;
        expect(post.appliesTo, expected, reason: post.key);
      }
    });

    test('an attendant covers both meetings and a weekend post does not', () {
      final entrance = byKey[positionEntranceAttendant]!;
      expect(entrance.appliesTo.covers(MeetingKind.midweek), isTrue);
      expect(entrance.appliesTo.covers(MeetingKind.weekend), isTrue);

      final chairman = byKey[positionWeekendChairman]!;
      expect(chairman.appliesTo.covers(MeetingKind.midweek), isFalse);
      expect(chairman.appliesTo.covers(MeetingKind.weekend), isTrue);
    });

    test('only entrance and auditorium stack more than one name', () {
      for (final post in seed) {
        final stacks =
            post.key == positionEntranceAttendant ||
            post.key == positionAuditoriumAttendant;
        expect(post.minPerMeeting, 1, reason: post.key);
        expect(post.maxPerMeeting, stacks ? 3 : 1, reason: post.key);
      }
    });

    test('no post fixes a privilege nobody published', () {
      for (final post in seed) {
        expect(post.requiresPrivilege, isNull, reason: post.key);
      }
    });

    test('every post is filled by a person, none by a group', () {
      // The cleaning rota is the one assigned by group, and it is a separate
      // program: a group target appearing here means its strip was folded
      // into this catalogue by mistake.
      for (final post in seed) {
        expect(post.target, SlotTarget.person, reason: post.key);
      }
    });

    test('labels are catalogue names, not the sheet row prefixes', () {
      for (final locale in AppLocale.values) {
        final t = locale.buildSync();
        for (final post in seed) {
          final label = post.label(t);
          expect(label, isNotEmpty, reason: '${post.key} in ${locale.name}');
          expect(
            label.endsWith(':'),
            isFalse,
            reason: '${post.key} in ${locale.name} is a sheet prefix',
          );
        }
        for (final department in [
          attendantsDepartment,
          audioVideoDepartment,
          weekendDepartment,
        ]) {
          expect(
            department.label(t),
            isNotEmpty,
            reason: '${department.key} in ${locale.name}',
          );
        }
      }
    });

    test('no key collides with another post of the same type', () {
      // Keys are stored, and the catalogue is keyed by (congregation, type,
      // key). A collision inside one type would silently merge two posts.
      expect(
        byKey.keys,
        containsAll(<String>[
          positionEntranceAttendant,
          positionAuditoriumAttendant,
          positionParkingAttendant,
          positionSecurity,
          positionSound,
          positionVideo,
          positionMicrophone1,
          positionMicrophone2,
          positionPlatform,
          positionVideoConference,
          positionWeekendChairman,
          positionOpeningPrayer,
          positionPublicTalkSpeaker,
          positionWatchtowerConductor,
          positionWatchtowerReader,
          positionClosingPrayer,
        ]),
      );
    });
  });

  group('periodOf', () {
    test('a month runs from its first day to its last', () {
      final period = _type.periodOf(_context())!;

      expect(period.start, DateTime.utc(2026, 8, 1));
      expect(period.end, DateTime.utc(2026, 8, 31));
      expect(period.days, 31);
    });

    test('an anchor inside the month still covers the whole month', () {
      final period = _type.periodOf(_context(anchorDate: '2026-08-17'))!;

      expect(period.start, DateTime.utc(2026, 8, 1));
      expect(period.end, DateTime.utc(2026, 8, 31));
    });

    test('February is read off the calendar, not a table', () {
      expect(_type.periodOf(_context(anchorDate: '2028-02-09'))!.days, 29);
      expect(_type.periodOf(_context(anchorDate: '2027-02-09'))!.days, 28);
    });

    test('December does not roll into month thirteen', () {
      final period = _type.periodOf(_context(anchorDate: '2026-12-05'))!;

      expect(period.end, DateTime.utc(2026, 12, 31));
    });

    test('a program whose date was never resolved has no period', () {
      expect(_type.periodOf(_context(anchorDate: '')), isNull);
      expect(_type.periodOf(_context(anchorDate: '2026-13-01')), isNull);
    });
  });

  group('the registry', () {
    test('resolves the stored id to this type', () {
      expect(
        programTypes.resolve(ProgramTypeIds.attendantsAv),
        isA<AttendantsAvType>(),
      );
    });

    test('it is monthly, and its sheet is replaced monthly', () {
      expect(_type.cadence, Cadence.monthly);
      expect(_type.printAffinity.replacement, ReplacementCadence.monthly);
      expect(_type.printAffinity.audience, PrintAudience.congregation);
    });

    test('its rows are meetings, which is not the S-140 axis', () {
      // The paper guide's third test: a sheet whose rows are the meetings of
      // a month does not share paper with one whose rows are the parts of a
      // week.
      expect(_type.printAffinity.rowAxis, PrintRowAxis.meeting);
      expect(
        programTypes.resolve(ProgramTypeIds.mwbS140)!.printAffinity.rowAxis,
        isNot(PrintRowAxis.meeting),
      );
    });

    test('registering a second type did not shadow the first', () {
      expect(programTypes.all, hasLength(2));
      expect(programTypes.knows(ProgramTypeIds.mwbS140), isTrue);
      expect(programTypes.knows(ProgramTypeIds.attendantsAv), isTrue);
    });

    test('a duplicate id is still refused at construction', () {
      expect(
        () =>
            ProgramTypeRegistry(const [AttendantsAvType(), AttendantsAvType()]),
        throwsArgumentError,
      );
    });
  });
}
