// Autofill from the rota: a proposal first, a write only once it is accepted.
//
// The maintainer's ruling of 2026-09-23 is the thing under test here — the
// spread and the posts nobody can take are on screen before anything reaches
// the paper, and dismissing the proposal leaves the month as it was.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/cascade.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/domain/rota_labels.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/member_capabilities.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/autofill_provider.dart';
import 'package:agora/state/editor_session.dart';
import 'package:agora/state/rota_form.dart';
import 'package:agora/state/sync_provider.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/widgets/app_button.dart';
import 'package:agora/ui/workspace/rota_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _type = AttendantsAvType();
const _friday = '2026-08-07|midweek';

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

final _layout =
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
              MeetingOccurrence(DateTime.utc(2026, 8, 7), MeetingKind.midweek),
            ],
            positions: [for (final s in _type.catalogSeed) _post(s)],
          ),
        )
        as RotaLayout;

ProgramSlot _slot(String positionKey) => ProgramSlot(
  slotKey: rotaSlotKey(_friday, positionKey),
  positionKey: positionKey,
  hall: Hall.main,
  capacityMin: 1,
  capacityMax: 1,
  meetingKey: _friday,
);

/// Three names over two people, one of them twice: a spread of 1 to 2. The
/// third person was offered and got nothing, which is a zero in the load and
/// not somebody served.
final _withNames = AutofillProposal(
  filled: [
    AutofillFilled(_slot(positionEntranceAttendant), 'p1'),
    AutofillFilled(_slot(positionMicrophone2), 'p2'),
    AutofillFilled(_slot(positionAuditoriumAttendant), 'p1'),
  ],
  unfilled: const [],
  loadByPerson: const {'p1': 2, 'p2': 1, 'p3': 0},
);

const _full = AutofillProposal(filled: [], unfilled: [], loadByPerson: {});

class _RecordingActions extends AutofillActions {
  _RecordingActions(super.ref);

  final applied = <AutofillProposal>[];

  @override
  Future<void> apply(AutofillProposal proposal) async => applied.add(proposal);
}

class _FailingActions extends AutofillActions {
  _FailingActions(super.ref);

  @override
  Future<void> apply(AutofillProposal proposal) =>
      Future.error(StateError('disk full'));
}

void main() {
  final es = AppLocale.es.buildSync();

  late ProviderContainer container;

  String postLabel(String positionKey) {
    for (final band in _layout.bands) {
      for (final column in band.columns) {
        if (column.positionKey == positionKey) {
          return rotaColumnLabel(es, ProgramTypeIds.attendantsAv, column);
        }
      }
    }
    throw StateError('no column $positionKey');
  }

  Future<void> pump(
    WidgetTester tester, {
    required AutofillProposal? proposal,
    bool canEdit = true,
    AutofillActions Function(Ref ref) actions = _RecordingActions.new,
  }) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    container = ProviderContainer(
      overrides: [
        rotaLayoutProvider.overrideWithValue(_layout),
        rotaAssignmentsProvider.overrideWith(
          (ref) => Stream.value(Assignments.empty),
        ),
        canEditOpenProgramProvider.overrideWithValue(canEdit),
        editorCongregationIdProvider.overrideWithValue('c1'),
        rightsProvider.overrideWith((ref, id) => MemberCapabilities.founder),
        rotaAutofillProvider.overrideWithValue(proposal),
        autofillActionsProvider.overrideWith(actions),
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
  }

  Finder button(String label) => find.widgetWithText(AppButton, label);

  Future<void> openProposal(WidgetTester tester) async {
    await tester.tap(button(es.rota.autofill));
    await tester.pumpAndSettle();
  }

  List<AutofillProposal> applied() =>
      (container.read(autofillActionsProvider) as _RecordingActions).applied;

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<AppButton>(button(label)).onPressed != null;

  testWidgets('the card asks before the month is worked through', (
    tester,
  ) async {
    await pump(tester, proposal: _withNames);

    expect(find.text(es.rota.autofillTitle), findsOneWidget);
    expect(find.text(es.rota.autofillDesc), findsOneWidget);
    expect(button(es.rota.autofill), findsOneWidget);
  });

  testWidgets('a member who may not edit is not offered it', (tester) async {
    await pump(tester, proposal: _withNames, canEdit: false);

    expect(find.text(es.rota.autofillTitle), findsNothing);
    expect(button(es.rota.autofill), findsNothing);
  });

  testWidgets('with nothing to propose for, the tap opens nothing', (
    tester,
  ) async {
    await pump(tester, proposal: null);

    await openProposal(tester);

    expect(find.text(es.rota.proposalTitle), findsNothing);
  });

  testWidgets('a proposal with names shows the count and the spread', (
    tester,
  ) async {
    await pump(tester, proposal: _withNames);

    await openProposal(tester);

    expect(find.text(es.rota.proposalTitle), findsOneWidget);
    expect(find.text(es.rota.proposalNames(n: 3, people: 2)), findsOneWidget);
    expect(find.text(es.rota.proposalSpread(min: 1, max: 2)), findsOneWidget);
    expect(
      find.text(es.rota.proposalUnfilledTitle.toUpperCase()),
      findsNothing,
    );
    expect(enabled(tester, es.rota.proposalAccept), isTrue);
  });

  testWidgets('accepting writes the proposal and says how much', (
    tester,
  ) async {
    await pump(tester, proposal: _withNames);
    await openProposal(tester);

    await tester.tap(button(es.rota.proposalAccept));
    await tester.pumpAndSettle();

    expect(applied(), [same(_withNames)]);
    expect(find.text(es.rota.proposalTitle), findsNothing);
    expect(find.text(es.rota.autofillDone(n: 3)), findsOneWidget);
  });

  testWidgets('dismissing it writes nothing', (tester) async {
    await pump(tester, proposal: _withNames);
    await openProposal(tester);

    await tester.tap(button(es.common.cancel));
    await tester.pumpAndSettle();

    expect(find.text(es.rota.proposalTitle), findsNothing);
    expect(applied(), isEmpty);
    expect(find.text(es.rota.autofillDone(n: 3)), findsNothing);
  });

  testWidgets('a month already full says so and offers nothing to accept', (
    tester,
  ) async {
    await pump(tester, proposal: _full);

    await openProposal(tester);

    expect(find.text(es.rota.proposalFull), findsOneWidget);
    expect(find.text(es.rota.proposalNobody), findsNothing);
    expect(find.text(es.rota.proposalSpread(min: 0, max: 0)), findsNothing);
    expect(enabled(tester, es.rota.proposalAccept), isFalse);
  });

  testWidgets('posts nobody can take are named, not skipped', (tester) async {
    await pump(
      tester,
      proposal: AutofillProposal(
        filled: const [],
        unfilled: [_slot(positionMicrophone2)],
        loadByPerson: const {'p1': 0},
      ),
    );

    await openProposal(tester);

    expect(find.text(es.rota.proposalNobody), findsOneWidget);
    expect(
      find.text(es.rota.proposalUnfilledTitle.toUpperCase()),
      findsOneWidget,
    );
    expect(
      find.text(
        es.rota.proposalUnfilled(
          post: postLabel(positionMicrophone2),
          meeting: 'VIE 7',
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(es.rota.proposalUnfilledHint), findsOneWidget);
    expect(enabled(tester, es.rota.proposalAccept), isFalse);
  });

  testWidgets('a partial proposal can be accepted with its holes listed', (
    tester,
  ) async {
    await pump(
      tester,
      proposal: AutofillProposal(
        filled: [AutofillFilled(_slot(positionEntranceAttendant), 'p1')],
        unfilled: [_slot(positionMicrophone2)],
        loadByPerson: const {'p1': 1},
      ),
    );

    await openProposal(tester);

    expect(find.text(es.rota.proposalNames(n: 1, people: 1)), findsOneWidget);
    expect(
      find.text(
        es.rota.proposalUnfilled(
          post: postLabel(positionMicrophone2),
          meeting: 'VIE 7',
        ),
      ),
      findsOneWidget,
    );
    expect(enabled(tester, es.rota.proposalAccept), isTrue);
  });

  testWidgets('a write that fails says so, and nothing claims success', (
    tester,
  ) async {
    await pump(tester, proposal: _withNames, actions: _FailingActions.new);
    await openProposal(tester);

    await tester.tap(button(es.rota.proposalAccept));
    await tester.pumpAndSettle();

    expect(find.text(es.rota.autofillFailed), findsOneWidget);
    expect(find.text(es.rota.autofillDone(n: 3)), findsNothing);
  });
}
