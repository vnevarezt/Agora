// The other side of a clash is flagged too.
//
// The audited defect had the brother on microphone 2 in the rota and in the
// chair of the week's program. Flagging only the rota's cell leaves whoever
// fills in the week with nothing to see, so the week's slot says it as well.

import 'package:agora/domain/autofill/clash.dart';
import 'package:agora/domain/mwb_s140_type.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/state/assignment_ops.dart';
import 'package:agora/state/clash_provider.dart';
import 'package:agora/state/editor_session.dart';
import 'package:agora/state/program_form.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/workspace/assignee_button.dart';
import 'package:agora/ui/workspace/part_presentation.dart';
import 'package:agora/ui/workspace/slot_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _friday = '2026-08-07|midweek';

MeetingAssignment _row(String programId, String slotKey) => MeetingAssignment(
  programId: programId,
  meetingKey: _friday,
  positionKey: slotKey,
  slotKey: slotKey,
  hall: Hall.main,
  displayName: 'Bruno C.',
);

final _chairAndMicrophone = MeetingClash(
  meetingKey: _friday,
  displayName: 'Bruno C.',
  posts: [_row('week-31', chairmanSlotKey), _row('rota-aug', 'microphone-2')],
);

void main() {
  final es = AppLocale.es.buildSync();

  Future<void> pump(
    WidgetTester tester, {
    required String? weekProgramId,
    required String chairman,
    List<MeetingClash> clashes = const [],
  }) async {
    final container = ProviderContainer(
      overrides: [
        currentWeekProgramIdProvider.overrideWithValue(weekProgramId),
        programClashesProvider.overrideWith((ref, id) => clashes),
        canEditOpenProgramProvider.overrideWithValue(true),
      ],
    );
    addTearDown(container.dispose);
    container.read(formProvider.notifier).setChairman(chairman);

    await tester.pumpWidget(
      TranslationProvider(
        child: UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(pizarra.light, Brightness.light),
            home: const Scaffold(
              body: SlotField(
                spec: SlotSpec(
                  label: 'Presidente',
                  ref: ChairmanSlot(),
                  maxLength: 40,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  bool flagged(WidgetTester tester) =>
      tester.widget<AssigneeButton>(find.byType(AssigneeButton)).flagged;

  testWidgets('the week chair on another post that night is flagged', (
    tester,
  ) async {
    await pump(
      tester,
      weekProgramId: 'week-31',
      chairman: 'Bruno C.',
      clashes: [_chairAndMicrophone],
    );

    expect(flagged(tester), isTrue);
    expect(find.text(es.rota.clash(name: 'Bruno C.')), findsOneWidget);
  });

  testWidgets('somebody else in the chair is not', (tester) async {
    await pump(
      tester,
      weekProgramId: 'week-31',
      chairman: 'Fabián G.',
      clashes: [_chairAndMicrophone],
    );

    expect(flagged(tester), isFalse);
    expect(find.text(es.rota.clash(name: 'Bruno C.')), findsNothing);
  });

  testWidgets('the same clash seen from another week flags nothing', (
    tester,
  ) async {
    await pump(
      tester,
      weekProgramId: 'week-32',
      chairman: 'Bruno C.',
      clashes: [_chairAndMicrophone],
    );

    expect(flagged(tester), isFalse);
  });

  testWidgets('with no week open there is nothing to flag', (tester) async {
    await pump(
      tester,
      weekProgramId: null,
      chairman: 'Bruno C.',
      clashes: [_chairAndMicrophone],
    );

    expect(flagged(tester), isFalse);
  });
}
