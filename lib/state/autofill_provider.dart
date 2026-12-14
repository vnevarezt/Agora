import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/autofill/cascade.dart';
import '../domain/autofill/clash.dart';
import '../domain/autofill/eligibility.dart';
import '../domain/program_emission.dart';
import '../domain/program_type.dart';
import '../domain/program_types.dart';
import '../models/hall.dart';
import '../models/position.dart';
import 'clash_provider.dart';
import 'dashboard_provider.dart';
import 'editor_session.dart';
import 'people_provider.dart';
import 'positions_provider.dart';
import 'program_reconciler.dart';
import 'rota_form.dart';

/// Everybody's recorded time away.
final absencesProvider = StreamProvider<List<AbsencePeriod>>(
  (ref) => ref.watch(peopleRepositoryProvider).watchAbsences(),
);

/// What autofill would do to the open rota, or null when there is nothing to
/// propose it for.
///
/// **A proposal, never a write.** The maintainer's ruling on 2026-09-23: the
/// spread and the holes are seen before any of it becomes the paper, so this
/// provider computes and `AutofillActions.apply` is a second act.
final rotaAutofillProvider = Provider<AutofillProposal?>((ref) {
  final program = ref.watch(editorRotaProvider);
  if (program == null) return null;
  final definition = programTypes.resolve(program.programTypeId);
  final anchor = program.periodStart;
  if (definition == null || anchor == null) return null;

  final congregationId = ref.watch(editorCongregationIdProvider);
  final settings = ref
      .watch(congregationsProvider)
      .where((c) => c.id == congregationId)
      .map((c) => c.settings)
      .firstOrNull;
  if (settings == null) return null;
  final catalogue =
      ref
          .watch(
            catalogueProvider((
              congregationId: congregationId,
              type: program.programTypeId,
            )),
          )
          .asData
          ?.value ??
      const <Position>[];
  if (catalogue.isEmpty) return null;

  final context = programContextFor(
    definition: definition,
    programId: program.id,
    anchorDate: anchor,
    weekType: program.weekType,
    settings: settings,
    positions: catalogue,
  );
  final period = definition.periodOf(context);
  if (period == null) return null;

  final people = [
    for (final person in ref.watch(peopleProvider))
      if (person.congregationId == congregationId) person,
  ];
  return autofill(
    slots: definition.buildSlots(context),
    catalogue: catalogue,
    people: people,
    eligibility: Eligibility(
      people: people,
      absences: ref.watch(absencesProvider).asData?.value ?? const [],
    ),
    // Every turn the congregation has already given out, this program's own
    // included: they are the load to balance against and they say who is
    // already busy at a meeting.
    history: existingAssignmentsOf(
      ref.watch(congregationAssignmentsProvider(congregationId)),
    ),
    period: period,
  );
});

/// The stored assignments the cascade can weigh.
///
/// A row whose name resolves to nobody in the directory is dropped: it is a
/// visitor or somebody who was never added, so there is no person to carry its
/// load and none to keep out of the next meeting either.
List<ExistingAssignment> existingAssignmentsOf(
  Iterable<MeetingAssignment> assignments,
) => [
  for (final assignment in assignments)
    if (assignment.personId case final personId?)
      ExistingAssignment(
        meetingKey: assignment.meetingKey,
        positionKey: assignment.positionKey,
        personId: personId,
      ),
];

final autofillActionsProvider = Provider<AutofillActions>(AutofillActions.new);

class AutofillActions {
  AutofillActions(this._ref);

  final Ref _ref;

  /// Writes [proposal] into the open rota's assignments.
  ///
  /// One write per slot rather than per name, because that is what the one
  /// writer takes — `saveSlotNames` owns a slot's whole list, and two writes to
  /// one slot would have the second overwrite the first.
  ///
  /// It writes display names and no `personId`, which is what the picker has
  /// always written and all `saveSlotNames` accepts. The clash check resolves a
  /// name back to the directory when exactly one person answers to it.
  Future<void> apply(AutofillProposal proposal) async {
    final program = _ref.read(editorRotaProvider);
    if (program == null) return;
    final people = {
      for (final person in _ref.read(peopleProvider)) person.id: person,
    };
    final bySlot = <(String, Hall), List<String>>{};
    for (final filled in proposal.filled) {
      final person = people[filled.personId];
      if (person == null) continue;
      bySlot
          .putIfAbsent((
            filled.slot.slotKey,
            filled.slot.hall,
          ), () => _current(filled.slot))
          .add(person.displayName);
    }
    final repository = _ref.read(programsRepositoryProvider);
    for (final entry in bySlot.entries) {
      await repository.saveSlotNames(
        programId: program.id,
        slotKey: entry.key.$1,
        hall: entry.key.$2,
        names: entry.value,
      );
    }
  }

  /// The names a slot already holds, which the proposal adds to rather than
  /// replaces: autofill only ever fills what is empty.
  List<String> _current(ProgramSlot slot) {
    final assignments = _ref.read(rotaAssignmentsProvider).value;
    if (assignments == null) return [];
    return [
      for (final name in assignments.at(slot.slotKey, slot.capacityMax))
        if (name.trim().isNotEmpty) name,
    ];
  }
}

/// How the proposal reads to somebody about to accept it: how many names, over
/// how many people, and the lightest and heaviest load among those who got one.
typedef AutofillSummary = ({int names, int people, int min, int max});

AutofillSummary summarize(AutofillProposal proposal) {
  final served = [
    for (final entry in proposal.loadByPerson.entries)
      if (entry.value > 0) entry.value,
  ];
  if (served.isEmpty) {
    return (names: proposal.filled.length, people: 0, min: 0, max: 0);
  }
  return (
    names: proposal.filled.length,
    people: served.length,
    min: served.reduce((a, b) => a < b ? a : b),
    max: served.reduce((a, b) => a > b ? a : b),
  );
}
