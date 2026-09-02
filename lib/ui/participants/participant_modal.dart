import '../theme/dimens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../i18n/strings.g.dart';
import '../../models/group.dart';
import '../../models/person.dart';
import '../../state/dashboard_provider.dart';
import '../../state/groups_provider.dart';
import '../../state/people_provider.dart';
import '../../state/sync_provider.dart';
import '../limits.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_modal.dart';
import '../widgets/app_switch.dart';
import '../widgets/bound_text_field.dart';
import '../widgets/labeled_field.dart';
import '../widgets/mini_chip.dart';
import '../widgets/modal_shell.dart';
import '../widgets/motion.dart';
import '../widgets/segmented_control.dart';

/// Description of each privilege in the modal radio cards.
String _roleDesc(Role role, Translations tr) => switch (role) {
  Role.publisher => tr.participantModal.roleDescPublisher,
  Role.ministerialServant => tr.participantModal.roleDescServant,
  Role.elder => tr.participantModal.roleDescElder,
};

/// Opens the create/edit person modal. [original] null = new.
Future<void> showParticipantModal(BuildContext context, {Person? original}) {
  return showAppModal<void>(
    context,
    // Wider than the default 520: three GroupRole segments with
    // "Superintendente" in the mix don't fit the default dialog width
    // without wrapping (same fix as showPlacePersonSheet). Only affects the
    // desktop dialog — the mobile sheet ignores maxWidth.
    maxWidth: 580,
    builder: (ctx, sheet, close) =>
        PersonModal(original: original, sheet: sheet, onClose: close),
  );
}

/// Person modal content. Reads/writes via Riverpod.
class PersonModal extends ConsumerStatefulWidget {
  const PersonModal({
    super.key,
    this.original,
    required this.onClose,
    this.sheet = false,
  });

  /// null = new.
  final Person? original;
  final VoidCallback onClose;
  final bool sheet;

  @override
  ConsumerState<PersonModal> createState() => _PersonModalState();
}

class _PersonModalState extends ConsumerState<PersonModal> {
  late String _displayName = widget.original?.displayName ?? '';
  late String _firstName = widget.original?.firstName ?? '';
  late String _lastName = widget.original?.lastName ?? '';
  late Gender _gender = widget.original?.gender ?? Gender.male;
  late Role _privilege = widget.original?.privilege ?? Role.publisher;
  late String? _groupId = widget.original?.groupId;
  late GroupRole _groupRole = widget.original?.groupRole ?? GroupRole.member;

  /// Origin congregation: only for visitors, '' = local member.
  late String _origin = widget.original?.originCongregation ?? '';
  late bool _active = widget.original?.active ?? true;
  bool _saving = false;

  /// Bump to re-seed the congregation field when tapping a chip.
  int _congVersion = 0;

  bool get _isCreating => widget.original == null;

  /// Which congregation this person belongs to — for a new one, the same
  /// default the repository resolves an empty FK to.
  String? get _congregationId =>
      widget.original?.congregationId ??
      (ref.watch(congregationsProvider).firstOrNull?.id);

  /// The people gate lives HERE rather than on the participants screen: that
  /// view is cross-congregation, so rights differ per row and only the
  /// selected person's congregation can answer.
  bool get _canEdit {
    final cid = _congregationId;
    if (cid == null) return true; // no congregation yet: nothing to gate
    final rights = ref.watch(rightsProvider(cid));
    return rights.admin || rights.people;
  }

  void _setGender(Gender s) => setState(() {
    _gender = s;
    // Women only participate as publishers.
    if (s == Gender.female) _privilege = Role.publisher;
  });

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toUtc();
      final h = _isCreating
          ? Person(
              id: const Uuid().v4(),
              // Resolved to the default congregation by the repository.
              congregationId: '',
              firstName: _firstName.trim(),
              lastName: _lastName.trim(),
              displayName: _displayName.trim(),
              gender: _gender,
              privilege: _privilege,
              qualifications: const [],
              originCongregation: _origin.trim(),
              active: _active,
              notes: '',
              createdAt: now,
              updatedAt: now,
            )
          : widget.original!.copyWith(
              firstName: _firstName.trim(),
              lastName: _lastName.trim(),
              displayName: _displayName.trim(),
              gender: _gender,
              privilege: _privilege,
              originCongregation: _origin.trim(),
              active: _active,
            );
      await ref.read(personActionsProvider).save(h);
      // `Person.copyWith` cannot express "clear the group" (see its own
      // comment), so a group/role change is a second write through the same
      // path the groups screen uses. Skipped when neither actually changed:
      // `place` always resets the member's position within the group, and
      // every unrelated edit here (name, active…) would otherwise bump a
      // placed member back to the top of their group each time it is saved.
      // Sanitized the same way the dropdown renders it (see `knownGroupId`
      // in `_body`): a dangling `_groupId` must write `null`, not the
      // tombstoned id it displays as "Sin grupo".
      final groups = ref.read(groupsProvider);
      final knownGroupId = groups.any((g) => g.id == _groupId)
          ? _groupId
          : null;
      final originalGroupId = widget.original?.groupId;
      final originalGroupRole = widget.original?.groupRole ?? GroupRole.member;
      if (knownGroupId != originalGroupId ||
          (knownGroupId != null && _groupRole != originalGroupRole)) {
        await ref
            .read(groupActionsProvider)
            .place(h.id, groupId: knownGroupId, role: _groupRole);
      }
      widget.onClose();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t.participantModal.deleteTitle),
        content: Text(
          context.t.participantModal.deleteConfirm(
            name: widget.original!.displayName,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t.common.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              context.t.common.delete,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(personActionsProvider).delete(widget.original!.id);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.t;
    return ModalShell(
      sheet: widget.sheet,
      onClose: widget.onClose,
      title: _isCreating
          ? tr.participantModal.addTitle
          : tr.participantModal.editTitle,
      desc: tr.participantModal.desc,
      body: _body(context.tokens, tr),
      primaryLabel: _isCreating
          ? tr.participantModal.addTitle
          : tr.common.saveChanges,
      primaryBusy: _saving,
      onPrimary: (_canEdit && _displayName.trim().isNotEmpty && !_saving)
          ? _save
          : null,
      onDanger: (_isCreating || !_canEdit) ? null : _delete,
    );
  }

  Widget _body(AppTokens t, Translations tr) {
    final suggestions = ref
        .watch(originCongregationsProvider)
        .where((c) => c != _origin.trim())
        .take(3)
        .toList();
    final genderIndex = switch (_gender) {
      Gender.male => 0,
      Gender.female => 1,
      _ => -1,
    };
    final availableRoles = _gender == Gender.female
        ? const [Role.publisher]
        : Role.values;
    final groups = ref.watch(groupsProvider);
    // A pulled group tombstone clears the group row before it clears the
    // people that pointed at it (EntityCodec.apply writes rows directly and
    // never runs GroupActions.delete), so between two pull pages a person
    // can name a group this list no longer has. Sanitize once and read that
    // everywhere the group state matters — the dropdown, the role control's
    // enable test, and the save comparison — so what is shown and what gets
    // written can't disagree.
    final knownGroupId = groups.any((g) => g.id == _groupId) ? _groupId : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: tr.participantModal.fullName,
          child: BoundTextField(
            initial: _displayName,
            maxLength: Limits.name,
            hint: tr.participantModal.nameHint,
            onChanged: (v) => setState(() => _displayName = v),
          ),
        ),
        const SizedBox(height: Space.s14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: tr.participantModal.firstName,
                child: BoundTextField(
                  initial: _firstName,
                  maxLength: Limits.name,
                  onChanged: (v) => setState(() => _firstName = v),
                ),
              ),
            ),
            const SizedBox(width: Space.s10),
            Expanded(
              child: LabeledField(
                label: tr.participantModal.lastName,
                child: BoundTextField(
                  initial: _lastName,
                  maxLength: Limits.name,
                  onChanged: (v) => setState(() => _lastName = v),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s14),
        LabeledField(
          label: tr.participantModal.congregation,
          child: BoundTextField(
            key: ValueKey('cong-$_congVersion'),
            initial: _origin,
            maxLength: Limits.congregation,
            hint: tr.participantModal.originHint,
            onChanged: (v) => setState(() => _origin = v),
          ),
        ),
        if (suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Space.s6),
            child: Wrap(
              spacing: Space.s6,
              runSpacing: Space.s6,
              children: [
                for (final c in suggestions)
                  Pressable(
                    onTap: () => setState(() {
                      _origin = c;
                      _congVersion++;
                    }),
                    builder: (context, _, _) => MiniChip.tag(c),
                  ),
              ],
            ),
          ),
        const SizedBox(height: Space.s14),
        LabeledField(
          label: tr.participantModal.isLabel,
          child: SegmentedTabs(
            segments: [
              (icon: null, label: tr.participantModal.male),
              (icon: null, label: tr.participantModal.female),
            ],
            index: genderIndex,
            expand: true,
            onChanged: (i) => _setGender(i == 0 ? Gender.male : Gender.female),
          ),
        ),
        const SizedBox(height: Space.s14),
        LabeledField(
          label: tr.participantModal.privilege,
          child: Column(
            children: [
              for (final p in availableRoles) ...[
                if (p != availableRoles.first) const SizedBox(height: Space.s8),
                _RoleOption(
                  role: p,
                  selected: _privilege == p,
                  onTap: () => setState(() => _privilege = p),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.s14),
        LabeledField(
          label: tr.participantModal.group,
          child: AppDropdown<String?>(
            // DropdownButton asserts on a value with no item, so a dangling
            // `_groupId` (see `knownGroupId` above) falls back to "no group"
            // rather than crashing the modal.
            value: knownGroupId,
            items: [null, for (final g in groups) g.id],
            itemLabel: (id) => id == null
                ? tr.participantModal.groupNone
                : groups.firstWhere((g) => g.id == id).name,
            onChanged: (id) => setState(() => _groupId = id),
          ),
        ),
        const SizedBox(height: Space.s14),
        LabeledField(
          label: tr.participantModal.groupRole,
          // `groupRole` is meaningless while no group is chosen.
          child: Opacity(
            opacity: knownGroupId == null ? 0.5 : 1,
            child: SegmentedTabs(
              index: GroupRole.values.indexOf(_groupRole),
              segments: [
                for (final r in GroupRole.values)
                  (icon: null, label: r.label(tr)),
              ],
              onChanged: knownGroupId == null
                  ? null
                  : (i) => setState(() => _groupRole = GroupRole.values[i]),
            ),
          ),
        ),
        const SizedBox(height: Space.s18),
        _AvailableRow(
          active: _active,
          onChanged: (v) => setState(() => _active = v),
        ),
      ],
    );
  }
}

/// Privilege radio card (`.priv-option`): circle + title + description.
class _RoleOption extends StatelessWidget {
  const _RoleOption({
    required this.role,
    required this.selected,
    required this.onTap,
  });

  final Role role;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      // A full-width row: the card factor, not the control one.
      pressScale: Motion.pressScaleSurface,
      builder: (context, hovered, _) {
        return AnimatedContainer(
          duration: Motion.of(context, Motion.instant),
          curve: Motion.curve,
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s14,
            vertical: Space.s12,
          ),
          decoration: BoxDecoration(
            color: selected ? t.accentTint : t.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? t.accent : (hovered ? t.accent : t.border),
              width: 1.5,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 18,
                height: 18,
                margin: const EdgeInsets.only(top: 1),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? t.accent : t.border,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: t.accent,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role.label(context.t),
                      style: TextStyle(
                        fontSize: AppText.body,
                        fontWeight: FontWeight.w800,
                        color: t.text,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _roleDesc(role, context.t),
                      style: TextStyle(
                        fontSize: AppText.caption,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: t.textMute,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "Disponible" row with a switch (`.set-row`): maps to `active`.
class _AvailableRow extends StatelessWidget {
  const _AvailableRow({required this.active, required this.onChanged});

  final bool active;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t.participantModal.available,
                style: TextStyle(
                  fontSize: AppText.body,
                  fontWeight: FontWeight.w700,
                  color: t.text,
                ),
              ),
              Text(
                context.t.participantModal.availableDesc,
                style: TextStyle(
                  fontSize: AppText.small,
                  fontWeight: FontWeight.w600,
                  color: t.textMute,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        AppSwitch(value: active, onChanged: onChanged),
      ],
    );
  }
}
