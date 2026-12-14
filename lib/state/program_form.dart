import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/mwb_calendar.dart';
import '../domain/schedule_rules.dart';
import '../models/hall.dart';
import '../models/program_row.dart';
import '../models/week.dart';
import '../models/week_type.dart';
import '../pdf/program_document.dart' show WeekEntry;
import 'app_settings.dart';
import 'program_reconciler.dart';
import 'weeks_provider.dart';
import '../domain/program_types.dart';
import '../domain/program_type.dart';
import '../data/db/app_database.dart';

/// Editable form state (immutable). Assignments are stored **per week** (index
/// → map keyed by `ProgramRow.id`); the [chairman] / [main] / [auxiliary]
/// getters expose the active week, so everything that consumes the form (PDF,
/// progress, slots) keeps the same contract.
class FormModel {
  final String issue;
  final String congregationId;
  final String startTime; // "HH:MM"
  final int duration; // minutes
  final bool auxRoom;
  final int weekIndex;

  final Map<int, String> chairmanByWeek;
  final Map<int, Map<String, List<String>>> mainByWeek;
  final Map<int, Map<String, List<String>>> auxByWeek;

  /// Per-week "circuit overseer visit" flag: replaces the Congregation Bible
  /// Study with the overseer's talk.
  final Map<int, bool> circuitOverseerByWeek;

  /// Per-week title overrides, keyed by `ProgramRow.id`. Lets the user rename
  /// any assignment's title (e.g. the overseer's talk, unknown in advance).
  final Map<int, Map<String, String>> titleOverridesByWeek;

  const FormModel({
    required this.issue,
    required this.congregationId,
    required this.startTime,
    required this.duration,
    required this.auxRoom,
    required this.weekIndex,
    this.chairmanByWeek = const {},
    this.mainByWeek = const {},
    this.auxByWeek = const {},
    this.circuitOverseerByWeek = const {},
    this.titleOverridesByWeek = const {},
  });

  // congregationId is the printed congregation NAME; it starts empty and is
  // seeded from the opened project (dashboard) — no more hardcoded hall.
  static const initial = FormModel(
    issue: '202605',
    congregationId: '',
    startTime: '18:00',
    duration: 105,
    auxRoom: false,
    weekIndex: 0,
  );

  // Active week's assignments (stable contract for the rest of the app).
  String get chairman => chairmanByWeek[weekIndex] ?? '';
  Map<String, List<String>> get main => mainByWeek[weekIndex] ?? const {};
  Map<String, List<String>> get auxiliary => auxByWeek[weekIndex] ?? const {};
  bool get circuitOverseer => circuitOverseerByWeek[weekIndex] ?? false;
  Map<String, String> get titleOverrides =>
      titleOverridesByWeek[weekIndex] ?? const {};

  /// Start time in minutes from midnight (falls back to 18:00 if invalid).
  int get startMinutes {
    final p = startTime.split(':');
    if (p.length == 2) {
      final h = int.tryParse(p[0]);
      final m = int.tryParse(p[1]);
      if (h != null && m != null) return h * 60 + m;
    }
    return 18 * 60;
  }

  /// [chairman]/[main]/[auxiliary] overwrite the **resulting week** (the active
  /// one after applying [weekIndex]); the other weeks are preserved.
  FormModel copyWith({
    String? issue,
    String? congregationId,
    String? startTime,
    int? duration,
    bool? auxRoom,
    int? weekIndex,
    String? chairman,
    Map<String, List<String>>? main,
    Map<String, List<String>>? auxiliary,
    Map<int, bool>? circuitOverseerByWeek,
    Map<String, String>? titleOverrides,
  }) {
    final idx = weekIndex ?? this.weekIndex;
    return FormModel(
      issue: issue ?? this.issue,
      congregationId: congregationId ?? this.congregationId,
      startTime: startTime ?? this.startTime,
      duration: duration ?? this.duration,
      auxRoom: auxRoom ?? this.auxRoom,
      weekIndex: idx,
      chairmanByWeek: chairman == null
          ? chairmanByWeek
          : {...chairmanByWeek, idx: chairman},
      mainByWeek: main == null ? mainByWeek : {...mainByWeek, idx: main},
      auxByWeek: auxiliary == null ? auxByWeek : {...auxByWeek, idx: auxiliary},
      circuitOverseerByWeek:
          circuitOverseerByWeek ?? this.circuitOverseerByWeek,
      titleOverridesByWeek: titleOverrides == null
          ? titleOverridesByWeek
          : {...titleOverridesByWeek, idx: titleOverrides},
    );
  }
}

final formProvider = NotifierProvider<FormController, FormModel>(
  FormController.new,
);

class FormController extends Notifier<FormModel> {
  /// DB identity behind the form (phase 2 write-through). Empty when the
  /// editor has no open project (legacy/standalone form: state-only).
  String? _projectId;
  List<String> _programIds = const [];

  @override
  FormModel build() =>
      FormModel.initial.copyWith(issue: issueForDate(DateTime.now()));

  /// Replaces the whole form with the DB-hydrated [model] and arms the
  /// write-through ([programIds] is index-aligned with the weeks).
  void hydrate(
    FormModel model, {
    required String projectId,
    required List<String> programIds,
  }) {
    _projectId = projectId;
    _programIds = programIds;
    state = model;
  }

  String? _programId(int week) =>
      (week >= 0 && week < _programIds.length) ? _programIds[week] : null;

  /// Fire-and-forget DB write: the form (already updated) stays the editing
  /// truth; the row write is what survives the restart.
  void _write(Future<void> Function(String programId) op, {int? week}) {
    final id = _programId(week ?? state.weekIndex);
    if (id != null) unawaited(op(id));
  }

  void setIssue(String v) => state = state.copyWith(issue: v);
  void setCongregation(String v) => state = state.copyWith(congregationId: v);

  void setStartTime(String v) {
    state = state.copyWith(startTime: v);
    _writeProjectConfig(startTime: v);
  }

  void setDuration(int v) {
    state = state.copyWith(duration: v);
    _writeProjectConfig(durationMinutes: v);
  }

  void setAuxRoom(bool v) {
    state = state.copyWith(auxRoom: v);
    _writeProjectConfig(auxRoom: v);
  }

  void _writeProjectConfig({
    String? startTime,
    int? durationMinutes,
    bool? auxRoom,
  }) {
    final projectId = _projectId;
    if (projectId == null) return;
    unawaited(
      ref
          .read(programsRepositoryProvider)
          .setProjectConfig(
            projectId,
            startTime: startTime,
            durationMinutes: durationMinutes,
            auxRoom: auxRoom,
          ),
    );
  }

  void setChairman(String v) {
    state = state.copyWith(chairman: v);
    _write(
      (id) => ref
          .read(programsRepositoryProvider)
          .saveSlotNames(
            programId: id,
            slotKey: 'chairman',
            hall: Hall.main,
            names: [v],
          ),
    );
  }

  /// Marks (or clears) the circuit overseer visit for the given [week] index.
  ///
  /// At most one week of a project can be it: the overseer comes once, and a
  /// project is one workbook. The form used to hold a `true` per week with
  /// nothing keeping them apart, so two marked weeks landing on the same
  /// two-per-sheet page printed his talk twice. Marking a week clears whatever
  /// week was marked before — in the form and in the row behind it.
  void setCircuitOverseer(int week, bool v) {
    final cleared = [
      for (final e in state.circuitOverseerByWeek.entries)
        if (e.value && e.key != week) e.key,
    ];
    state = state.copyWith(
      circuitOverseerByWeek: {
        ...state.circuitOverseerByWeek,
        for (final w in cleared) w: false,
        week: v,
      },
    );
    for (final w in cleared) {
      _setWeekType(w, WeekType.normal);
    }
    _setWeekType(week, v ? WeekType.circuitOverseerVisit : WeekType.normal);
  }

  void _setWeekType(int week, WeekType type) => _write(
    week: week,
    (id) => ref.read(programsRepositoryProvider).setWeekType(id, type),
  );

  /// Sets or clears the title override for [rowId] in the active week. An empty
  /// or null title removes the override (back to the default title).
  void setTitleOverride(String rowId, String? title) {
    final next = {...state.titleOverrides};
    if (title == null || title.trim().isEmpty) {
      next.remove(rowId);
    } else {
      next[rowId] = title.trim();
    }
    state = state.copyWith(titleOverrides: next);
    _write(
      (id) => ref.read(programsRepositoryProvider).setTitleOverrides(id, next),
    );
  }

  /// Switches week while preserving each week's assignments.
  void selectWeek(int idx) => state = state.copyWith(weekIndex: idx);

  void setMainNames(String rowId, List<String> names) {
    state = state.copyWith(main: {...state.main, rowId: names});
    _write(
      (id) => ref
          .read(programsRepositoryProvider)
          .saveSlotNames(
            programId: id,
            slotKey: rowId,
            hall: Hall.main,
            names: names,
          ),
    );
  }

  void setAuxNames(String rowId, List<String> names) {
    state = state.copyWith(auxiliary: {...state.auxiliary, rowId: names});
    _write(
      (id) => ref
          .read(programsRepositoryProvider)
          .saveSlotNames(
            programId: id,
            slotKey: rowId,
            hall: Hall.aux,
            names: names,
          ),
    );
  }
}

/// Selected week (or null if the notebook hasn't been downloaded yet).
final currentWeekProvider = Provider<Week?>((ref) {
  final weeks = ref.watch(weeksProvider).asData?.value;
  if (weeks == null || weeks.isEmpty) return null;
  final idx = ref.watch(formProvider.select((f) => f.weekIndex));
  return weeks[idx.clamp(0, weeks.length - 1)];
});

/// The program behind [currentWeekProvider], or null with no weeks.
final currentWeekProgramIdProvider = Provider<String?>((ref) {
  final programs = ref.watch(weekProgramsProvider);
  if (programs.isEmpty) return null;
  final idx = ref.watch(formProvider.select((f) => f.weekIndex));
  return programs[idx.clamp(0, programs.length - 1)].id;
});

/// Week [i]'s layout, built by the program type its program carries rather
/// than by calling the schedule rules directly.
///
/// [programs] is [weekProgramsProvider], which is index-aligned with
/// [weeksProvider]. Null when the stored type id is one this build has never
/// heard of — a congregation syncing from a peer on a newer Agora — so the
/// editor can say so instead of rendering a sheet built by the wrong rules.
ProgramSchedule? scheduleOfWeek(
  List<ProgramRecord> programs,
  int i,
  Week week, {
  required int startMinutes,
  required int duration,
  required bool circuitOverseer,
}) {
  if (i < 0 || i >= programs.length) return null;
  final definition = programTypes.resolve(programs[i].programTypeId);
  if (definition == null) return null;
  final layout = definition.buildLayout(
    ProgramContext(
      programId: programs[i].id,
      anchorDate: programs[i].weekStart ?? week.weekStart,
      weekType: circuitOverseer
          ? WeekType.circuitOverseerVisit
          : WeekType.normal,
      content: week,
      startMinutes: startMinutes,
      durationMinutes: duration,
      auxRoom: false,
    ),
  );
  // Exhaustive over the sealed layout, which is what took this function to
  // the rota when it landed.
  return switch (layout) {
    ScheduleLayout(:final schedule) => schedule,
    // A rota is a month of meetings and this editor is indexed by week, so
    // there is no schedule to hand back. Null makes the panel fall through to
    // "the notebook has not been downloaded", which is the wrong answer for
    // this type and the one `95eda5e` removed for unknown types — the rota's
    // own surface is what replaces it. Nothing creates a rota program before
    // that lands.
    RotaLayout() => null,
  };
}

/// Schedule computed for the selected week (recomputed only when the week,
/// start time or duration change).
final scheduleProvider = Provider<ProgramSchedule?>((ref) {
  final weeks = ref.watch(weeksProvider).asData?.value;
  if (weeks == null || weeks.isEmpty) return null;
  final sel = ref.watch(
    formProvider.select(
      (f) => (f.weekIndex, f.startMinutes, f.duration, f.circuitOverseer),
    ),
  );
  final overrides = ref.watch(formProvider.select((f) => f.titleOverrides));
  final i = sel.$1.clamp(0, weeks.length - 1);
  final schedule = scheduleOfWeek(
    ref.watch(weekProgramsProvider),
    i,
    weeks[i],
    startMinutes: sel.$2,
    duration: sel.$3,
    circuitOverseer: sel.$4,
  );
  if (schedule == null) return null;
  return applyTitleOverrides(schedule, overrides);
});

/// The selected week's stored `programTypeId` when this build does not know
/// it, else null.
///
/// A congregation that syncs from a peer running a newer Agora stores a type
/// this version has never heard of. Without this the editor falls through to
/// "the notebook has not been downloaded", which is a different problem and
/// one no download would fix.
final unknownProgramTypeProvider = Provider<String?>((ref) {
  final weeks = ref.watch(weeksProvider).asData?.value;
  if (weeks == null || weeks.isEmpty) return null;
  final programs = ref.watch(weekProgramsProvider);
  final i = ref
      .watch(formProvider.select((f) => f.weekIndex))
      .clamp(0, weeks.length - 1);
  if (i >= programs.length) return null;
  final id = programs[i].programTypeId;
  return programTypes.knows(id) ? null : id;
});

/// Names as the PDF consumes them (derived from the form).
final assignmentsProvider = Provider<Assignments>((ref) {
  final maps = ref.watch(formProvider.select((f) => (f.main, f.auxiliary)));
  return Assignments(maps.$1, maps.$2);
});

/// The 1 or 2 week indices printed on the same sheet as [weekIndex]. In
/// two-per-sheet mode the pair is aligned to even boundaries
/// (`[0,1] [2,3] …`), so exporting every sheet never repeats a week; the last
/// odd week prints alone. Out-of-range indices are dropped.
List<int> sheetWeekIndices(int weekIndex, int weekCount, bool twoPerSheet) {
  if (weekCount <= 0) return const [];
  if (!twoPerSheet) return [weekIndex.clamp(0, weekCount - 1)];
  final base = weekIndex - weekIndex % 2;
  return [for (var i = base; i < base + 2 && i < weekCount; i++) i];
}

/// The [WeekEntry] list the PDF/preview builds for the CURRENT sheet: one week
/// normally, the aligned pair in two-per-sheet mode. Each entry carries that
/// week's own schedule (start time, duration, circuit-overseer flag, title
/// overrides), names and chairman — not the active week's.
final sheetEntriesProvider = Provider<List<WeekEntry>>((ref) {
  final weeks = ref.watch(weeksProvider).asData?.value;
  if (weeks == null || weeks.isEmpty) return const [];
  final f = ref.watch(formProvider);
  final twoUp = ref.watch(twoPerSheetProvider);
  final programs = ref.watch(weekProgramsProvider);
  return [
    for (final i in sheetWeekIndices(f.weekIndex, weeks.length, twoUp))
      if (scheduleOfWeek(
            programs,
            i,
            weeks[i],
            startMinutes: f.startMinutes,
            duration: f.duration,
            circuitOverseer: f.circuitOverseerByWeek[i] ?? false,
          )
          case final ProgramSchedule schedule)
        (
          week: weeks[i],
          schedule: applyTitleOverrides(
            schedule,
            f.titleOverridesByWeek[i] ?? const {},
          ),
          assignments: Assignments(
            f.mainByWeek[i] ?? const {},
            f.auxByWeek[i] ?? const {},
          ),
          chairman: f.chairmanByWeek[i] ?? '',
        ),
  ];
});
