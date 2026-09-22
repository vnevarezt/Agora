import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/program_type.dart';
import '../../i18n/strings.g.dart';
import '../../models/person.dart';
import '../../models/position.dart';
import '../../state/dashboard_provider.dart';
import '../../state/positions_provider.dart';
import '../theme/app_theme.dart';
import '../theme/dimens.dart';
import '../theme/tokens.dart';
import '../widgets/app_modal.dart';
import '../widgets/bound_text_field.dart';
import '../widgets/labeled_field.dart';
import '../widgets/modal_shell.dart';
import 'settings_card.dart';

/// Configures one catalogue post: what the congregation calls it, how many
/// people it takes, which meetings it is filled for, how it is handed out and
/// whom it is restricted to.
Future<void> showPositionModal(BuildContext context, Position post) {
  return showAppModal<void>(
    context,
    builder: (ctx, sheet, close) =>
        PositionModal(post: post, sheet: sheet, onClose: close),
  );
}

class PositionModal extends ConsumerStatefulWidget {
  const PositionModal({
    super.key,
    required this.post,
    required this.sheet,
    required this.onClose,
  });

  final Position post;
  final bool sheet;
  final VoidCallback onClose;

  @override
  ConsumerState<PositionModal> createState() => _PositionModalState();
}

class _PositionModalState extends ConsumerState<PositionModal> {
  late String? _name = widget.post.name;
  late int _min = widget.post.minPerMeeting;
  late int _max = widget.post.maxPerMeeting;
  late PositionAppliesTo _appliesTo = widget.post.appliesTo;
  late PositionRotation _rotation = widget.post.rotation;
  late Role? _privilege = widget.post.requiresPrivilege;
  bool _busy = false;

  /// The most people one cell can hold before the printed column stops being
  /// readable. Not a data constraint — a congregation that needs more is
  /// telling us something about the sheet, not about the catalogue.
  static const _maxPerMeetingCap = 6;

  Future<void> _save() async {
    setState(() => _busy = true);
    // A name typed and then cleared is a reset, not an empty name: null sends
    // the post back to the seed's translated label.
    final trimmed = _name?.trim();
    await ref
        .read(positionsRepositoryProvider)
        .save(
          widget.post.copyWith(
            name: trimmed == null || trimmed.isEmpty ? null : trimmed,
            minPerMeeting: _min,
            maxPerMeeting: _max,
            appliesTo: _appliesTo,
            rotation: _rotation,
            requiresPrivilege: _privilege,
          ),
        );
    if (mounted) widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.t;
    final t = context.tokens;
    final seed = seedFor(widget.post);
    return ModalShell(
      sheet: widget.sheet,
      onClose: widget.onClose,
      title: widget.post.label(seed, tr),
      desc: seed == null ? null : seed.department.label(tr),
      primaryLabel: tr.common.saveChanges,
      primaryBusy: _busy,
      onPrimary: _busy ? null : _save,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledField(
            label: tr.positions.nameLabel,
            child: BoundTextField(
              initial: _name ?? '',
              // The seed's label, so clearing the field visibly returns to it
              // rather than looking like it lost the name.
              hint: seed?.label(tr) ?? tr.positions.nameHint,
              onChanged: (v) => _name = v,
            ),
          ),
          const SizedBox(height: Space.s14),
          Text(
            tr.positions.perMeeting,
            style: TextStyle(fontSize: AppText.caption, color: t.textDim),
          ),
          const SizedBox(height: Space.s8),
          SettingsGrid(
            children: [
              LabeledField(
                label: tr.positions.minLabel,
                child: AppDropdown<int>(
                  value: _min,
                  // Zero is a real answer: a post the congregation keeps but
                  // does not always fill.
                  items: [for (var i = 0; i <= _max; i++) i],
                  itemLabel: (i) => '$i',
                  onChanged: (v) => setState(() => _min = v),
                ),
              ),
              LabeledField(
                label: tr.positions.maxLabel,
                child: AppDropdown<int>(
                  value: _max,
                  items: [for (var i = 1; i <= _maxPerMeetingCap; i++) i],
                  itemLabel: (i) => '$i',
                  onChanged: (v) => setState(() {
                    _max = v;
                    // The pair cannot invert: raising the floor above the
                    // ceiling would save a post nothing can ever fill.
                    if (_min > _max) _min = _max;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s14),
          LabeledField(
            label: tr.positions.appliesToLabel,
            child: AppDropdown<PositionAppliesTo>(
              value: _appliesTo,
              items: PositionAppliesTo.values,
              itemLabel: (v) => switch (v) {
                PositionAppliesTo.midweek => tr.positions.appliesMidweek,
                PositionAppliesTo.weekend => tr.positions.appliesWeekend,
                PositionAppliesTo.both => tr.positions.appliesBoth,
              },
              onChanged: (v) => setState(() => _appliesTo = v),
            ),
          ),
          const SizedBox(height: Space.s14),
          LabeledField(
            label: tr.positions.rotationLabel,
            child: AppDropdown<PositionRotation>(
              value: _rotation,
              items: PositionRotation.values,
              itemLabel: (v) => switch (v) {
                PositionRotation.rotate => tr.positions.rotationRotate,
                PositionRotation.repeat => tr.positions.rotationRepeat,
              },
              onChanged: (v) => setState(() => _rotation = v),
            ),
          ),
          const SizedBox(height: Space.s14),
          LabeledField(
            label: tr.positions.privilegeLabel,
            child: AppDropdown<Role?>(
              value: _privilege,
              // Null first: most posts restrict nobody, and a privilege set
              // by accident hides people from the picker with no way for the
              // congregation to see why.
              items: [null, ...Role.values],
              itemLabel: (v) => v?.label(tr) ?? tr.positions.privilegeNone,
              onChanged: (v) => setState(() => _privilege = v),
            ),
          ),
        ],
      ),
    );
  }
}
