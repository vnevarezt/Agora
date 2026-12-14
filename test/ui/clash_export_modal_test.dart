// A rota with a clash is not exported silently.
//
// The spec's line: in an app whose product is the PDF, the warning belongs
// before the printer. The flagged cell is on a screen the person may not be
// looking at when they press export, so the export asks on its own.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/clash.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/clash_provider.dart';
import 'package:agora/state/preview_provider.dart';
import 'package:agora/state/rota_form.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/widgets/app_button.dart';
import 'package:agora/ui/widgets/clash_export_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _friday = '2026-08-07|midweek';

final _layout =
    const AttendantsAvType().buildLayout(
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
            positions: const [],
          ),
        )
        as RotaLayout;

final RotaSheet _sheet = (
  entry: (layout: _layout, assignments: Assignments.empty),
  congregation: 'Valle Verde',
  period: 'AGOSTO 2026',
  schedule: '',
  revision: 0,
);

final _clash = MeetingClash(
  meetingKey: _friday,
  displayName: 'Bruno C.',
  posts: [
    for (final (programId, positionKey) in [
      ('pg1', positionMicrophone2),
      ('week-31', 'chairman'),
    ])
      MeetingAssignment(
        programId: programId,
        meetingKey: _friday,
        positionKey: positionKey,
        slotKey: rotaSlotKey(_friday, positionKey),
        hall: Hall.main,
        displayName: 'Bruno C.',
      ),
  ],
);

void main() {
  final es = AppLocale.es.buildSync();

  /// The gate's answer, or null while it is still asking.
  late bool? answer;

  Future<void> pump(
    WidgetTester tester, {
    required RotaSheet? sheet,
    List<MeetingClash> clashes = const [],
  }) async {
    answer = null;
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            rotaSheetProvider.overrideWithValue(sheet),
            rotaClashesProvider.overrideWithValue(clashes),
            rotaLayoutProvider.overrideWithValue(_layout),
          ],
          child: MaterialApp(
            theme: buildAppTheme(pizarra.light, Brightness.light),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () async =>
                      answer = await confirmClashFreeExport(context, ref),
                  child: const Text('export'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('export'));
    await tester.pumpAndSettle();
  }

  testWidgets('the weeks export without asking', (tester) async {
    await pump(tester, sheet: null, clashes: [_clash]);

    expect(find.text(es.rota.clashTitle), findsNothing);
    expect(answer, isTrue);
  });

  testWidgets('a rota with no clash exports without asking', (tester) async {
    await pump(tester, sheet: _sheet);

    expect(find.text(es.rota.clashTitle), findsNothing);
    expect(answer, isTrue);
  });

  testWidgets('a rota with a clash names it, under its meeting', (
    tester,
  ) async {
    await pump(tester, sheet: _sheet, clashes: [_clash]);

    expect(find.text(es.rota.clashTitle), findsOneWidget);
    expect(find.text(es.rota.clashExportDesc), findsOneWidget);
    expect(find.text('VIE 7'), findsOneWidget);
    expect(find.text(es.rota.clash(name: 'Bruno C.')), findsOneWidget);
    expect(answer, isNull);
  });

  testWidgets('it exports anyway only when told to', (tester) async {
    await pump(tester, sheet: _sheet, clashes: [_clash]);

    await tester.tap(find.widgetWithText(AppButton, es.rota.clashExportAnyway));
    await tester.pumpAndSettle();

    expect(answer, isTrue);
  });

  testWidgets('cancelling stops the export', (tester) async {
    await pump(tester, sheet: _sheet, clashes: [_clash]);

    await tester.tap(find.widgetWithText(AppButton, es.common.cancel));
    await tester.pumpAndSettle();

    expect(answer, isFalse);
  });
}
