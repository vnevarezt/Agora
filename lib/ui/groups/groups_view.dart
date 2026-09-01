import '../theme/dimens.dart';
import 'package:flutter/material.dart';
import '../widgets/empty_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../i18n/strings.g.dart';
import '../../models/group.dart';
import '../../models/person.dart';
import '../../state/groups_provider.dart';
import '../../state/people_provider.dart';
import '../responsive.dart';
import '../theme/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/avatar.dart';
import 'group_card.dart';
import 'group_modals.dart';
import '../theme/app_theme.dart';

/// Groups view (`GroupsView`): create/rename/reorder/delete the
/// congregation's field service groups, and place publishers in them. Lives
/// beside Participants in the shell.
class GroupsView extends ConsumerStatefulWidget {
  const GroupsView({super.key});

  @override
  ConsumerState<GroupsView> createState() => _GroupsViewState();
}

class _GroupsViewState extends ConsumerState<GroupsView> {
  @override
  Widget build(BuildContext context) {
    final isMobile = context.isMobile;
    final pad = isMobile ? 16.0 : 26.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad, Space.s14, pad, 0),
          child: _topBar(context, isMobile),
        ),
        Expanded(child: CustomScrollView(slivers: _bodySlivers(context, pad))),
      ],
    );
  }

  Widget _topBar(BuildContext context, bool isMobile) {
    final t = context.tokens;
    return Row(
      children: [
        if (Navigator.of(context).canPop()) ...[
          AppIconButton(
            icon: Icons.arrow_back,
            bordered: true,
            tooltip: context.t.common.back,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: Space.s12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  context.t.groups.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? AppText.display : AppText.displayLarge,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.42,
                    color: t.text,
                  ),
                ),
              ),
              const SizedBox(height: Space.s2),
              Text(
                context.t.groups.subtitle,
                style: TextStyle(
                  fontSize: AppText.body,
                  fontWeight: FontWeight.w600,
                  color: t.textMute,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: Space.s12),
        AppButton(
          icon: Icons.add,
          label: isMobile ? null : context.t.groups.add,
          semanticLabel: context.t.groups.add,
          onPressed: _createGroup,
        ),
      ],
    );
  }

  Future<void> _createGroup() async {
    final name = context.t.groups.defaultName(
      n: ref.read(groupsProvider).length + 1,
    );
    await ref.read(groupActionsProvider).create(name);
  }

  /// Real cards with mock data inside a [Skeletonizer], same policy as
  /// `ParticipantsView`: the placeholder can never drift from the actual
  /// card layout.
  Widget _skeleton() {
    final mockPerson = Person(
      id: 'skeleton',
      congregationId: 'skeleton',
      firstName: '',
      lastName: '',
      displayName: 'Nombre de ejemplo',
      gender: Gender.male,
      privilege: Role.publisher,
      qualifications: const [],
      originCongregation: '',
      active: true,
      notes: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      groupId: 'skeleton',
      groupRole: GroupRole.overseer,
    );
    final mockGroup = Group(
      id: 'skeleton',
      congregationId: 'skeleton',
      name: 'Grupo de ejemplo',
      sortIndex: 0,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final mockData = (
      group: mockGroup,
      members: [mockPerson],
      overseer: mockPerson,
      assistant: null,
    );
    return Skeletonizer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(height: Space.s12),
            GroupCard(data: mockData, warnings: const []),
          ],
        ],
      ),
    );
  }

  /// Groups (reorderable, `sortIndex` order) then the ungrouped bucket, or
  /// the skeleton / empty state in their place.
  List<Widget> _bodySlivers(BuildContext context, double pad) {
    if (ref.watch(groupsLoadingProvider)) {
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, Space.s18, pad, 120),
          sliver: SliverToBoxAdapter(child: _skeleton()),
        ),
      ];
    }

    final groupsWithMembers = ref.watch(groupsWithMembersProvider);
    if (groupsWithMembers.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.groups_outlined,
            message: context.t.groups.emptyNoData,
          ),
        ),
      ];
    }

    final ungrouped = peopleOutsideGroups(
      groupsWithMembers,
      ref.watch(peopleProvider),
    );
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(pad, Space.s18, pad, 0),
        sliver: SliverReorderableList(
          itemCount: groupsWithMembers.length,
          onReorderItem: (oldIndex, newIndex) =>
              _reorder(groupsWithMembers, oldIndex, newIndex),
          itemBuilder: (context, index) =>
              _groupRow(context, groupsWithMembers, index),
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(pad, Space.s6, pad, 120),
        sliver: SliverToBoxAdapter(
          child: _ungroupedBucket(context, ungrouped, groupsWithMembers),
        ),
      ),
    ];
  }

  Widget _groupRow(
    BuildContext context,
    List<GroupWithMembers> groups,
    int index,
  ) {
    final g = groups[index];
    final t = context.tokens;
    return Padding(
      key: ValueKey(g.group.id),
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(top: Space.s18, right: Space.s8),
              child: Icon(Icons.drag_indicator, color: t.textMute),
            ),
          ),
          Expanded(
            child: GroupCard(
              data: g,
              warnings: groupWarnings(g),
              onRename: () => _renameGroup(context, g.group),
              onDelete: () => _confirmDelete(context, g),
              onMemberTap: (member) => _editMember(context, g, groups, member),
            ),
          ),
        ],
      ),
    );
  }

  /// `onReorderItem` already adjusts `newIndex` for the removed item, unlike
  /// the deprecated `onReorder`.
  void _reorder(List<GroupWithMembers> current, int oldIndex, int newIndex) {
    final ordered = [for (final g in current) g.group];
    final moved = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, moved);
    ref.read(groupActionsProvider).reorder(ordered);
  }

  Future<void> _renameGroup(BuildContext context, Group group) {
    return showRenameGroupSheet(context, group: group);
  }

  /// Re-rolls an already-placed member: same sheet as a fresh placement,
  /// just seeded with where they already are.
  void _editMember(
    BuildContext context,
    GroupWithMembers current,
    List<GroupWithMembers> allGroups,
    Person member,
  ) {
    showPlacePersonSheet(
      context,
      person: member,
      groups: [for (final g in allGroups) g.group],
      initialGroupId: current.group.id,
      initialRole: member.groupRole,
    );
  }

  /// Advisory delete: the confirmation text says the members are left
  /// without a group, never that anyone is removed from the directory.
  Future<void> _confirmDelete(BuildContext context, GroupWithMembers g) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t.groups.delete),
        content: Text(
          ctx.t.groups.deleteConfirm(name: g.group.name, n: g.members.length),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.t.common.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              ctx.t.common.delete,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(groupActionsProvider).delete(g.group);
  }

  Widget _ungroupedBucket(
    BuildContext context,
    List<Person> ungrouped,
    List<GroupWithMembers> groups,
  ) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(Space.s14),
      decoration: BoxDecoration(
        color: t.surface2,
        borderRadius: BorderRadius.circular(Dimens.rCard),
        border: Border.all(color: t.border2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t.groups.ungrouped,
            style: TextStyle(
              fontSize: AppText.bodyLarge,
              fontWeight: FontWeight.w800,
              color: t.text,
            ),
          ),
          const SizedBox(height: Space.s2),
          Text(
            context.t.groups.ungroupedDesc,
            style: TextStyle(
              fontSize: AppText.caption,
              fontWeight: FontWeight.w600,
              color: t.textMute,
            ),
          ),
          if (ungrouped.isNotEmpty) ...[
            const SizedBox(height: Space.s12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < ungrouped.length; i++) ...[
                  if (i > 0) const SizedBox(height: Space.s10),
                  _ungroupedRow(context, ungrouped[i], groups),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _ungroupedRow(
    BuildContext context,
    Person person,
    List<GroupWithMembers> groups,
  ) {
    final t = context.tokens;
    return Row(
      children: [
        PersonAvatar(name: person.displayName, size: Dimens.avatarRow),
        const SizedBox(width: Space.s10),
        Expanded(
          child: Text(
            person.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppText.body,
              fontWeight: FontWeight.w700,
              color: t.text,
            ),
          ),
        ),
        AppButton(
          variant: AppButtonVariant.ghost,
          icon: Icons.group_add_outlined,
          label: context.isMobile ? null : context.t.groups.place,
          semanticLabel: context.t.groups.place,
          onPressed: groups.isEmpty
              ? null
              : () => _placePerson(context, person, groups),
        ),
      ],
    );
  }

  /// Fresh placement defaults to the first group — there is no "current"
  /// group yet to seed the picker with — but the sheet still lets the user
  /// pick any group, or a role, before confirming.
  Future<void> _placePerson(
    BuildContext context,
    Person person,
    List<GroupWithMembers> groups,
  ) {
    return showPlacePersonSheet(
      context,
      person: person,
      groups: [for (final g in groups) g.group],
      initialGroupId: groups.first.group.id,
    );
  }
}
