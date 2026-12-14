import 'package:agora/data/db/app_database.dart';
import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/clash.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/member_capabilities.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/assignment_ops.dart';
import 'package:agora/state/clash_provider.dart';
import 'package:agora/state/editor_session.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';
import 'package:agora/state/rota_form.dart';
import 'package:agora/state/sync_provider.dart';
import 'package:agora/ui/picker/person_picker_panel.dart';
import 'package:agora/ui/theme/dimens.dart';
import 'package:agora/ui/workspace/part_card.dart';
import 'package:agora/ui/workspace/part_presentation.dart';
import 'package:agora/ui/workspace/rota_panel.dart';
import 'package:flutter/material.dart';
// Override is not on flutter_riverpod's main entrypoint.
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'catalog.dart';

/// The two surfaces the other golden files could not reach, because each reads
/// providers rather than taking everything as arguments. They are plain
/// `Provider`s, so a value override is the whole fixture — no database, no
/// workbook, no form.
final _sunday = DateTime.utc(2026, 8, 2);

void main() {
  setUpAll(loadAppFonts);

  final now = DateTime.utc(2026, 7, 6);
  Person person(String name, Role privilege, {Gender gender = Gender.male}) =>
      Person(
        id: name,
        congregationId: 'c1',
        firstName: name.split(' ').first,
        lastName: name.split(' ').last,
        displayName: name,
        gender: gender,
        privilege: privilege,
        qualifications: const [],
        originCongregation: '',
        active: true,
        notes: '',
        createdAt: now,
        updatedAt: now,
      );

  final people = [
    person('Ana Rodríguez', Role.publisher, gender: Gender.female),
    person('Bruno Silva', Role.elder),
    person('Carla Méndez', Role.publisher, gender: Gender.female),
    person('Diego Fuentes', Role.ministerialServant),
  ];

  List<Override> overrides() => [
    activePeopleKeyedProvider.overrideWithValue([
      for (final p in people) (key: p.displayName.toLowerCase(), person: p),
    ]),
    recentPeopleProvider.overrideWithValue(people.take(2).toList()),
    canEditOpenProgramProvider.overrideWithValue(true),
    // The picker reads groupsProvider to section its list; without this it
    // falls through to groupsStreamProvider -> dbProvider, which throws
    // outside an unlocked session.
    groupsProvider.overrideWithValue(const []),
  ];

  /// A numbered ministry part, which is the shape with the most on it: a time,
  /// a duration, a title out of the workbook and two named slots.
  final part = PartView(
    id: 'p1',
    kind: PartKind.role,
    time: '19:35',
    title: 'Empiece conversaciones',
    durationLabel: '3 min',
    titleFromWorkbook: true,
    slots: const [
      SlotSpec(label: 'Estudiante', ref: ChairmanSlot(), maxLength: 40),
      SlotSpec(label: 'Ayudante', ref: ChairmanSlot(), maxLength: 40),
    ],
  );

  final fixedLine = PartView(
    id: 'p2',
    kind: PartKind.fixedLine,
    time: '19:00',
    title: 'Canción 12 y oración',
    fixedTag: 'Cántico',
  );

  // One Sunday of the rota: every department has posts at a weekend meeting,
  // which is the row with the most on it.
  const rotaType = AttendantsAvType();
  Position post(PositionSeed seed) => Position(
    id: 'pos-${seed.key}',
    congregationId: 'c1',
    programTypeId: ProgramTypeIds.attendantsAv,
    key: seed.key,
    department: seed.department.key,
    sortIndex: seed.sortIndex,
    minPerMeeting: seed.minPerMeeting,
    maxPerMeeting: seed.maxPerMeeting,
    appliesTo: seed.appliesTo,
    targetKind: seed.target,
    rotation: seed.rotation,
    createdAt: now,
    updatedAt: now,
  );
  final rotaLayout =
      rotaType.buildLayout(
            ProgramContext(
              programId: 'pg1',
              anchorDate: '2026-08-01',
              weekType: WeekType.normal,
              content: null,
              startMinutes: 0,
              durationMinutes: 0,
              auxRoom: false,
              meetings: [MeetingOccurrence(_sunday, MeetingKind.weekend)],
              positions: [
                for (final seed in rotaType.catalogSeed)
                  if (seed.department.key == attendantsDepartment.key)
                    post(seed),
              ],
            ),
          )
          as RotaLayout;
  final rotaNames = Assignments({
    rotaSlotKey('2026-08-02|weekend', positionEntranceAttendant): const [
      'Ana Rodríguez',
      'Bruno Silva',
    ],
    rotaSlotKey('2026-08-02|weekend', positionAuditoriumAttendant): const [
      'Carla Méndez',
    ],
  }, const {});

  // Bruno is also down for a post in another program that Sunday, so his
  // entrance cell carries the clash: the border and the line under it.
  final rotaClash = MeetingClash(
    meetingKey: '2026-08-02|weekend',
    displayName: 'Bruno Silva',
    posts: [
      for (final (programId, positionKey) in [
        ('pg1', positionEntranceAttendant),
        ('weekend-31', 'weekend-chairman'),
      ])
        MeetingAssignment(
          programId: programId,
          meetingKey: '2026-08-02|weekend',
          positionKey: positionKey,
          slotKey: rotaSlotKey('2026-08-02|weekend', positionKey),
          hall: Hall.main,
          displayName: 'Bruno Silva',
        ),
    ],
  );
  final rotaProgram = ProgramRecord(
    id: 'pg1',
    createdAt: now,
    updatedAt: now,
    projectId: 'proj',
    programTypeId: ProgramTypeIds.attendantsAv,
    revision: 0,
    weekType: WeekType.normal,
    date: '2026-08',
    sortIndex: 0,
    label: '',
    titleOverridesJson: '{}',
  );

  for (final mode in [
    (name: 'light', brightness: Brightness.light),
    (name: 'dark', brightness: Brightness.dark),
  ]) {
    testWidgets('workspace · ${mode.name}', (tester) async {
      await expectGolden(
        tester,
        GoldenPage(
          brightness: mode.brightness,
          overrides: overrides(),
          children: [
            goldenRow('PartCard · fixed line', [
              SizedBox(width: 520, child: PartCard(view: fixedLine)),
            ]),
            goldenRow('PartCard · role, two slots, unassigned', [
              SizedBox(width: 520, child: PartCard(view: part)),
            ]),
          ],
        ),
        'workspace_${mode.name}',
        size: const Size(600, 420),
      );
    });

    testWidgets('rota · ${mode.name}', (tester) async {
      await expectGolden(
        tester,
        GoldenPage(
          brightness: mode.brightness,
          overrides: [
            ...overrides(),
            rotaLayoutProvider.overrideWithValue(rotaLayout),
            rotaAssignmentsProvider.overrideWith(
              (ref) => Stream.value(rotaNames),
            ),
            editorCongregationIdProvider.overrideWithValue('c1'),
            rightsProvider.overrideWith(
              (ref, id) => MemberCapabilities.founder,
            ),
            editorRotaProvider.overrideWithValue(rotaProgram),
            rotaClashesProvider.overrideWithValue([rotaClash]),
          ],
          children: [
            goldenRow('RotaPanel · one meeting, partly filled, one clash', [
              const SizedBox(width: 520, height: 900, child: RotaPanel()),
            ]),
          ],
        ),
        'rota_${mode.name}',
        size: const Size(600, 1020),
      );
    });

    testWidgets('picker · ${mode.name}', (tester) async {
      await expectGolden(
        tester,
        GoldenPage(
          brightness: mode.brightness,
          overrides: overrides(),
          children: [
            goldenRow('PersonPickerPanel', [
              SizedBox(
                width: Dimens.pickerW,
                height: Dimens.pickerMaxH,
                child: const PersonPickerPanel(
                  roleLabel: 'Estudiante',
                  current: '',
                  maxLength: 40,
                ),
              ),
            ]),
          ],
        ),
        'picker_${mode.name}',
        size: const Size(420, 560),
      );
    });
  }
}
