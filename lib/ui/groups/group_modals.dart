import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/strings.g.dart';
import '../../models/group.dart';
import '../../models/person.dart';
import '../../state/groups_provider.dart';
import '../widgets/app_modal.dart';
import '../widgets/bound_text_field.dart';
import '../widgets/modal_shell.dart';
import 'group_placement_fields.dart';

/// The two small forms `GroupsView` opens: renaming a group, and placing a
/// person (fresh or already in a group) into one with a role. Split out of
/// `groups_view.dart` the way `participant_modal.dart` sits apart from
/// `participants_view.dart`.

/// Opens the rename modal. [group] null = no-op guard is the caller's job;
/// this always edits an existing group.
Future<void> showRenameGroupSheet(
  BuildContext context, {
  required Group group,
}) {
  return showAppModal<void>(
    context,
    builder: (ctx, sheet, close) =>
        RenameGroupSheet(group: group, sheet: sheet, onClose: close),
  );
}

/// Opens the placement sheet: destination group + role, in one step. The
/// same sheet serves two callers — placing someone from the "Sin grupo"
/// bucket ([initialGroupId] null) and re-rolling an existing member
/// ([initialGroupId] their current group) — because both are the same
/// write, `GroupActions.place`, just with a different starting selection.
Future<void> showPlacePersonSheet(
  BuildContext context, {
  required Person person,
  required List<Group> groups,
  String? initialGroupId,
  GroupRole initialRole = GroupRole.member,
}) {
  return showAppModal<void>(
    context,
    // Wider than the default 520: three role segments with "Superintendente"
    // in the mix don't fit the default dialog width without wrapping. Only
    // affects the desktop dialog — the mobile sheet ignores maxWidth.
    maxWidth: 580,
    builder: (ctx, sheet, close) => PlacePersonSheet(
      person: person,
      groups: groups,
      initialGroupId: initialGroupId,
      initialRole: initialRole,
      sheet: sheet,
      onClose: close,
    ),
  );
}

/// Rename modal: a single bound text field, following the shape of
/// `NewCongregationModal`.
class RenameGroupSheet extends ConsumerStatefulWidget {
  const RenameGroupSheet({
    super.key,
    required this.group,
    required this.sheet,
    required this.onClose,
  });

  final Group group;
  final bool sheet;
  final VoidCallback onClose;

  @override
  ConsumerState<RenameGroupSheet> createState() => _RenameGroupSheetState();
}

class _RenameGroupSheetState extends ConsumerState<RenameGroupSheet> {
  late String _name = widget.group.name;

  Future<void> _save() async {
    await ref.read(groupActionsProvider).rename(widget.group, _name);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    return ModalShell(
      sheet: widget.sheet,
      onClose: widget.onClose,
      title: context.t.groups.rename,
      primaryLabel: context.t.common.saveChanges,
      onPrimary: _name.trim().isEmpty ? null : _save,
      body: BoundTextField(
        initial: _name,
        autofocus: true,
        onChanged: (v) => setState(() => _name = v),
        onSubmitted: (_) => _name.trim().isEmpty ? null : _save(),
      ),
    );
  }
}

/// Places [person] in a group and names their role, in one step —
/// [initialGroupId]/[initialRole] seed the pickers, so the same form both
/// places a fresh publisher and re-rolls one already in a group. Choosing
/// "Sin grupo" (`groupId` null) is how a member is cleared back out.
class PlacePersonSheet extends ConsumerStatefulWidget {
  const PlacePersonSheet({
    super.key,
    required this.person,
    required this.groups,
    this.initialGroupId,
    this.initialRole = GroupRole.member,
    required this.sheet,
    required this.onClose,
  });

  final Person person;
  final List<Group> groups;
  final String? initialGroupId;
  final GroupRole initialRole;
  final bool sheet;
  final VoidCallback onClose;

  @override
  ConsumerState<PlacePersonSheet> createState() => _PlacePersonSheetState();
}

class _PlacePersonSheetState extends ConsumerState<PlacePersonSheet> {
  late String? _groupId = widget.initialGroupId;
  late GroupRole _role = widget.initialRole;

  Future<void> _confirm() async {
    await ref
        .read(groupActionsProvider)
        .place(
          widget.person.id,
          groupId: knownGroupId(widget.groups, _groupId),
          role: _role,
        );
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.t;
    return ModalShell(
      sheet: widget.sheet,
      onClose: widget.onClose,
      title: tr.groups.place,
      desc: widget.person.displayName,
      primaryLabel: tr.groups.place,
      onPrimary: _confirm,
      body: GroupPlacementFields(
        groups: widget.groups,
        groupId: _groupId,
        role: _role,
        onGroupChanged: (id) => setState(() => _groupId = id),
        onRoleChanged: (r) => setState(() => _role = r),
      ),
    );
  }
}
