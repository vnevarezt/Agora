import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/config_options.dart';
import '../../i18n/strings.g.dart';
import '../../models/congregation.dart';
import '../../models/congregation_invite.dart';
import '../../models/congregation_member.dart';
import '../../models/congregation_settings.dart';
import '../../models/member_capabilities.dart';
import '../../state/dashboard_provider.dart';
import '../../state/mwb_sync.dart';
import '../../state/sync_provider.dart';
import '../theme/app_theme.dart';
import '../theme/dimens.dart';
import '../theme/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_switch.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/bound_text_field.dart';
import '../widgets/danger_button.dart';
import '../widgets/dashed_border.dart';
import '../widgets/empty_state.dart';
import '../widgets/labeled_field.dart';
import '../widgets/motion.dart';
import 'invite_user_modal.dart';
import 'join_congregation_modal.dart';
import 'member_access_modal.dart';
import 'new_congregation_modal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'positions_card.dart';
import 'settings_card.dart';
import 'user_row.dart';

/// Settings "Congregación" tab. Congregation selector + details and
/// schedule, seeded from the DB row and persisted on edit (debounced).
class CongregationTab extends ConsumerStatefulWidget {
  const CongregationTab({super.key});

  @override
  ConsumerState<CongregationTab> createState() => _CongregationTabState();
}

class _CongregationTabState extends ConsumerState<CongregationTab> {
  String? _congregationId;
  String _name = '';
  String _number = '';
  // Selections are held as INDEXES, never as the localized label: the label
  // changes with the app language, which would strand the selection (and, on
  // save, silently write the schema defaults over the real settings).
  int _language = 0; // index into congregationLanguageCodes
  int _weekdayDay = 1; // Monday-first weekday index — Tuesday
  String _weekdayTime = '19:00';
  int _weekendDay = 6; // Sunday
  String _weekendTime = '10:00';
  bool _auxRoom = false;

  Timer? _saveDebounce;

  @override
  void dispose() {
    // Flush a pending save so the last keystroke is never lost.
    if (_saveDebounce?.isActive ?? false) {
      _saveDebounce!.cancel();
      _persist();
    }
    super.dispose();
  }

  /// Selects a congregation and seeds the fields from its stored row
  /// (schedule/language live in settingsJson).
  void _select(Congregation congregation, {bool notify = true}) {
    // Switching away flushes edits of the previous congregation.
    if (_saveDebounce?.isActive ?? false) {
      _saveDebounce!.cancel();
      _persist();
    }

    void apply() {
      final s = congregation.settings;
      final languageIndex = congregationLanguageCodes.indexOf(
        s.meetingLanguage,
      );
      _congregationId = congregation.id;
      _name = congregation.name;
      _number = congregation.number;
      _language = languageIndex < 0 ? 0 : languageIndex;
      _weekdayDay = s.midweekDay;
      _weekdayTime = s.midweekTime;
      _weekendDay = s.weekendDay;
      _weekendTime = s.weekendTime;
      _auxRoom = s.auxRoom;
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
  }

  /// Persists the current fields (debounced: text fields fire per
  /// keystroke). Captured id guards against saving onto a new selection.
  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), _persist);
  }

  void _persist() {
    final id = _congregationId;
    if (id == null || _name.trim().isEmpty) return;
    // Re-checked here, not only on the widgets: this also runs from a
    // debounce timer and from dispose(), either of which can fire after the
    // capabilities changed under us.
    if (!ref.read(rightsProvider(id)).admin) return;
    ref
        .read(congregationActionsProvider)
        .update(
          id,
          name: _name.trim(),
          number: _number.trim(),
          settings: CongregationSettings(
            meetingLanguage: congregationLanguageCodes[_language],
            midweekDay: _weekdayDay,
            midweekTime: _weekdayTime.trim(),
            weekendDay: _weekendDay,
            weekendTime: _weekendTime.trim(),
            auxRoom: _auxRoom,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final congregations = ref.watch(congregationsProvider);

    // Keep a valid selection (the list changes in memory).
    if (congregations.isEmpty) {
      _congregationId = null;
    } else if (_congregationId == null ||
        !congregations.any((c) => c.id == _congregationId)) {
      _select(congregations.first, notify: false);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _congregationSelector(congregations),
        const SizedBox(height: Space.s18),
        if (congregations.isEmpty)
          _empty(context)
        else
          SettingsColumns(
            left: [_dataCard(), _scheduleCard()],
            right: [_usersCard(), _positionsCard()],
          ),
      ],
    );
  }

  Widget _empty(BuildContext context) {
    return EmptyState(
      icon: Icons.apartment_outlined,
      message: context.t.congregation.empty,
    );
  }

  Widget _congregationSelector(List<Congregation> congregations) {
    return Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final c in congregations)
          _CongregationChip(
            congregation: c,
            acceso: '',
            active: _congregationId == c.id,
            onTap: () => _select(c),
          ),
        _AddChip(onTap: () => showNewCongregation(context)),
      ],
    );
  }

  /// Whether this user may edit the congregation row itself.
  ///
  /// The most dangerous gate in the app: every keystroke here auto-saves,
  /// which enqueues a `congregation` item, which the rules only accept from
  /// an admin. Ungated, a non-admin typing in this card would fail the whole
  /// push batch and block their legitimate people/program writes behind it.
  bool get _canEditCongregation {
    final cid = _congregationId;
    return cid == null || ref.watch(rightsProvider(cid)).admin;
  }

  /// The catalogue is gated by the program-type capability, not by `admin`:
  /// a post is a `position` doc, and the items rule accepts it from whoever
  /// may edit that type's programs. Gating it wider would let a member write
  /// a doc the server bounces, and one bounced doc fails the whole batch.
  ///
  /// Asked per type, because the card shows every type the congregation runs
  /// and the capability is held per type.
  Widget _positionsCard() {
    final cid = _congregationId;
    final rights = cid == null ? null : ref.watch(rightsProvider(cid));
    return PositionsCard(
      congregationId: cid,
      editable: (typeId) => rights == null || rights.canEditProgram(typeId),
    );
  }

  Widget _dataCard() {
    final t = context.tokens;
    final tr = context.t;
    final editable = _canEditCongregation;
    return SettingsCard(
      title: tr.congregation.dataTitle,
      desc: tr.congregation.dataDesc,
      children: [
        SettingsGrid(
          children: [
            LabeledField(
              label: tr.congregation.name,
              child: BoundTextField(
                key: ValueKey('$_congregationId-name'),
                initial: _name,
                enabled: editable,
                onChanged: (v) {
                  _name = v;
                  _scheduleSave();
                },
              ),
            ),
            LabeledField(
              label: tr.congregation.number,
              child: BoundTextField(
                key: ValueKey('$_congregationId-number'),
                initial: _number,
                enabled: editable,
                style: AppText.mono(size: AppText.body, color: t.text),
                onChanged: (v) {
                  _number = v;
                  _scheduleSave();
                },
              ),
            ),
            LabeledField(
              label: tr.congregation.meetingLanguage,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppDropdown<int>(
                    value: _language,
                    items: [
                      for (var i = 0; i < meetingLanguages.length; i++) i,
                    ],
                    itemLabel: (i) => meetingLanguages[i],
                    onChanged: !editable
                        ? null
                        : (v) {
                            setState(() => _language = v);
                            _scheduleSave();
                          },
                  ),
                  // Right under the control that causes it, rather than in the
                  // dashboard's global indicator: switching language can mean
                  // a download, and the person who just switched is the one
                  // who needs to know it is happening.
                  if (_congregationId != null) ...[
                    const SizedBox(height: Space.s6),
                    _WorkbookStatusLine(congregationId: _congregationId!),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _scheduleCard() {
    final t = context.tokens;
    final tr = context.t;
    final mono = AppText.mono(size: AppText.body, color: t.text);
    // Same `congregation` item as _dataCard, same admin gate.
    final editable = _canEditCongregation;
    return SettingsCard(
      title: tr.congregation.scheduleTitle,
      desc: tr.congregation.scheduleDesc,
      children: [
        SettingsGrid(
          children: [
            LabeledField(
              label: tr.congregation.weekdayDay,
              child: AppDropdown<int>(
                value: _weekdayDay,
                items: [for (var i = 0; i < daysOfWeek.length; i++) i],
                itemLabel: (i) => daysOfWeek[i],
                onChanged: !editable
                    ? null
                    : (v) {
                        setState(() => _weekdayDay = v);
                        _scheduleSave();
                      },
              ),
            ),
            LabeledField(
              label: tr.congregation.weekdayTime,
              child: BoundTextField(
                key: ValueKey('$_congregationId-he'),
                initial: _weekdayTime,
                enabled: editable,
                style: mono,
                onChanged: (v) {
                  _weekdayTime = v;
                  _scheduleSave();
                },
              ),
            ),
            LabeledField(
              label: tr.congregation.weekendDay,
              child: AppDropdown<int>(
                value: _weekendDay,
                items: [for (var i = 0; i < daysOfWeek.length; i++) i],
                itemLabel: (i) => daysOfWeek[i],
                onChanged: !editable
                    ? null
                    : (v) {
                        setState(() => _weekendDay = v);
                        _scheduleSave();
                      },
              ),
            ),
            LabeledField(
              label: tr.congregation.weekendTime,
              child: BoundTextField(
                key: ValueKey('$_congregationId-hf'),
                initial: _weekendTime,
                enabled: editable,
                style: mono,
                onChanged: (v) {
                  _weekendTime = v;
                  _scheduleSave();
                },
              ),
            ),
          ],
        ),
        SettingRow(
          title: tr.congregation.auxRoom,
          subtitle: tr.congregation.auxRoomDesc,
          trailing: AppSwitch(
            value: _auxRoom,
            onChanged: !editable
                ? null
                : (v) {
                    setState(() => _auxRoom = v);
                    _scheduleSave();
                  },
          ),
        ),
      ],
    );
  }

  Widget _usersCard() {
    final t = context.tokens;
    final tr = context.t;
    final cid = _congregationId;
    // Putting a congregation in the cloud is not a per-congregation decision
    // the user takes: SyncController enables every local congregation once
    // the sync keys are ready. You can only invite into a space that exists,
    // and only as an admin.
    final synced = cid != null && ref.watch(isCongregationSyncedProvider(cid));
    final canInvite = synced && ref.watch(rightsProvider(cid)).admin;

    final isAdmin = canInvite;
    final members = cid == null
        ? const AsyncValue<List<CongregationMember>>.data([])
        : ref.watch(congregationMembersProvider(cid));
    // Only an admin may list invites (the rules deny everyone else), so
    // don't even open that listener for the rest.
    final invites = (cid == null || !isAdmin)
        ? const AsyncValue<List<CongregationInvite>>.data([])
        : ref.watch(congregationInvitesProvider(cid));
    final myUid = ref.watch(syncUidProvider);
    final adminCount = (members.value ?? const [])
        .where((m) => m.capabilities.admin)
        .length;

    return SettingsCard(
      title: tr.congregation.usersTitle,
      desc: tr.congregation.usersDesc,
      children: [
        switch (members) {
          AsyncError() => _hint(t, tr.congregation.membersError),
          AsyncValue(value: final rows?) when rows.isNotEmpty => Column(
            children: [
              for (final (i, m) in rows.indexed)
                UserRow(
                  first: i == 0,
                  name: _memberName(m, tr, isMe: m.uid == myUid),
                  email: m.email ?? '',
                  trailing: RolePill(role: _roleLabel(m.capabilities, tr)),
                  // Editing your own row is allowed on purpose: it is how
                  // a departing admin hands over and leaves.
                  onTap: !isAdmin
                      ? null
                      : () => showMemberAccess(
                          context,
                          congregationId: cid,
                          member: m,
                          adminCount: adminCount,
                        ),
                ),
            ],
          ),
          _ => _hint(t, tr.congregation.noUsers),
        },
        if ((invites.value ?? const []).isNotEmpty) ...[
          const SizedBox(height: Space.s14),
          _hint(t, tr.congregation.pendingLabel),
          for (final invite in invites.value!)
            _PendingInvite(
              invite: invite,
              onCancel: () => ref
                  .read(cckServiceProvider)
                  ?.cancelInvite(cid!, invite.tokenId),
            ),
        ],
        if (!isAdmin && cid != null && synced) ...[
          const SizedBox(height: Space.s10),
          _hint(t, tr.congregation.readOnly),
        ],
        const SizedBox(height: Space.s12),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            AppButton(
              variant: AppButtonVariant.ghost,
              icon: Icons.person_add_alt,
              label: tr.congregation.inviteUser,
              onPressed: canInvite ? () => showInviteUser(context, cid) : null,
            ),
            AppButton(
              variant: AppButtonVariant.ghost,
              icon: Icons.vpn_key_outlined,
              label: tr.congregation.joinWithCode,
              onPressed: () => showJoinCongregation(context),
            ),
          ],
        ),
        if (isAdmin) ...[
          const SizedBox(height: Space.s6),
          Align(
            alignment: Alignment.centerLeft,
            child: DangerButton(
              label: tr.congregation.deleteCloud,
              onTap: () => _deleteCongregationCloud(cid),
            ),
          ),
        ],
      ],
    );
  }

  /// Admin teardown of this congregation's cloud space (local data is kept).
  /// Destroys every other member's access, so it confirms first.
  Future<void> _deleteCongregationCloud(String cid) async {
    final tr = context.t;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr.congregation.deleteCloudTitle),
        content: Text(tr.congregation.deleteCloudConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr.common.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              tr.congregation.deleteCloudButton,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(deleteCongregationCloudProvider)(cid);
    } catch (_) {
      showAppSnack(
        messenger,
        message: tr.congregation.deleteCloudError,
        kind: AppSnackKind.failure,
      );
    }
  }

  Widget _hint(AppTokens t, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.s6),
    child: Text(
      text,
      style: TextStyle(
        fontSize: AppText.body,
        fontWeight: FontWeight.w600,
        color: t.textMute,
      ),
    ),
  );

  String _memberName(
    CongregationMember m,
    Translations tr, {
    required bool isMe,
  }) {
    final name = m.displayName ?? m.email ?? m.uid;
    return isMe ? '$name (${tr.congregation.you})' : name;
  }

  /// One pill for what is really three independent switches — the row is a
  /// summary; the modal shows the actual capabilities.
  String _roleLabel(MemberCapabilities caps, Translations tr) {
    if (caps.admin) return tr.congregation.roleAdmin;
    if (caps.canEditAnything) return tr.congregation.roleEditor;
    return tr.congregation.roleViewer;
  }
}

/// A pending invite: nobody has redeemed it yet, and an admin can cancel it.
class _PendingInvite extends StatelessWidget {
  const _PendingInvite({required this.invite, required this.onCancel});

  final CongregationInvite invite;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tr = context.t;
    final expiresAt = invite.expiresAt;
    final label = expiresAt == null
        ? ''
        : invite.isExpired(DateTime.now().toUtc())
        ? tr.invite.expired
        : tr.invite.expiresOn(
            date: MaterialLocalizations.of(
              context,
            ).formatShortDate(expiresAt.toLocal()),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s6),
      child: Row(
        children: [
          Icon(Icons.mail_outline, size: AppIcon.control, color: t.textMute),
          const SizedBox(width: Space.s8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppText.small,
                fontWeight: FontWeight.w600,
                color: t.textMute,
              ),
            ),
          ),
          AppButton(
            variant: AppButtonVariant.ghost,
            icon: Icons.close,
            label: tr.invite.cancel,
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}

/// Congregation selector chip: color dot + name + role pill.
class _CongregationChip extends StatelessWidget {
  const _CongregationChip({
    required this.congregation,
    required this.acceso,
    required this.active,
    required this.onTap,
  });

  final Congregation congregation;
  final String acceso;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      builder: (context, hovered, _) {
        final fg = active ? t.accentInk : (hovered ? t.text : t.textDim);
        return AnimatedContainer(
          duration: Motion.of(context, Motion.instant),
          curve: Motion.curve,
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: Space.s14),
          decoration: BoxDecoration(
            color: active ? t.accent : t.surface,
            borderRadius: BorderRadius.circular(Dimens.rPill),
            border: Border.all(
              color: active ? t.accent : (hovered ? t.accent : t.border),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: Color(congregation.color),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: Space.s8),
              Text(
                congregation.name,
                style: TextStyle(
                  fontSize: AppText.small,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              if (acceso.isNotEmpty) ...[
                const SizedBox(width: Space.s8),
                RolePill(role: acceso),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Dashed "Nueva congregación" chip (`.chip--add`).
class _AddChip extends StatelessWidget {
  const _AddChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      builder: (context, hovered, _) {
        final fg = t.accentOnSoft;
        return DashedBorder(
          color: hovered ? t.accent : t.border,
          radius: Dimens.rPill,
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.instant),
            curve: Motion.curve,
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: Space.s14),
            decoration: BoxDecoration(
              color: hovered ? t.accentTint : Colors.transparent,
              borderRadius: BorderRadius.circular(Dimens.rPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: AppIcon.control, color: fg),
                const SizedBox(width: Space.s6),
                Text(
                  context.t.congregation.newCongregation,
                  style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One quiet line telling the person who just switched the meeting language
/// whether the workbook for it is on hand. Text only, no spinner: the states
/// are slow and the card is already dense.
class _WorkbookStatusLine extends ConsumerWidget {
  const _WorkbookStatusLine({required this.congregationId});

  final String congregationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final tr = context.t;
    final status = ref.watch(
      congregationWorkbookStatusProvider(congregationId),
    );
    final language =
        meetingLanguages[congregationLanguageCodes
            .indexOf(
              ref.watch(congregationMeetingLanguageProvider(congregationId)),
            )
            .clamp(0, meetingLanguages.length - 1)];

    final (String message, Color color) = switch (status) {
      WorkbookStatus.ready => (
        tr.congregation.workbookReady(language: language),
        t.textMute,
      ),
      WorkbookStatus.downloading => (
        tr.congregation.workbookDownloading(language: language),
        t.accentStrong,
      ),
      WorkbookStatus.unavailable => (
        tr.congregation.workbookUnavailable(language: language),
        t.warning,
      ),
    };

    return Text(
      message,
      style: TextStyle(
        fontSize: AppText.small,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    );
  }
}
