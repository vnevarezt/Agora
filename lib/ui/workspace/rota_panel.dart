import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/attendants_av_type.dart';
import '../../domain/autofill/cascade.dart';
import '../../domain/program_type.dart';
import '../../domain/rota_labels.dart';
import '../../i18n/strings.g.dart';
import '../../models/program_row.dart';
import '../../state/autofill_provider.dart';
import '../../state/clash_provider.dart';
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
import '../widgets/app_snack_bar.dart';
import '../widgets/app_modal.dart';
import '../widgets/empty_state.dart';
import '../widgets/modal_shell.dart';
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
      // Autofill first and the catalogue link last, which is the order the two
      // decisions are taken in: whether Agora spreads the month out comes
      // before working through it, and a post the congregation does not have is
      // found on the way down.
      itemCount: layout.meetings.length + 2,
      itemBuilder: (context, i) => switch (i) {
        0 => const _AutofillCard(),
        _ when i == layout.meetings.length + 1 => _CatalogueLink(
          programTypeId: layout.programTypeId,
        ),
        _ => _MeetingBlock(
          layout: layout,
          meeting: layout.meetings[i - 1],
          first: false,
        ),
      },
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

/// The way into autofill, over the month the panel is showing.
///
/// At the top because it is a decision about the whole month and taken before
/// working through it. **It proposes and does not write:** the spread and the
/// posts nobody can take are seen first, which is the difference between a rota
/// that prints and one corrected by hand.
class _AutofillCard extends ConsumerWidget {
  const _AutofillCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    final t = context.tokens;
    // Read-only projects do not offer it: the same gate the cells are behind.
    if (!ref.watch(canEditOpenProgramProvider)) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr.rota.autofillTitle,
            style: TextStyle(
              fontSize: AppText.body,
              fontWeight: FontWeight.w700,
              color: t.text,
            ),
          ),
          const SizedBox(height: Space.s4),
          Text(
            tr.rota.autofillDesc,
            style: TextStyle(fontSize: AppText.small, color: t.textMute),
          ),
          const SizedBox(height: Space.s10),
          AppButton(
            label: tr.rota.autofill,
            icon: Icons.auto_awesome_outlined,
            variant: AppButtonVariant.ghost,
            onPressed: () => _propose(context, ref),
          ),
        ],
      ),
    );
  }

  /// Computed on the tap rather than watched.
  ///
  /// The engine is pure and fast, but the alternative is deriving a proposal
  /// for a month on every keystroke somewhere else in the app just to decide
  /// whether to draw a button — and the button's answer does not depend on it.
  Future<void> _propose(BuildContext context, WidgetRef ref) async {
    final proposal = ref.read(rotaAutofillProvider);
    if (proposal == null) return;
    final tr = context.t;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final accepted = await showAppModal<bool>(
      context,
      builder: (ctx, sheet, close) =>
          _ProposalModal(sheet: sheet, onClose: close, proposal: proposal),
    );
    if (accepted != true || !context.mounted) return;
    try {
      await ref.read(autofillActionsProvider).apply(proposal);
    } catch (_) {
      // The write is one transaction, so "nothing changed" is the truth.
      showAppSnack(
        messenger,
        message: tr.rota.autofillFailed,
        kind: AppSnackKind.failure,
      );
      return;
    }
    showAppSnack(
      messenger,
      message: tr.rota.autofillDone(n: proposal.filled.length),
      kind: AppSnackKind.success,
    );
  }
}

/// What one run would do, before it is anybody's paper.
class _ProposalModal extends ConsumerWidget {
  const _ProposalModal({
    required this.sheet,
    required this.onClose,
    required this.proposal,
  });

  final bool sheet;
  final VoidCallback onClose;
  final AutofillProposal proposal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    final t = context.tokens;
    final layout = ref.watch(rotaLayoutProvider);
    final summary = summarize(proposal);
    final nothing = proposal.filled.isEmpty;

    return ModalShell(
      sheet: sheet,
      onClose: onClose,
      title: tr.rota.proposalTitle,
      desc: tr.rota.proposalDesc,
      // Nothing to write is not an action: the button says so by being absent.
      primaryLabel: tr.rota.proposalAccept,
      onPrimary: nothing ? null : () => Navigator.of(context).pop(true),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nothing
                ? (proposal.unfilled.isEmpty
                      ? tr.rota.proposalFull
                      : tr.rota.proposalNobody)
                : tr.rota.proposalNames(
                    n: summary.names,
                    people: summary.people,
                  ),
            style: TextStyle(fontSize: AppText.body, color: t.text),
          ),
          if (!nothing) ...[
            const SizedBox(height: Space.s4),
            // The spread is the number the whole cascade exists for, so it is
            // printed rather than implied.
            Text(
              tr.rota.proposalSpread(min: summary.min, max: summary.max),
              style: TextStyle(fontSize: AppText.small, color: t.textMute),
            ),
          ],
          // A slot the engine could not fill is named here and left empty,
          // never silently skipped: somebody has to know which post to enable
          // another person for.
          if (proposal.unfilled.isNotEmpty) ...[
            const SizedBox(height: Space.s14),
            Text(
              tr.rota.proposalUnfilledTitle.toUpperCase(),
              style: AppText.label(color: t.warning),
            ),
            const SizedBox(height: Space.s6),
            for (final slot in proposal.unfilled)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s2),
                child: Text(
                  tr.rota.proposalUnfilled(
                    post: _postLabel(tr, layout, slot),
                    meeting: _meetingLabel(tr, layout, slot),
                  ),
                  style: TextStyle(fontSize: AppText.small, color: t.text),
                ),
              ),
            const SizedBox(height: Space.s6),
            Text(
              tr.rota.proposalUnfilledHint,
              style: TextStyle(fontSize: AppText.small, color: t.textMute),
            ),
          ],
        ],
      ),
    );
  }

  String _postLabel(Translations tr, RotaLayout? layout, ProgramSlot slot) {
    for (final band in layout?.bands ?? const <RotaBand>[]) {
      for (final column in band.columns) {
        if (column.positionKey == slot.positionKey) {
          return rotaColumnLabel(tr, layout!.programTypeId, column);
        }
      }
    }
    return slot.positionKey;
  }

  String _meetingLabel(Translations tr, RotaLayout? layout, ProgramSlot slot) {
    for (final meeting in layout?.meetings ?? const <RotaMeeting>[]) {
      if (meeting.key == slot.meetingKey) return rotaMeetingLabel(tr, meeting);
    }
    return slot.meetingKey ?? '';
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
    final slotKey = rotaSlotKey(meeting.key, column.positionKey);
    final names = assignments.at(slotKey, column.capacityMax);
    final programId = ref.watch(editorRotaProvider)?.id;
    final clashes = ref.watch(rotaClashesProvider);
    bool clashed(int i) =>
        programId != null &&
        i < names.length &&
        clashes.any(
          (clash) => clash.covers(
            programId: programId,
            slotKey: slotKey,
            displayName: names[i],
          ),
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
                flagged: clashed(i),
              ),
            ),
            if (clashed(i)) _ClashNote(name: names[i].trim()),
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

/// Why a cell is flagged, under it: the border alone would say something is
/// wrong without saying what, and a screen reader would get nothing at all.
class _ClashNote extends StatelessWidget {
  const _ClashNote({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(top: Space.s4),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s10,
        vertical: Space.s6,
      ),
      decoration: BoxDecoration(
        color: t.warningSoft,
        borderRadius: BorderRadius.circular(Dimens.rControl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: AppIcon.inline,
            color: t.warning,
          ),
          const SizedBox(width: Space.s6),
          Expanded(
            child: Text(
              context.t.rota.clash(name: name),
              style: TextStyle(
                fontSize: AppText.caption,
                fontWeight: FontWeight.w700,
                color: t.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
