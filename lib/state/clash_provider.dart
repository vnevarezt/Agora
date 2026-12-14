import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../domain/autofill/clash.dart';
import '../domain/program_emission.dart';
import '../domain/program_type.dart';
import '../domain/program_types.dart';
import '../models/congregation_settings.dart';
import '../models/hall.dart';
import '../models/person.dart';
import '../models/position.dart';
import '../models/week.dart';
import 'dashboard_provider.dart';
import 'editor_session.dart';
import 'people_provider.dart';
import 'positions_provider.dart';
import 'preview_provider.dart';
import 'program_reconciler.dart';
import 'rota_form.dart';

/// Every alive assignment on the device.
final _everyAssignmentProvider = StreamProvider<List<AssignmentRecord>>(
  (ref) => ref.watch(programsRepositoryProvider).watchEveryAssignment(),
);

/// Every name one congregation has on a post, resolved to the meeting its slot
/// belongs to — across every project and every program type.
///
/// Congregation-scoped because a meeting key is a congregation's own calendar:
/// two congregations meeting on the same Friday would otherwise look like one
/// hall with two rotas.
///
/// Read by both things that need to know who is already busy: the clash check
/// below, and the autofill engine, whose load and "longest since" both count
/// turns the congregation has already given out.
final congregationAssignmentsProvider =
    Provider.family<List<MeetingAssignment>, String>((ref, congregationId) {
      final projects =
          ref.watch(projectsStreamProvider).asData?.value ?? const [];
      final settings = ref
          .watch(congregationsProvider)
          .where((c) => c.id == congregationId)
          .map((c) => c.settings)
          .firstOrNull;
      if (settings == null) return const [];
      final catalogue =
          ref
              .watch(congregationCatalogueProvider(congregationId))
              .asData
              ?.value ??
          const <Position>[];
      final rows =
          ref.watch(_everyAssignmentProvider).asData?.value ?? const [];
      final byProgram = <String, List<AssignmentRecord>>{};
      for (final row in rows) {
        byProgram.putIfAbsent(row.programId, () => []).add(row);
      }
      final resolver = _resolver(ref.watch(peopleProvider), congregationId);

      final assignments = <MeetingAssignment>[];
      for (final data in projects) {
        if (data.project.congregationId != congregationId) continue;
        for (final program in data.programs) {
          assignments.addAll(
            meetingAssignmentsOf(
              program: program,
              rows: byProgram[program.id] ?? const [],
              settings: settings,
              catalogue: catalogue,
              personIdOfName: resolver,
            ),
          );
        }
      }
      return assignments;
    });

/// One congregation's clashes: one person on two posts at one meeting.
final clashesProvider = Provider.family<List<MeetingClash>, String>(
  (ref, congregationId) =>
      clashesAmong(ref.watch(congregationAssignmentsProvider(congregationId))),
);

/// [clashesProvider] once every stream it reads has delivered.
///
/// The synchronous list says "none" while a stream is still loading. A cell
/// redraws when the rows land, so it can live with that; a gate asked once
/// cannot, or an export pressed early goes through unasked.
final settledClashesProvider =
    FutureProvider.family<List<MeetingClash>, String>((
      ref,
      congregationId,
    ) async {
      await Future.wait<Object?>([
        ref.watch(projectsStreamProvider.future),
        ref.watch(congregationsStreamProvider.future),
        ref.watch(congregationCatalogueProvider(congregationId).future),
        ref.watch(_everyAssignmentProvider.future),
        ref.watch(peopleStreamProvider.future),
      ]);
      // A stream that moved on while we waited has already started a newer run.
      if (!ref.mounted) return const [];
      return ref.read(clashesProvider(congregationId));
    });

/// The clashes the sheet about to be exported would print.
final exportClashesProvider = FutureProvider<List<MeetingClash>>((ref) async {
  final programIds = ref.watch(sheetProgramIdsProvider);
  if (programIds.isEmpty) return const [];
  final settled = ref.watch(
    settledClashesProvider(ref.watch(editorCongregationIdProvider)).future,
  );
  return [
    for (final clash in await settled)
      if (clash.posts.any((post) => programIds.contains(post.programId))) clash,
  ];
});

/// The clashes [programId] is part of: each has at least one row in it.
///
/// The other side of a clash can be any program of the congregation, in any
/// project, so this is the congregation's list narrowed rather than one
/// computed from the program's rows alone.
final programClashesProvider = Provider.family<List<MeetingClash>, String>((
  ref,
  programId,
) {
  final congregationId = ref.watch(editorCongregationIdProvider);
  return [
    for (final clash in ref.watch(clashesProvider(congregationId)))
      if (clash.posts.any((post) => post.programId == programId)) clash,
  ];
});

/// The clashes the open rota is part of.
final rotaClashesProvider = Provider<List<MeetingClash>>((ref) {
  final program = ref.watch(editorRotaProvider);
  if (program == null) return const [];
  return ref.watch(programClashesProvider(program.id));
});

/// One program's assignment rows, each resolved to the meeting and post its
/// slot belongs to.
///
/// The join is on `(slotKey, hall)`, the identity both sides share. A row with
/// no matching slot is dropped: the slots are derived, so a row can outlive the
/// slot it was written for — marking a circuit overseer's visit rewrites the
/// week's rows — and a stale row is not somebody standing anywhere.
List<MeetingAssignment> meetingAssignmentsOf({
  required ProgramRecord program,
  required List<AssignmentRecord> rows,
  required CongregationSettings settings,
  required List<Position> catalogue,
  String? Function(String displayName)? personIdOfName,
}) {
  if (rows.isEmpty) return const [];
  final definition = programTypes.resolve(program.programTypeId);
  // A type this build does not know renders read-only and its rows are nobody's
  // to interpret: the slots that would say which meeting they belong to are
  // exactly what is missing.
  if (definition == null) return const [];
  final content = program.contentJson;
  // A weekly type with no snapshot yet has no schedule to derive slots from, so
  // its rows cannot be placed on a meeting. There are none to place either —
  // nothing can be assigned before the notebook lands.
  if (content == null && definition.cadence == Cadence.weekly) return const [];

  final slots = definition.buildSlots(
    programContextFor(
      definition: definition,
      programId: program.id,
      anchorDate: program.weekStart ?? program.periodStart ?? '',
      weekType: program.weekType,
      settings: settings,
      content: content == null
          ? null
          : Week.fromJson(jsonDecode(content) as Map<String, dynamic>),
      // Slot identity does not depend on the clock, as the dashboard's counter
      // has always relied on.
      startMinutes: 18 * 60,
      durationMinutes: 105,
      positions: catalogue,
    ),
  );
  final slotByKey = <(String, Hall), ProgramSlot>{
    for (final slot in slots) (slot.slotKey, slot.hall): slot,
  };

  return [
    for (final row in rows)
      if (slotByKey[(row.slotKey, row.hall)] case final slot?)
        if (slot.meetingKey case final meetingKey?)
          MeetingAssignment(
            programId: program.id,
            meetingKey: meetingKey,
            positionKey: slot.positionKey,
            slotKey: row.slotKey,
            hall: row.hall,
            displayName: row.displayName,
            personId: row.personId ?? personIdOfName?.call(row.displayName),
          ),
  ];
}

/// Resolves a free-text name to a directory id, so a person entered by hand on
/// one sheet and picked from the directory on another is still one person.
///
/// **Only when the name belongs to exactly one person.** Display names are short
/// names and not legal ones, so two brothers can share one; guessing between
/// them would report a clash against somebody who was never assigned.
String? Function(String) _resolver(List<Person> people, String congregationId) {
  final byName = <String, List<Person>>{};
  for (final person in people) {
    if (person.congregationId != congregationId) continue;
    if (person.deletedAt != null) continue;
    byName
        .putIfAbsent(person.displayName.trim().toLowerCase(), () => [])
        .add(person);
  }
  return (displayName) {
    final matches = byName[displayName.trim().toLowerCase()];
    return matches != null && matches.length == 1 ? matches.single.id : null;
  };
}
