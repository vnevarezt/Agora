import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/program_row.dart';
import 'assignment_ops.dart';
import 'program_form.dart';
import 'weeks_provider.dart';

typedef Progress = ({int done, int total});

/// Counts assigned/total slots of a given schedule against the assignments
/// (chairman + per-row lists). Slots, not rows: pairs and the auxiliary room
/// each count for what they're worth.
Progress _progressOf(
  ProgramSchedule? schedule, {
  required String chairman,
  required Map<String, List<String>> main,
  required Map<String, List<String>> auxiliary,
  required bool auxRoom,
}) {
  // A week whose program type this build does not know has nothing to count:
  // an empty meter reads as "not mine to fill", which is what it is.
  if (schedule == null) return (done: 0, total: 0);
  var total = 1; // chairman
  var done = chairman.trim().isEmpty ? 0 : 1;
  for (final ProgramRow row in schedule.rows) {
    total += row.slots;
    done += filledNames(main[row.id], row.slots);
    if (auxRoom && row.auxSlots > 0) {
      total += row.auxSlots;
      done += filledNames(auxiliary[row.id], row.auxSlots);
    }
  }
  return (done: done, total: total);
}

/// Progress of the active week. Feeds the selector ring and the mobile bottom
/// bar.
final progressProvider = Provider<Progress>((ref) {
  final schedule = ref.watch(scheduleProvider);
  if (schedule == null) return (done: 0, total: 0);
  final f = ref.watch(
    formProvider.select(
      (f) => (
        chairman: f.chairman,
        main: f.main,
        auxiliary: f.auxiliary,
        auxRoom: f.auxRoom,
      ),
    ),
  );
  return _progressOf(
    schedule,
    chairman: f.chairman,
    main: f.main,
    auxiliary: f.auxiliary,
    auxRoom: f.auxRoom,
  );
});

/// Progress of each notebook week (for the "Go to week" meters).
///
/// The select leaves out `weekIndex` and the title overrides on purpose:
/// neither moves any week's progress, and both change often. copyWith keeps
/// the untouched per-week maps identical, so those edits compare equal here
/// and skip rebuilding the schedules — and with them the always-visible
/// project ring that reads [projectProgressProvider].
final progressPerWeekProvider = Provider<List<Progress>>((ref) {
  final weeks = ref.watch(weeksProvider).asData?.value;
  if (weeks == null || weeks.isEmpty) return const [];
  final f = ref.watch(
    formProvider.select(
      (f) => (
        startMinutes: f.startMinutes,
        duration: f.duration,
        auxRoom: f.auxRoom,
        chairmanByWeek: f.chairmanByWeek,
        mainByWeek: f.mainByWeek,
        auxByWeek: f.auxByWeek,
      ),
    ),
  );
  final programs = ref.watch(weekProgramsProvider);
  return [
    for (var i = 0; i < weeks.length; i++)
      _progressOf(
        // circuitOverseer is deliberately not passed, as it never was: the
        // meters measure how much of the week is filled, and the visit does
        // not change how many names that takes. Changing it here would move
        // every project's numbers, which phase 1 must not do.
        scheduleOfWeek(
          programs,
          i,
          weeks[i],
          startMinutes: f.startMinutes,
          duration: f.duration,
          circuitOverseer: false,
        ),
        chairman: f.chairmanByWeek[i] ?? '',
        main: f.mainByWeek[i] ?? const {},
        auxiliary: f.auxByWeek[i] ?? const {},
        auxRoom: f.auxRoom,
      ),
  ];
});

/// Aggregated progress of the whole project (sum of all weeks).
final projectProgressProvider = Provider<Progress>((ref) {
  final list = ref.watch(progressPerWeekProvider);
  var done = 0, total = 0;
  for (final p in list) {
    done += p.done;
    total += p.total;
  }
  return (done: done, total: total);
});
