import '../theme/dimens.dart';
import 'package:flutter/material.dart';

import '../../i18n/strings.g.dart';
import '../../models/group.dart';
import '../../models/person.dart';
import '../../state/groups_provider.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/avatar.dart';

/// Field service group card (`.group-card`): name, member count, advisory
/// warnings and the roster in [GroupWithMembers.members] order — overseer
/// first, then assistant, then the rest (see `buildGroupsWithMembers`).
///
/// Plain data and callbacks, no `ref`: that is what lets the gallery (and the
/// goldens composed from it) render this with no provider behind it. A fifth
/// callback, [onMemberTap], keeps that property while still letting the
/// screen open its placement sheet on a member row — the card stays a pure
/// view, the write stays with whoever holds the `ref`.
class GroupCard extends StatelessWidget {
  const GroupCard({
    super.key,
    required this.data,
    required this.warnings,
    this.onRename,
    this.onDelete,
    this.onMemberTap,
  });

  final GroupWithMembers data;
  final List<GroupWarning> warnings;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  /// Null keeps the roster read-only (the skeleton and the gallery's plain
  /// use pass nothing); set, a member row becomes a tap target that opens
  /// whatever the caller wants — `GroupsView` re-rolls the member's role or
  /// group through it.
  final void Function(Person member)? onMemberTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tr = context.t;
    final members = data.members;

    return Container(
      padding: const EdgeInsets.all(Space.s14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(Dimens.rCard),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(context, t, tr, members.length),
          if (warnings.isNotEmpty) ...[
            const SizedBox(height: Space.s10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < warnings.length; i++) ...[
                  if (i > 0) const SizedBox(height: Space.s6),
                  _warningRow(t, tr, warnings[i]),
                ],
              ],
            ),
          ],
          const SizedBox(height: Space.s12),
          if (members.isEmpty)
            Text(
              tr.groups.emptyGroup,
              style: TextStyle(
                fontSize: AppText.body,
                fontWeight: FontWeight.w600,
                color: t.textMute,
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < members.length; i++) ...[
                  if (i > 0) const SizedBox(height: Space.s8),
                  _memberRow(t, tr, members[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _header(
    BuildContext context,
    AppTokens t,
    Translations tr,
    int memberCount,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.group.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppText.bodyLarge,
                  fontWeight: FontWeight.w800,
                  color: t.text,
                ),
              ),
              const SizedBox(height: Space.s2),
              Text(
                memberCount == 1
                    ? tr.groups.membersOne
                    : tr.groups.members(n: memberCount),
                style: TextStyle(
                  fontSize: AppText.caption,
                  fontWeight: FontWeight.w600,
                  color: t.textMute,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: Space.s8),
        AppIconButton(
          icon: Icons.edit_outlined,
          tooltip: tr.groups.rename,
          onPressed: onRename,
        ),
        const SizedBox(width: Space.s6),
        AppIconButton(
          icon: Icons.delete_outline,
          tooltip: tr.groups.delete,
          onPressed: onDelete,
        ),
      ],
    );
  }

  /// Colour never carries the warning alone: the icon and the text both say
  /// it, so the row still reads correctly for someone who can't see the tint.
  Widget _warningRow(AppTokens t, Translations tr, GroupWarning warning) {
    final label = switch (warning) {
      GroupWarning.noOverseer => tr.groups.warnNoOverseer,
      GroupWarning.overseerNotElder => tr.groups.warnOverseerNotElder,
      GroupWarning.severalOverseers => tr.groups.warnSeveralOverseers,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s10,
        vertical: Space.s8,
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
            size: AppIcon.control,
            color: t.warning,
          ),
          const SizedBox(width: Space.s8),
          Expanded(
            child: Text(
              label,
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

  Widget _memberRow(AppTokens t, Translations tr, Person p) {
    final showsRole = p.groupRole != GroupRole.member;
    final tappable = onMemberTap != null;
    final row = Row(
      children: [
        PersonAvatar(name: p.displayName, size: Dimens.avatarRow),
        const SizedBox(width: Space.s10),
        Expanded(
          child: Text(
            p.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppText.body,
              fontWeight: FontWeight.w700,
              color: t.text,
            ),
          ),
        ),
        if (showsRole) ...[
          const SizedBox(width: Space.s8),
          // A plain badge, not [Pill]: that widget uppercases its label, and
          // a role name reads as a role here, not as a status shout.
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s8,
              vertical: Space.s2,
            ),
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(Dimens.rPill),
            ),
            child: Text(
              p.groupRole.label(tr),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppText.caption,
                fontWeight: FontWeight.w700,
                color: t.accentOnSoft,
              ),
            ),
          ),
        ],
        // The chevron is the only visible cue that the row is a tap target —
        // without it, tappable and read-only rows paint identically.
        if (tappable) ...[
          const SizedBox(width: Space.s4),
          Icon(Icons.chevron_right, size: AppIcon.control, color: t.textMute),
        ],
      ],
    );
    if (!tappable) return row;
    return Pressable(
      onTap: () => onMemberTap!(p),
      semanticLabel: p.displayName,
      builder: (context, hovered, _) => Container(
        padding: const EdgeInsets.symmetric(vertical: Space.s4),
        decoration: BoxDecoration(
          color: hovered ? t.surface2 : Colors.transparent,
          borderRadius: BorderRadius.circular(Dimens.rControl),
        ),
        child: row,
      ),
    );
  }
}
