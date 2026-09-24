// The registry's whole job is to resolve a string that came out of the
// database. That string can name a program type this build has never heard of
// — a congregation syncing from a peer running a newer Agora — and the answer
// has to be "I don't know it", not an exception. A throw here takes the editor
// down for a row the user cannot even see.

import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/week_type.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeType implements ProgramTypeDefinition {
  @override
  final String id;

  _FakeType(this.id);

  @override
  String label(Translations tr) => id;

  @override
  Cadence get cadence => Cadence.weekly;

  @override
  MeetingKind? get meetingKind => MeetingKind.midweek;

  @override
  DateRange periodOf(ProgramContext c) =>
      DateRange(DateTime(2026, 8, 3), DateTime(2026, 8, 9));

  @override
  List<PositionSeed> get catalogSeed => const [];

  @override
  List<ProgramSlot> buildSlots(ProgramContext c) => const [];

  @override
  ProgramLayout buildLayout(ProgramContext c) => const ScheduleLayout(
    ProgramSchedule(
      opening: [],
      treasures: [],
      ministry: [],
      christianLife: [],
      actualMinutes: 0,
    ),
  );

  @override
  PrintAffinity get printAffinity => (
    replacement: ReplacementCadence.weekly,
    audience: PrintAudience.congregation,
    rowAxis: PrintRowAxis.time,
  );
}

ProgramContext _context() => const ProgramContext(
  programId: 'p1',
  anchorDate: '2026-08-03',
  weekType: WeekType.normal,
  content: null,
  startMinutes: 18 * 60 + 30,
  durationMinutes: 105,
  auxRoom: false,
);

void main() {
  group('ProgramTypeRegistry', () {
    test('resolves a registered id', () {
      final mwb = _FakeType('mwb-s140');
      final registry = ProgramTypeRegistry([mwb]);

      expect(registry.resolve('mwb-s140'), same(mwb));
      expect(registry.knows('mwb-s140'), isTrue);
      expect(registry.all, [mwb]);
    });

    test('an unknown id returns null and does not throw', () {
      final registry = ProgramTypeRegistry([_FakeType('mwb-s140')]);

      expect(registry.resolve('attendants-av'), isNull);
      expect(registry.knows('attendants-av'), isFalse);
      expect(registry.resolve(''), isNull);
    });

    // The list is hand-maintained, which is the shape every phase 0 defect
    // took. A duplicate would silently shadow one of the two definitions.
    test(
      'two definitions claiming the same id is rejected at construction',
      () {
        expect(
          () => ProgramTypeRegistry([
            _FakeType('mwb-s140'),
            _FakeType('mwb-s140'),
          ]),
          throwsArgumentError,
        );
      },
    );
  });

  group('ProgramSlot', () {
    test('main and auxiliary slots of one row are distinct', () {
      const main = ProgramSlot(
        slotKey: 'te2',
        positionKey: 'student',
        hall: Hall.main,
        capacityMin: 1,
        capacityMax: 1,
      );
      const aux = ProgramSlot(
        slotKey: 'te2:aux',
        positionKey: 'student',
        hall: Hall.aux,
        capacityMin: 1,
        capacityMax: 1,
      );

      expect(main.slotKey, isNot(aux.slotKey));
      expect(main.target, SlotTarget.person);
    });
  });

  group('DateRange', () {
    test('a single day is a range of one day', () {
      final d = DateTime(2026, 8, 3);
      expect(DateRange(d, d).days, 1);
    });

    test('spans the end date inclusively', () {
      expect(DateRange(DateTime(2026, 8, 3), DateTime(2026, 8, 9)).days, 7);
    });

    test('rejects an end before its start', () {
      expect(
        () => DateRange(DateTime(2026, 8, 9), DateTime(2026, 8, 3)),
        throwsArgumentError,
      );
    });
  });

  test('a context carries what a type needs to derive its own slots', () {
    expect(_context().anchorDate, '2026-08-03');
  });
}
