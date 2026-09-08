import 'package:flutter/material.dart';

import '../../i18n/strings.g.dart';
import '../../models/group.dart';
import '../theme/dimens.dart';
import '../widgets/labeled_field.dart';
import '../widgets/segmented_control.dart';

/// The stored [groupId] only means "in a group" while that group is still in
/// [groups]. A pulled group tombstone clears the group row before it clears
/// the people that pointed at it (`EntityCodec.apply` writes rows directly
/// and never runs `GroupActions.delete`), so between two pull pages a person
/// can name a group the provider has already filtered out.
///
/// Guard once and read the result everywhere the group matters — what the
/// dropdown shows, whether the role control is live, and what gets written.
/// Guarding only the display is how the modal came to show "Sin grupo" while
/// saving the tombstoned id back.
String? knownGroupId(List<Group> groups, String? groupId) =>
    groups.any((g) => g.id == groupId) ? groupId : null;

/// The two controls that place a person in a field service group: which
/// group, and their role in it.
///
/// One widget for both forms that write those two columns — the person modal
/// and the placement sheet. They were near-duplicates that had already
/// drifted apart on whether the role control stays live with no group chosen.
class GroupPlacementFields extends StatelessWidget {
  const GroupPlacementFields({
    super.key,
    required this.groups,
    required this.groupId,
    required this.role,
    required this.onGroupChanged,
    required this.onRoleChanged,
  });

  final List<Group> groups;

  /// Passed through [knownGroupId], so a dangling id renders as "no group"
  /// rather than tripping `DropdownButton`'s assert that the value matches
  /// exactly one item.
  final String? groupId;
  final GroupRole role;
  final ValueChanged<String?> onGroupChanged;
  final ValueChanged<GroupRole> onRoleChanged;

  @override
  Widget build(BuildContext context) {
    final tr = context.t;
    final known = knownGroupId(groups, groupId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: tr.groups.groupField,
          child: AppDropdown<String?>(
            value: known,
            items: [null, for (final g in groups) g.id],
            itemLabel: (id) => id == null
                ? tr.groups.ungrouped
                : groups.firstWhere((g) => g.id == id).name,
            onChanged: onGroupChanged,
          ),
        ),
        const SizedBox(height: Space.s14),
        LabeledField(
          label: tr.groups.roleField,
          // `groupRole` is meaningless while no group is chosen.
          child: Opacity(
            opacity: known == null ? 0.5 : 1,
            child: SegmentedTabs(
              index: GroupRole.values.indexOf(role),
              // Not `expand`: an equal three-way split squeezes
              // "Superintendente" into a slice too narrow for it. Sized to
              // content instead.
              segments: [
                for (final r in GroupRole.values)
                  (icon: null, label: r.label(tr)),
              ],
              onChanged: known == null
                  ? null
                  : (i) => onRoleChanged(GroupRole.values[i]),
            ),
          ),
        ),
      ],
    );
  }
}
