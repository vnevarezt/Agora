// The clash a person introduces by hand, caught before the paper.
//
// Two programs, two program types, **two different projects**, one congregation:
// the S-140 of the week beginning Monday 3 August and the rota of August 2026.
// They share Friday the 7th, and nothing but the meeting key says so. This is
// the whole gap against Organized, which validates nothing on a manual edit.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/data/db/app_database.dart';
import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/clash.dart';
import 'package:agora/domain/mwb_s140_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/models/week.dart';
import 'package:agora/state/clash_provider.dart';
import 'package:agora/state/dashboard_provider.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/editor_session.dart';
import 'package:agora/state/preview_provider.dart';
import 'package:agora/state/program_reconciler.dart';
import 'package:agora/state/rota_form.dart';

/// Friday midweek, Sunday weekend.
const _settings = CongregationSettings(midweekDay: 4, weekendDay: 6);

const _friday = '2026-08-07|midweek';
const _sunday = '2026-08-09|weekend';

Week _week() => Week(
  date: '3-9 DE AGOSTO',
  weekStart: '2026-08-03',
  parts: const [
    Part(
      section: Section.treasures,
      number: 1,
      title: 'Lectura de la Biblia',
      minutes: 4,
    ),
  ],
);

MeetingClash _clashOf(String meetingKey, List<String> programIds) =>
    MeetingClash(
      meetingKey: meetingKey,
      displayName: 'Bruno C.',
      posts: [
        for (final programId in programIds)
          MeetingAssignment(
            programId: programId,
            meetingKey: meetingKey,
            positionKey: positionMicrophone2,
            slotKey: rotaSlotKey(meetingKey, positionMicrophone2),
            hall: Hall.main,
            displayName: 'Bruno C.',
          ),
      ],
    );

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late String congregationId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    final congregations = container.read(congregationsRepositoryProvider);
    congregationId = await congregations.ensureDefault();
    await congregations.update(
      congregationId,
      name: 'Valle Verde',
      number: '101',
      settings: _settings,
    );
    await container
        .read(positionsRepositoryProvider)
        .seed(congregationId, programTypes.resolve(ProgramTypeIds.mwbS140)!);
    await container
        .read(positionsRepositoryProvider)
        .seed(
          congregationId,
          programTypes.resolve(ProgramTypeIds.attendantsAv)!,
        );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// The week's S-140 in its own project, with its notebook landed.
  Future<String> weekProgram() async {
    final projects = container.read(projectsRepositoryProvider);
    final projectId = await projects.create(
      name: 'Agosto, semanas',
      congregationId: congregationId,
      weeks: const [(start: '2026-08-03', label: '3-9 DE AGOSTO')],
    );
    final programs = await container
        .read(programsRepositoryProvider)
        .byProject(projectId);
    final week = programs.single;
    await container
        .read(programsRepositoryProvider)
        .setContent(week.id, _week(), 'S');
    return week.id;
  }

  /// August's rota, in a different project.
  Future<String> rotaProgram() async {
    final projectId = await container
        .read(projectsRepositoryProvider)
        .create(
          name: 'Agosto, acomodadores',
          congregationId: congregationId,
          weeks: const [],
        );
    const id = 'rota-august';
    await db
        .into(db.programs)
        .insert(
          ProgramsCompanion.insert(
            id: id,
            projectId: projectId,
            programTypeId: ProgramTypeIds.attendantsAv,
            date: '2026-08',
            periodStart: const Value('2026-08-01'),
            periodEnd: const Value('2026-08-31'),
            createdAt: DateTime.utc(2026, 7, 20),
            updatedAt: DateTime.utc(2026, 7, 20),
          ),
        );
    return id;
  }

  Future<void> assign(String programId, String slotKey, List<String> names) =>
      container
          .read(programsRepositoryProvider)
          .saveSlotNames(
            programId: programId,
            slotKey: slotKey,
            hall: Hall.main,
            names: names,
          );

  Future<List<MeetingClash>> settled() async {
    final sub = container.listen(clashesProvider(congregationId), (_, _) {});
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final clashes = container.read(clashesProvider(congregationId));
    sub.close();
    return clashes;
  }

  test('the same brother chairing the midweek and on microphone 2', () async {
    final week = await weekProgram();
    final rota = await rotaProgram();

    await assign(week, chairmanSlotKey, ['Bruno C.']);
    await assign(rota, rotaSlotKey(_friday, positionMicrophone2), ['Bruno C.']);

    final clashes = await settled();

    expect(clashes, hasLength(1));
    expect(clashes.single.meetingKey, _friday);
    expect(clashes.single.displayName, 'Bruno C.');
    expect(clashes.single.posts.map((p) => p.positionKey).toSet(), {
      positionChairman,
      positionMicrophone2,
    });
    expect(clashes.single.posts.map((p) => p.programId).toSet(), {
      week,
      rota,
    }, reason: 'the two programs are in two different projects');
  });

  test('two brothers on the two posts are no clash', () async {
    final week = await weekProgram();
    final rota = await rotaProgram();

    await assign(week, chairmanSlotKey, ['Bruno C.']);
    await assign(rota, rotaSlotKey(_friday, positionMicrophone2), [
      'Fabián G.',
    ]);

    expect(await settled(), isEmpty);
  });

  test('the same posts on different meetings are no clash', () async {
    final week = await weekProgram();
    final rota = await rotaProgram();

    // The chairman is the midweek's; the microphone is the Sunday's.
    await assign(week, chairmanSlotKey, ['Bruno C.']);
    await assign(rota, rotaSlotKey(_sunday, positionMicrophone2), ['Bruno C.']);

    expect(await settled(), isEmpty);
  });

  test(
    'the audited sheet: microphone 2 and the chairman, one Sunday',
    () async {
      final rota = await rotaProgram();

      await assign(rota, rotaSlotKey(_sunday, positionMicrophone2), [
        'Bruno C.',
      ]);
      await assign(rota, rotaSlotKey(_sunday, positionWeekendChairman), [
        'Bruno C.',
      ]);

      final clashes = await settled();

      expect(clashes, hasLength(1));
      expect(clashes.single.meetingKey, _sunday);
      expect(clashes.single.posts.map((p) => p.positionKey).toSet(), {
        positionMicrophone2,
        positionWeekendChairman,
      });
    },
  );

  test('moving the midweek day moves what counts as a clash', () async {
    final week = await weekProgram();
    final rota = await rotaProgram();

    await assign(week, chairmanSlotKey, ['Bruno C.']);
    await assign(rota, rotaSlotKey(_friday, positionMicrophone2), ['Bruno C.']);
    expect(await settled(), hasLength(1));

    // Tuesday now. The S-140's chairman moves to the 4th and the rota's Friday
    // row is not a meeting any more, so the two no longer meet — which is the
    // reason phase 3 refused to freeze the month's dates.
    await container
        .read(congregationsRepositoryProvider)
        .update(
          congregationId,
          name: 'Valle Verde',
          number: '101',
          settings: const CongregationSettings(midweekDay: 1, weekendDay: 6),
        );

    expect(await settled(), isEmpty);
  });

  test('the open rota is shown only the clashes it is part of', () {
    final ours = _clashOf(_friday, ['week', 'rota-august']);
    // Between two other programs of the congregation: real, and not this
    // sheet's to fix.
    final theirs = _clashOf(_sunday, ['week', 'rota-september']);

    final scoped = ProviderContainer(
      overrides: [
        editorRotaProvider.overrideWithValue(
          ProgramRecord(
            id: 'rota-august',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
            projectId: 'proj',
            programTypeId: ProgramTypeIds.attendantsAv,
            revision: 0,
            weekType: WeekType.normal,
            date: '2026-08',
            sortIndex: 0,
            label: '',
            titleOverridesJson: '{}',
          ),
        ),
        editorCongregationIdProvider.overrideWithValue('c1'),
        clashesProvider.overrideWith((ref, id) => [ours, theirs]),
      ],
    );
    addTearDown(scoped.dispose);

    expect(scoped.read(rotaClashesProvider), [ours]);
  });

  test('a gate asked on a cold start still sees the clash', () async {
    final week = await weekProgram();
    final rota = await rotaProgram();
    await assign(week, chairmanSlotKey, ['Bruno C.']);
    await assign(rota, rotaSlotKey(_friday, positionMicrophone2), ['Bruno C.']);

    // Nothing has listened yet, so the synchronous list answers before the
    // rows arrive — which is the export that would have gone through unasked.
    expect(container.read(clashesProvider(congregationId)), isEmpty);
    final settled = settledClashesProvider(congregationId);
    final sub = container.listen(settled, (_, _) {});
    addTearDown(sub.close);
    expect(await container.read(settled.future), hasLength(1));
  });

  test('an export is asked only about the clashes its sheet prints', () async {
    final ours = _clashOf(_friday, ['week-31', 'rota-august']);
    final theirs = _clashOf(_sunday, ['week-40', 'rota-september']);
    final scoped = ProviderContainer(
      overrides: [
        sheetProgramIdsProvider.overrideWithValue({'week-31', 'week-32'}),
        editorCongregationIdProvider.overrideWithValue('c1'),
        settledClashesProvider.overrideWith((ref, id) async => [ours, theirs]),
      ],
    );
    addTearDown(scoped.dispose);

    expect(await scoped.read(exportClashesProvider.future), [ours]);
  });

  test('nothing on the sheet, nothing to ask about', () async {
    final scoped = ProviderContainer(
      overrides: [
        sheetProgramIdsProvider.overrideWithValue(const {}),
        settledClashesProvider.overrideWith(
          (ref, id) async => [
            _clashOf(_friday, ['week-31', 'rota-august']),
          ],
        ),
      ],
    );
    addTearDown(scoped.dispose);

    expect(await scoped.read(exportClashesProvider.future), isEmpty);
  });
}
