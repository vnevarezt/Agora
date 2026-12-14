// The rota as it is filled in: grouped by meeting, not by post.
//
// The printed sheet is the other way round, and that is the point — the sheet
// is read to find out who is on tonight, this screen is worked through one
// meeting at a time, and "one person, one post per meeting" is only checkable
// while a meeting is in front of you.

import 'package:agora/data/db/app_database.dart';
import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/clash.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/models/member_capabilities.dart';
import 'package:agora/state/clash_provider.dart';
import 'package:agora/state/editor_session.dart';
import 'package:agora/state/rota_form.dart';
import 'package:agora/state/sync_provider.dart';
import 'package:agora/state/ui_state.dart';
import 'package:agora/ui/widgets/app_button.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/workspace/assignee_button.dart';
import 'package:agora/ui/workspace/rota_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _type = AttendantsAvType();
const _settings = CongregationSettings(midweekDay: 4, weekendDay: 6);

Position _post(PositionSeed seed) => Position(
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
  createdAt: DateTime.utc(2026, 7, 1),
  updatedAt: DateTime.utc(2026, 7, 1),
);

RotaLayout _oneMeeting(MeetingKind kind) =>
    _type.buildLayout(
          ProgramContext(
            programId: 'pg1',
            anchorDate: '2026-08-01',
            weekType: WeekType.normal,
            content: null,
            startMinutes: 0,
            durationMinutes: 0,
            auxRoom: false,
            meetings: [
              MeetingOccurrence(
                DateTime.utc(2026, 8, kind == MeetingKind.weekend ? 2 : 7),
                kind,
              ),
            ],
            positions: [for (final s in _type.catalogSeed) _post(s)],
          ),
        )
        as RotaLayout;

RotaLayout _august() =>
    _type.buildLayout(
          ProgramContext(
            programId: 'pg1',
            anchorDate: '2026-08-01',
            weekType: WeekType.normal,
            content: null,
            startMinutes: 0,
            durationMinutes: 0,
            auxRoom: false,
            meetings: meetingsBetween(
              DateTime.utc(2026, 8, 1),
              DateTime.utc(2026, 8, 31),
              _settings,
            ),
            positions: [for (final s in _type.catalogSeed) _post(s)],
          ),
        )
        as RotaLayout;

final _rota = ProgramRecord(
  id: 'pg1',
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
);

MeetingAssignment _row(String programId, String positionKey, String name) =>
    MeetingAssignment(
      programId: programId,
      meetingKey: '2026-08-07|midweek',
      positionKey: positionKey,
      slotKey: rotaSlotKey('2026-08-07|midweek', positionKey),
      hall: Hall.main,
      displayName: name,
    );

void main() {
  final es = AppLocale.es.buildSync();

  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    Assignments assignments = Assignments.empty,
    bool canEdit = true,
    RotaLayout? layout,
    MemberCapabilities rights = MemberCapabilities.founder,
    List<MeetingClash> clashes = const [],
  }) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    container = ProviderContainer(
      overrides: [
        rotaLayoutProvider.overrideWithValue(layout ?? _august()),
        rotaAssignmentsProvider.overrideWith(
          (ref) => Stream.value(assignments),
        ),
        canEditOpenProgramProvider.overrideWithValue(canEdit),
        editorCongregationIdProvider.overrideWithValue('c1'),
        rightsProvider.overrideWith((ref, id) => rights),
        editorRotaProvider.overrideWithValue(_rota),
        rotaClashesProvider.overrideWithValue(clashes),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(pizarra.light, Brightness.light),
            home: const Scaffold(body: RotaPanel()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('a meeting is one block, headed by its own day', (tester) async {
    await pump(tester);

    // Nine meetings in August 2026 with Friday/Sunday. The list is lazy, so
    // only the first few are built — finding the first is what says the
    // grouping is by meeting.
    expect(find.text('DOM 2'), findsOneWidget);
    expect(find.text('VIE 7'), findsOneWidget);
  });

  testWidgets('a midweek meeting does not ask for a weekend post', (
    tester,
  ) async {
    final chairman = es.positions.weekendChairman.toUpperCase();
    final entrance = es.positions.entranceAttendant.toUpperCase();

    await pump(tester, layout: _oneMeeting(MeetingKind.midweek));

    // The sheet keeps the weekend columns on a midweek row so its table stays
    // rectangular; a screen asking for a name nobody can give is a dead
    // control, so here the post is simply absent.
    expect(find.text(entrance), findsOneWidget);
    expect(find.text(chairman), findsNothing);

    await pump(tester, layout: _oneMeeting(MeetingKind.weekend));

    expect(find.text(chairman), findsOneWidget);
  });

  testWidgets('an unfilled post offers exactly one empty slot', (tester) async {
    // Entrance takes up to three names. Three dashed boxes under every
    // attendant post would read as three jobs nobody has done, so one meeting
    // with ten posts is ten buttons, not sixteen.
    await pump(tester, layout: _oneMeeting(MeetingKind.midweek));

    expect(find.byType(AssigneeButton), findsNWidgets(10));
  });

  testWidgets('a post with two names offers a third, and no more', (
    tester,
  ) async {
    await pump(
      tester,
      layout: _oneMeeting(MeetingKind.midweek),
      assignments: Assignments({
        rotaSlotKey('2026-08-07|midweek', positionEntranceAttendant): [
          'Samuel S.',
          'Tomás U.',
        ],
      }, const {}),
    );

    // Two names plus one empty on entrance, one empty on each of the nine
    // others.
    expect(find.byType(AssigneeButton), findsNWidgets(12));

    await pump(
      tester,
      layout: _oneMeeting(MeetingKind.midweek),
      assignments: Assignments({
        rotaSlotKey('2026-08-07|midweek', positionEntranceAttendant): [
          'Samuel S.',
          'Tomás U.',
          'Marcos N.',
        ],
      }, const {}),
    );

    // Full at three: the post stops offering another.
    expect(find.byType(AssigneeButton), findsNWidgets(12));
  });

  testWidgets('a filled post shows the name and room for one more', (
    tester,
  ) async {
    await pump(
      tester,
      layout: _oneMeeting(MeetingKind.weekend),
      assignments: Assignments({
        rotaSlotKey('2026-08-02|weekend', positionEntranceAttendant): [
          'Samuel S.',
        ],
      }, const {}),
    );

    expect(find.text('Samuel S.'), findsOneWidget);
  });

  testWidgets('a member who may not edit sees names but no controls', (
    tester,
  ) async {
    await pump(
      tester,
      canEdit: false,
      layout: _oneMeeting(MeetingKind.weekend),
      assignments: Assignments({
        rotaSlotKey('2026-08-02|weekend', positionEntranceAttendant): [
          'Samuel S.',
        ],
      }, const {}),
    );

    expect(find.text('Samuel S.'), findsOneWidget);
    final buttons = tester.widgetList<AssigneeButton>(
      find.byType(AssigneeButton),
    );
    expect(buttons, isNotEmpty);
    expect(buttons.every((b) => b.onTap == null), isTrue);
  });

  testWidgets('a rota with no month explains itself', (tester) async {
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            rotaLayoutProvider.overrideWithValue(null),
            rotaAssignmentsProvider.overrideWith(
              (ref) => Stream.value(Assignments.empty),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(pizarra.light, Brightness.light),
            home: const Scaffold(body: RotaPanel()),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(es.rota.emptyTitle), findsOneWidget);
  });

  testWidgets('the sheet is where the catalogue is configured from', (
    tester,
  ) async {
    await pump(tester, layout: _oneMeeting(MeetingKind.midweek));

    // The spec puts configuration where the work is: somebody finds a post
    // missing while filling the month in, not while reading settings.
    final link = find.widgetWithText(AppButton, es.rota.configure);
    expect(link, findsOneWidget);
    expect(container.read(appSectionProvider), AppSection.home);

    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pump();

    expect(container.read(appSectionProvider), AppSection.settings);
    expect(container.read(settingsTabProvider), SettingsTab.congregation);
  });

  testWidgets('a member without the capability is not offered it', (
    tester,
  ) async {
    await pump(
      tester,
      layout: _oneMeeting(MeetingKind.midweek),
      rights: const MemberCapabilities(editTypes: ['mwb-s140']),
    );

    // They would only reach a read-only card: the catalogue screen is gated
    // by the same capability, per program type.
    expect(find.widgetWithText(AppButton, es.rota.configure), findsNothing);
  });

  testWidgets('a name on two posts at one meeting is flagged where written', (
    tester,
  ) async {
    // The other post is the midweek chairman's, in a program this screen
    // never shows: the cell is all there is to see it by.
    await pump(
      tester,
      layout: _oneMeeting(MeetingKind.midweek),
      assignments: Assignments({
        rotaSlotKey('2026-08-07|midweek', positionEntranceAttendant): [
          'Samuel S.',
          'Tomás U.',
        ],
      }, const {}),
      clashes: [
        MeetingClash(
          meetingKey: '2026-08-07|midweek',
          displayName: 'Samuel S.',
          posts: [
            _row('pg1', positionEntranceAttendant, 'Samuel S.'),
            _row('week-31', 'chairman', 'Samuel S.'),
          ],
        ),
      ],
    );

    expect(find.text(es.rota.clash(name: 'Samuel S.')), findsOneWidget);
    AssigneeButton cell(String name) => tester.widget<AssigneeButton>(
      find.ancestor(of: find.text(name), matching: find.byType(AssigneeButton)),
    );
    expect(cell('Samuel S.').flagged, isTrue);
    expect(cell('Tomás U.').flagged, isFalse);
  });

  testWidgets('a clash elsewhere in the congregation flags nothing here', (
    tester,
  ) async {
    await pump(
      tester,
      layout: _oneMeeting(MeetingKind.midweek),
      assignments: Assignments({
        rotaSlotKey('2026-08-07|midweek', positionEntranceAttendant): [
          'Samuel S.',
        ],
      }, const {}),
      clashes: [
        MeetingClash(
          meetingKey: '2026-08-07|midweek',
          displayName: 'Samuel S.',
          posts: [
            _row('other-rota', positionEntranceAttendant, 'Samuel S.'),
            _row('week-31', 'chairman', 'Samuel S.'),
          ],
        ),
      ],
    );

    expect(find.text(es.rota.clash(name: 'Samuel S.')), findsNothing);
    expect(
      tester
          .widgetList<AssigneeButton>(find.byType(AssigneeButton))
          .any((b) => b.flagged),
      isFalse,
    );
  });
}
