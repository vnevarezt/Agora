// The monthly rota as the editor works on it.
//
// Deliberately not a second `program_form.dart`. That form hydrates a week's
// worth of names into memory, indexes everything by week and writes back on
// edit — all of which exists because the S-140's slots come from a workbook
// snapshot that the editor also edits. A rota's slots are derived from the
// catalogue and the month's meetings, and nothing about them is editable, so
// its cells read the assignment rows straight and write one slot at a time.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../domain/attendants_av_type.dart';
import '../domain/meeting_calendar.dart';
import '../domain/program_type.dart';
import '../domain/program_types.dart';
import '../models/hall.dart';
import '../models/program_row.dart';
import 'dashboard_provider.dart';
import 'editor_session.dart';
import 'positions_provider.dart';
import 'program_reconciler.dart';

/// The open project's rota programs, in the order it prints them.
///
/// A type this build does not know is left out: it has no layout to render,
/// and the week editor already says why it cannot be opened.
final editorRotasProvider = Provider<List<ProgramRecord>>((ref) {
  final programs = ref.watch(editorProgramsProvider).asData?.value ?? const [];
  return [
    for (final p in programs)
      if (!isWeekEditorProgramType(p.programTypeId) &&
          programTypes.knows(p.programTypeId))
        p,
  ]..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
});

/// Which document the editor is showing: null is the weeks, an id is that
/// rota. Held apart from the week index because a rota is not a week, and
/// making it one is what would put a phantom week back in the editor.
final editorRotaIdProvider = NotifierProvider<EditorRotaId, String?>(
  EditorRotaId.new,
);

class EditorRotaId extends Notifier<String?> {
  String? _selected;

  @override
  String? build() {
    // A rota that left the project — its month dropped, or the type unticked
    // — must not stay selected with nothing behind it.
    final ids = [for (final p in ref.watch(editorRotasProvider)) p.id];
    if (_selected != null && !ids.contains(_selected)) _selected = null;
    return _selected;
  }

  void select(String? id) {
    _selected = id;
    state = id;
  }
}

/// The selected rota's program row, or null while the weeks are showing.
final editorRotaProvider = Provider<ProgramRecord?>((ref) {
  final id = ref.watch(editorRotaIdProvider);
  if (id == null) return null;
  for (final p in ref.watch(editorRotasProvider)) {
    if (p.id == id) return p;
  }
  return null;
});

/// The selected rota's layout: a column per active post, a row per meeting of
/// its month.
///
/// Null when the program has no period, when the congregation's meeting days
/// are unusable, or when its catalogue has not arrived — the screen says so
/// rather than drawing an empty table that looks like a finished one.
final rotaLayoutProvider = Provider<RotaLayout?>((ref) {
  final program = ref.watch(editorRotaProvider);
  if (program == null) return null;
  final definition = programTypes.resolve(program.programTypeId);
  final start = program.periodStart;
  final end = program.periodEnd;
  if (definition == null || start == null || end == null) return null;
  final from = DateTime.tryParse(start);
  final to = DateTime.tryParse(end);
  if (from == null || to == null) return null;

  final congregationId = ref.watch(editorCongregationIdProvider);
  final settings = ref
      .watch(congregationsProvider)
      .where((c) => c.id == congregationId)
      .map((c) => c.settings)
      .firstOrNull;
  if (settings == null) return null;
  final catalogue = ref
      .watch(
        catalogueProvider((
          congregationId: congregationId,
          type: program.programTypeId,
        )),
      )
      .asData
      ?.value;
  if (catalogue == null) return null;

  final layout = definition.buildLayout(
    ProgramContext(
      programId: program.id,
      anchorDate: start,
      weekType: program.weekType,
      content: null,
      startMinutes: 0,
      durationMinutes: 0,
      auxRoom: false,
      meetings: meetingsBetween(from, to, settings),
      positions: catalogue,
    ),
  );
  return layout is RotaLayout ? layout : null;
});

/// The selected rota's names, keyed the way its cells ask for them.
final rotaAssignmentsProvider = StreamProvider<Assignments>((ref) {
  final program = ref.watch(editorRotaProvider);
  if (program == null) return Stream.value(Assignments.empty);
  return ref.watch(programsRepositoryProvider).watchAssignments(program.id).map(
    (rows) {
      final byKey = <String, List<String>>{};
      for (final row in rows) {
        // The rota has no auxiliary room; a row in one is a leftover from a
        // type that did, and it is not this sheet's to print.
        if (row.hall != Hall.main) continue;
        final names = byKey.putIfAbsent(row.slotKey, () => []);
        while (names.length <= row.position) {
          names.add('');
        }
        names[row.position] = row.displayName;
      }
      return Assignments(byKey, const {});
    },
  );
});

final rotaActionsProvider = Provider<RotaActions>(RotaActions.new);

class RotaActions {
  RotaActions(this._ref);

  final Ref _ref;

  /// Puts [name] at [index] of the cell for [meetingKey] × [positionKey],
  /// keeping whatever the other positions hold. An empty name clears it.
  Future<void> setName({
    required String programId,
    required String meetingKey,
    required String positionKey,
    required int index,
    required int capacity,
    required String name,
  }) async {
    final slotKey = rotaSlotKey(meetingKey, positionKey);
    final current =
        _ref.read(rotaAssignmentsProvider).value ?? Assignments.empty;
    final names = [...current.at(slotKey, capacity)];
    if (index >= names.length) return;
    names[index] = name;
    await _ref
        .read(programsRepositoryProvider)
        .saveSlotNames(
          programId: programId,
          slotKey: slotKey,
          hall: Hall.main,
          names: names,
        );
  }
}
