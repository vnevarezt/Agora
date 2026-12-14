// What an export is about to print, as a set of programs: the clash check
// asks about those and nothing else.

import 'package:agora/data/db/app_database.dart';
import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/app_settings.dart';
import 'package:agora/state/preview_provider.dart';
import 'package:agora/state/program_form.dart';
import 'package:agora/state/rota_form.dart';
import 'package:agora/state/weeks_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/editor_programs.dart';

final _rota = ProgramRecord(
  id: 'rota',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  projectId: 'proj',
  programTypeId: ProgramTypeIds.attendantsAv,
  revision: 0,
  weekType: WeekType.normal,
  date: '2026-08',
  sortIndex: 9,
  label: '',
  titleOverridesJson: '{}',
);

final RotaSheet _sheet = (
  entry: (
    layout:
        const AttendantsAvType().buildLayout(
              ProgramContext(
                programId: 'rota',
                anchorDate: '2026-08-01',
                weekType: WeekType.normal,
                content: null,
                startMinutes: 0,
                durationMinutes: 0,
                auxRoom: false,
                meetings: [
                  MeetingOccurrence(
                    DateTime.utc(2026, 8, 7),
                    MeetingKind.midweek,
                  ),
                ],
                positions: const [],
              ),
            )
            as RotaLayout,
    assignments: Assignments.empty,
  ),
  congregation: '',
  period: '',
  schedule: '',
  revision: 0,
);

void main() {
  ProviderContainer containerWith({
    bool rotaOnSheet = false,
    bool twoPerSheet = false,
    int week = 0,
  }) {
    final container = ProviderContainer(
      overrides: [
        weekProgramsProvider.overrideWithValue(fakePrograms(3)),
        twoPerSheetProvider.overrideWithValue(twoPerSheet),
        editorRotaProvider.overrideWithValue(rotaOnSheet ? _rota : null),
        rotaSheetProvider.overrideWithValue(rotaOnSheet ? _sheet : null),
      ],
    );
    addTearDown(container.dispose);
    container.read(formProvider.notifier).selectWeek(week);
    return container;
  }

  test('one week on the page is its own program', () {
    expect(containerWith(week: 1).read(sheetProgramIdsProvider), {'p1'});
  });

  test('two weeks sharing a sheet are both on it', () {
    expect(
      containerWith(week: 1, twoPerSheet: true).read(sheetProgramIdsProvider),
      {'p0', 'p1'},
    );
  });

  test('a rota on the sheet is the rota, not the week behind it', () {
    expect(
      containerWith(rotaOnSheet: true, week: 1).read(sheetProgramIdsProvider),
      {'rota'},
    );
  });
}
