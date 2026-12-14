// A sheet with a clash is not exported silently, rota or weeks.
//
// The spec's line: in an app whose product is the PDF, the warning belongs
// before the printer. The flagged cell is on a screen the person may not be
// looking at when they press export, so the export asks on its own.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/autofill/clash.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/hall.dart';
import 'package:agora/state/clash_provider.dart';
import 'package:agora/state/editor_session.dart';
import 'package:agora/state/preview_provider.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/widgets/app_button.dart';
import 'package:agora/ui/widgets/clash_export_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Override is not on flutter_riverpod's main entrypoint.
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const _friday = '2026-08-07|midweek';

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
    Future<List<MeetingClash>> Function()? clashes,
    List<Override>? overrides,
  }) async {
    answer = null;
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides:
              overrides ??
              [
                exportClashesProvider.overrideWith(
                  (ref) => (clashes ?? () async => const <MeetingClash>[])(),
                ),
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

  testWidgets('a sheet with no clash exports without asking', (tester) async {
    await pump(tester);

    expect(find.text(es.rota.clashTitle), findsNothing);
    expect(answer, isTrue);
  });

  testWidgets('a sheet with a clash names it, under its meeting', (
    tester,
  ) async {
    await pump(tester, clashes: () async => [_clash]);

    expect(find.text(es.rota.clashTitle), findsOneWidget);
    expect(find.text(es.rota.clashExportDesc), findsOneWidget);
    expect(find.text('VIE 7'), findsOneWidget);
    expect(find.text(es.rota.clash(name: 'Bruno C.')), findsOneWidget);
    expect(answer, isNull);
  });

  testWidgets('it waits for the rows rather than answering "none" early', (
    tester,
  ) async {
    // The rows arrive after the tap, as on a cold start.
    await pump(
      tester,
      clashes: () =>
          Future.delayed(const Duration(milliseconds: 300), () => [_clash]),
    );
    expect(answer, isNull);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text(es.rota.clashTitle), findsOneWidget);
    expect(answer, isNull);
  });

  testWidgets('it exports anyway only when told to', (tester) async {
    await pump(tester, clashes: () async => [_clash]);

    await tester.tap(find.widgetWithText(AppButton, es.rota.clashExportAnyway));
    await tester.pumpAndSettle();

    expect(answer, isTrue);
  });

  testWidgets('cancelling stops the export', (tester) async {
    await pump(tester, clashes: () async => [_clash]);

    await tester.tap(find.widgetWithText(AppButton, es.common.cancel));
    await tester.pumpAndSettle();

    expect(answer, isFalse);
  });

  testWidgets('it keeps the check alive while it waits for the rows', (
    tester,
  ) async {
    // The real chain down to a stream: nothing else in this tree listens to
    // it, and a paused stream never delivers.
    final rows = StreamProvider<List<MeetingClash>>(
      (ref) => Stream.fromFuture(
        Future.delayed(const Duration(milliseconds: 100), () => [_clash]),
      ),
    );
    await pump(
      tester,
      overrides: [
        sheetProgramIdsProvider.overrideWithValue({'pg1'}),
        editorCongregationIdProvider.overrideWithValue('c1'),
        settledClashesProvider.overrideWith(
          (ref, id) => ref.watch(rows.future),
        ),
      ],
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.text(es.rota.clashTitle), findsOneWidget);
  });
}
