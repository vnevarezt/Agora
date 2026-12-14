// A project can hold programs that are not weeks. The week editor walks the
// weekly ones and nothing else: a month's rota is one program covering nine
// meetings, and walking it here would put a phantom week in the editor —
// offering to download a notebook for a program that has none — and break the
// index alignment `weeksProvider` rests on.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/state/editor_session.dart';
import 'package:agora/state/program_form.dart';
import 'package:agora/state/weeks_provider.dart';

import '../helpers/editor_programs.dart';

ProgramRecord _rota() => ProgramRecord(
  id: 'rota',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  projectId: 'proj',
  programTypeId: ProgramTypeIds.attendantsAv,
  revision: 0,
  weekType: WeekType.normal,
  date: 'AGOSTO 2026',
  sortIndex: 9,
  label: '',
  titleOverridesJson: '{}',
);

ProviderContainer _containerWith(List<ProgramRecord> programs) {
  final container = ProviderContainer(
    overrides: [
      editorProgramsProvider.overrideWith((ref) => Stream.value(programs)),
    ],
  );
  addTearDown(container.dispose);
  // A StreamProvider with no listener is disposed while still loading, and
  // then its `.future` never completes.
  container.listen(editorProgramsProvider, (_, _) {});
  return container;
}

void main() {
  test('a monthly program is not one of the editor\'s weeks', () async {
    final container = _containerWith([...fakePrograms(2), _rota()]);
    await container.read(editorProgramsProvider.future);

    final walked = container.read(weekProgramsProvider);

    expect(walked, hasLength(2));
    expect(walked.map((p) => p.id), isNot(contains('rota')));
  });

  test('a type this build cannot read stays a week', () async {
    // The editor renders an unknown type as the placeholder that says why it
    // cannot open it. Filtering it out would take the explanation away and
    // leave the project looking one week shorter than it is.
    final container = _containerWith([
      ...fakePrograms(1),
      ...fakePrograms(1, typeId: 'cleaning-rota'),
    ]);
    await container.read(editorProgramsProvider.future);

    expect(container.read(weekProgramsProvider), hasLength(2));
  });

  test('the weeks and their programs stay index-aligned', () async {
    final container = _containerWith([...fakePrograms(3), _rota()]);
    await container.read(editorProgramsProvider.future);

    final weeks = await container.read(weeksProvider.future);
    final programs = container.read(weekProgramsProvider);

    // Week i and program i are the same program, which is what lets anything
    // ask program i which type built week i.
    expect(weeks, hasLength(programs.length));
    for (var i = 0; i < weeks.length; i++) {
      expect(weeks[i].date, programs[i].date);
    }
  });

  test('the open week names its own program, never the rota', () async {
    final container = _containerWith([_rota(), ...fakePrograms(3)]);
    await container.read(editorProgramsProvider.future);

    container.read(formProvider.notifier).selectWeek(1);
    expect(container.read(currentWeekProgramIdProvider), 'p1');

    // Past the end, as a stale index after a week is removed: the last week,
    // the same clamp the editor shows it with.
    container.read(formProvider.notifier).selectWeek(7);
    expect(container.read(currentWeekProgramIdProvider), 'p2');
  });

  test('no weeks, no program', () async {
    final container = _containerWith([_rota()]);
    await container.read(editorProgramsProvider.future);

    expect(container.read(currentWeekProgramIdProvider), isNull);
  });
}
