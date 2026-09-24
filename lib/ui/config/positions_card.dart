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
import '../widgets/app_spinner.dart';
import '../widgets/app_switch.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_header.dart';
import 'position_modal.dart';
import 'settings_card.dart';

/// The congregation's own catalogue of posts.
///
/// **Chunked by department, never one flat list.** The full catalogue is
/// nineteen posts, about five times what a reader holds at once, so the
/// department heading is what makes it readable rather than decoration.
///
/// Personalisation here is subtractive: everything the type knows about is
/// listed, and the congregation switches off what it does not use. Nothing
/// is ever deleted — the rows are synced and a printed sheet references
/// them, so a post that stops being used still has to resolve.
class PositionsCard extends ConsumerWidget {
  const PositionsCard({
    super.key,
    required this.congregationId,
    required this.editable,
  });

  final String? congregationId;

  /// Whether this member may edit the posts of one program type. Asked per
  /// type, not once for the card: the catalogue now shows every type the
  /// congregation runs, and a member may hold the capability for one and not
  /// the other. The rules would bounce a write they do not hold, and one
  /// bounced doc fails the whole push batch.
  final bool Function(String programTypeId) editable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    final cid = congregationId;
    return SettingsCard(
      title: tr.positions.catalogueTitle,
      desc: tr.positions.catalogueDesc,
      children: [
        if (cid == null)
          _empty(context)
        else
          ref
              .watch(congregationCatalogueProvider(cid))
              .when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: Space.s18),
                  child: Center(child: AppSpinner()),
                ),
                // The catalogue is local data; a read that fails is a broken
                // database, not an empty congregation. Saying so beats
                // showing a list that looks deliberately short.
                error: (e, _) => _empty(context),
                data: (posts) => posts.isEmpty
                    ? _empty(context)
                    : _sections(context, ref, posts),
              ),
      ],
    );
  }

  Widget _empty(BuildContext context) => EmptyState(
    icon: Icons.checklist_outlined,
    message: context.t.positions.catalogueEmpty,
  );

  /// Every department of every program type the congregation runs.
  ///
  /// There is no heading per program type above the departments: a department
  /// already names the work ("Acomodadores", "Audio y video"), and the person
  /// pruning a post is looking for the post, not for which program declares
  /// it.
  Widget _sections(BuildContext context, WidgetRef ref, List<Position> posts) {
    final tr = context.t;
    final groups = catalogueSections(posts);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in groups) ...[
          SectionHeader(
            // A department the code no longer names still shows, under its
            // stored key: a post must not vanish because its group did.
            title: d.seed?.label(tr) ?? d.key,
            done: d.posts.where((p) => p.active).length,
            total: d.posts.length,
          ),
          for (var i = 0; i < d.posts.length; i++)
            PositionRow(
              post: d.posts[i],
              seed: seedFor(d.posts[i]),
              first: i == 0,
              // Reorder is within the department, so the ends of the
              // department are the ends of the arrows.
              onUp: editable(d.programTypeId) && i > 0
                  ? () => _move(ref, posts, d.posts[i], -1)
                  : null,
              onDown: editable(d.programTypeId) && i < d.posts.length - 1
                  ? () => _move(ref, posts, d.posts[i], 1)
                  : null,
              onConfigure: editable(d.programTypeId)
                  ? () => showPositionModal(context, d.posts[i])
                  : null,
              onActiveChanged: !editable(d.programTypeId)
                  ? null
                  : (v) => ref
                        .read(positionsRepositoryProvider)
                        .setActive(d.posts[i], v),
            ),
        ],
      ],
    );
  }

  /// Moves [post] one place inside its own type's catalogue and writes the
  /// result. The list handed to `reorder` is that type's FULL catalogue:
  /// sortIndex is per congregation and type, so reindexing one department
  /// alone would collide with the next — and reindexing across types would
  /// renumber a catalogue nobody touched.
  void _move(WidgetRef ref, List<Position> posts, Position post, int delta) {
    final next = [
      for (final p in posts)
        if (p.programTypeId == post.programTypeId) p,
    ];
    final from = next.indexWhere((p) => p.id == post.id);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= next.length) return;
    next.insert(to, next.removeAt(from));
    ref.read(positionsRepositoryProvider).reorder(next);
  }
}

/// One post in the catalogue. Presentational: every action is a callback, so
/// the component catalogue renders it without a database behind it and a
/// disabled action is expressed by passing null rather than by a flag.
class PositionRow extends StatelessWidget {
  const PositionRow({
    super.key,
    required this.post,
    required this.seed,
    required this.first,
    this.onUp,
    this.onDown,
    this.onConfigure,
    this.onActiveChanged,
  });

  final Position post;

  /// The seed the post came from, or null once the code no longer has one —
  /// then the stored key is the last thing left to call it.
  final PositionSeed? seed;

  final bool first;

  /// Null at the ends of the department, and for a member the rules would
  /// bounce: one bounced doc fails the whole push batch.
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback? onConfigure;
  final ValueChanged<bool>? onActiveChanged;

  @override
  Widget build(BuildContext context) {
    final tr = context.t;
    final t = context.tokens;
    return SettingRow(
      first: first,
      title: post.label(seed, tr),
      subtitle: _summary(context),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onUp,
            icon: const Icon(Icons.keyboard_arrow_up, size: AppIcon.control),
            tooltip: tr.positions.moveUp,
            color: t.textMute,
          ),
          IconButton(
            onPressed: onDown,
            icon: const Icon(Icons.keyboard_arrow_down, size: AppIcon.control),
            tooltip: tr.positions.moveDown,
            color: t.textMute,
          ),
          IconButton(
            onPressed: onConfigure,
            icon: const Icon(Icons.tune, size: AppIcon.control),
            tooltip: tr.positions.edit,
            color: t.textMute,
          ),
          AppSwitch(value: post.active, onChanged: onActiveChanged),
        ],
      ),
    );
  }

  /// One line saying what the post costs the congregation: how many people it
  /// takes, which meetings, and whom it is restricted to.
  String _summary(BuildContext context) {
    final tr = context.t;
    final parts = <String>[
      if (post.maxPerMeeting == 1 && post.minPerMeeting == 1)
        tr.positions.capacityOne
      else
        tr.positions.capacity(
          min: '${post.minPerMeeting}',
          max: '${post.maxPerMeeting}',
        ),
      switch (post.appliesTo) {
        PositionAppliesTo.midweek => tr.positions.appliesMidweek,
        PositionAppliesTo.weekend => tr.positions.appliesWeekend,
        PositionAppliesTo.both => tr.positions.appliesBoth,
      },
      if (post.requiresPrivilege case final privilege?) privilege.label(tr),
      if (post.targetKind == SlotTarget.group) tr.positions.targetGroup,
      if (!post.active) tr.positions.pruned,
    ];
    return parts.join(' · ');
  }
}
