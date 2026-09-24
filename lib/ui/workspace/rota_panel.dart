import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/attendants_av_type.dart';
import '../../domain/program_type.dart';
import '../../domain/rota_labels.dart';
import '../../i18n/strings.g.dart';
import '../../models/program_row.dart';
import '../../state/editor_session.dart';
import '../../state/people_provider.dart';
import '../../state/rota_form.dart';
import '../../state/sync_provider.dart';
import '../../state/ui_state.dart';
import '../picker/person_picker.dart';
import '../responsive.dart';
import '../theme/app_theme.dart';
import '../theme/dimens.dart';
import '../theme/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_header.dart';
import 'assignee_button.dart';

/// The monthly rota, as it is filled in.
///
/// **Grouped by meeting, not by post** — the opposite of the printed sheet,
/// and on purpose. The sheet is read to find out who is on tonight, so a
/// column read down the month is what it optimises for; this screen is worked
/// through one meeting at a time, and the rule the whole thing exists to keep
/// ("one person, one post per meeting") is only checkable while a meeting is
/// in front of you.
class RotaPanel extends ConsumerWidget {
  const RotaPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    final layout = ref.watch(rotaLayoutProvider);
    if (layout == null) {
      return EmptyState(
        icon: Icons.event_busy_outlined,
        title: tr.rota.emptyTitle,
        message: tr.rota.emptyMessage,
      );
    }
    if (layout.bands.every((b) => b.columns.isEmpty)) {
      return EmptyState(
        icon: Icons.checklist_outlined,
        message: tr.rota.noPosts,
      );
    }

    final side = context.isMobile ? 14.0 : 18.0;
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(side, side, side, Space.s24),
      // One past the meetings: the catalogue link sits under the last of
      // them, where somebody has just found the post they wanted and did not
      // have.
      itemCount: layout.meetings.length + 1,
      itemBuilder: (context, i) => i == layout.meetings.length
          ? _CatalogueLink(programTypeId: layout.programTypeId)
          : _MeetingBlock(
              layout: layout,
              meeting: layout.meetings[i],
              first: i == 0,
            ),
    );
  }
}

/// The way into the position catalogue from the sheet it shapes.
///
/// Here rather than only in the settings because the spec puts configuration
/// where the work is: somebody finds a post missing while filling the month
/// in, not while reading a settings screen. It leaves the editor, because the
/// catalogue belongs to the congregation and not to this project.
class _CatalogueLink extends ConsumerWidget {
  const _CatalogueLink({required this.programTypeId});

  final String programTypeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    final t = context.tokens;
    final congregationId = ref.watch(editorCongregationIdProvider);
    // The same capability the catalogue screen itself is gated by: a member
    // who cannot edit this type's posts would only reach a read-only card.
    final allowed = ref
        .watch(rightsProvider(congregationId))
        .canEditProgram(programTypeId);
    if (!allowed) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: Space.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr.rota.configureTitle,
            style: TextStyle(
              fontSize: AppText.body,
              fontWeight: FontWeight.w700,
              color: t.text,
            ),
          ),
          const SizedBox(height: Space.s4),
          Text(
            tr.rota.configureDesc,
            style: TextStyle(fontSize: AppText.small, color: t.textMute),
          ),
          const SizedBox(height: Space.s10),
          AppButton(
            label: tr.rota.configure,
            icon: Icons.tune,
            variant: AppButtonVariant.ghost,
            onPressed: () {
              ref
                  .read(settingsTabProvider.notifier)
                  .select(SettingsTab.congregation);
              ref.read(appSectionProvider.notifier).select(AppSection.settings);
              Navigator.of(context).maybePop();
            },
          ),
        ],
      ),
    );
  }
}

class _MeetingBlock extends ConsumerWidget {
  const _MeetingBlock({
    required this.layout,
    required this.meeting,
    required this.first,
  });

  final RotaLayout layout;
  final RotaMeeting meeting;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    // Only the posts this meeting is actually filled for: the sheet keeps the
    // other columns so its table stays rectangular, but a screen asking for a
    // name nobody can give is just a dead control.
    final bands = [
      for (final band in layout.bands)
        (
          band: band,
          columns: [
            for (final column in band.columns)
              if (column.appliesTo.covers(meeting.kind)) column,
          ],
        ),
    ];
    final filled = _filledOf(ref, bands);
    final total = _totalOf(bands);

    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : Space.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: rotaMeetingLabel(tr, meeting),
            done: filled,
            total: total,
          ),
          for (final entry in bands)
            if (entry.columns.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(
                  top: Space.s14,
                  bottom: Space.s6,
                ),
                child: Text(
                  rotaBandLabel(
                    tr,
                    layout.programTypeId,
                    entry.band,
                  ).toUpperCase(),
                  style: AppText.label(color: context.tokens.textMute),
                ),
              ),
              for (final column in entry.columns)
                _PostSlots(layout: layout, meeting: meeting, column: column),
            ],
        ],
      ),
    );
  }

  int _totalOf(List<({RotaBand band, List<RotaColumn> columns})> bands) {
    var total = 0;
    for (final entry in bands) {
      for (final column in entry.columns) {
        total += column.capacityMin;
      }
    }
    return total;
  }

  int _filledOf(
    WidgetRef ref,
    List<({RotaBand band, List<RotaColumn> columns})> bands,
  ) {
    final assignments =
        ref.watch(rotaAssignmentsProvider).value ?? Assignments.empty;
    var filled = 0;
    for (final entry in bands) {
      for (final column in entry.columns) {
        final names = assignments
            .at(
              rotaSlotKey(meeting.key, column.positionKey),
              column.capacityMax,
            )
            .where((n) => n.trim().isNotEmpty)
            .length;
        // Clamped to the minimum: a post that takes one name and got three is
        // not 300% done, and the meter has to stay readable.
        filled += names > column.capacityMin ? column.capacityMin : names;
      }
    }
    return filled;
  }
}

/// One post at one meeting: its label and as many buttons as it needs.
///
/// The buttons shown are the names it already has plus one empty one while
/// there is room, never the full capacity: three dashed boxes under every
/// attendant post would read as three jobs nobody has done.
class _PostSlots extends ConsumerWidget {
  const _PostSlots({
    required this.layout,
    required this.meeting,
    required this.column,
  });

  final RotaLayout layout;
  final RotaMeeting meeting;
  final RotaColumn column;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    final t = context.tokens;
    final canEdit = ref.watch(canEditOpenProgramProvider);
    final assignments =
        ref.watch(rotaAssignmentsProvider).value ?? Assignments.empty;
    final names = assignments.at(
      rotaSlotKey(meeting.key, column.positionKey),
      column.capacityMax,
    );
    final used = names.where((n) => n.trim().isNotEmpty).length;
    final shown = [
      column.capacityMin,
      used < column.capacityMax ? used + 1 : used,
    ].reduce((a, b) => a > b ? a : b);
    final label = rotaColumnLabel(tr, layout.programTypeId, column);

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: Space.s2, bottom: Space.s6),
            child: Text(
              label.toUpperCase(),
              style: AppText.label(color: t.textMute),
            ),
          ),
          for (var i = 0; i < shown; i++) ...[
            if (i > 0) const SizedBox(height: Space.s6),
            Builder(
              builder: (anchorContext) => AssigneeButton(
                name: i < names.length && names[i].trim().isNotEmpty
                    ? names[i]
                    : null,
                alwaysShowClear: context.isMobile,
                onTap: !canEdit
                    ? null
                    : () => _pick(anchorContext, ref, label, i, names),
                onClear: !canEdit || i >= names.length || names[i].isEmpty
                    ? null
                    : () => _write(ref, i, ''),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pick(
    BuildContext anchorContext,
    WidgetRef ref,
    String label,
    int index,
    List<String> names,
  ) async {
    final current = index < names.length ? names[index] : '';
    final result = await showPersonPicker(
      anchorContext,
      roleLabel: label,
      current: current,
      maxLength: 40,
    );
    switch (result) {
      case PickName(:final name):
        await _write(ref, index, name);
        // Fire-and-forget: the directory updates itself.
        unawaited(ref.read(personActionsProvider).recordUsage(name));
      case PickRemove():
        await _write(ref, index, '');
      case null:
        break;
    }
  }

  Future<void> _write(WidgetRef ref, int index, String name) {
    final program = ref.read(editorRotaProvider);
    if (program == null) return Future.value();
    return ref
        .read(rotaActionsProvider)
        .setName(
          programId: program.id,
          meetingKey: meeting.key,
          positionKey: column.positionKey,
          index: index,
          capacity: column.capacityMax,
          name: name,
        );
  }
}
