import 'package:flutter/material.dart';

import '../../domain/program_type.dart';
import '../../i18n/strings.g.dart';
import '../../models/position.dart';
import '../theme/app_theme.dart';
import '../theme/dimens.dart';
import '../theme/tokens.dart';
import '../widgets/filter_pill.dart';
import '../widgets/labeled_field.dart';

/// Which posts a person can be assigned to: `Person.qualifications`, holding
/// `Positions.key` values.
///
/// Presentational — the selection is handed in and handed back, so the
/// component catalogue renders it without a database.
///
/// Only ACTIVE posts are offered. A key the person already holds for a post
/// the congregation has since pruned is kept but not shown: dropping it here
/// would quietly un-qualify somebody the moment a post was switched off, and
/// switching it back on would not bring them back.
class QualificationPicker extends StatelessWidget {
  const QualificationPicker({
    super.key,
    required this.catalogue,
    required this.seedFor,
    required this.selected,
    required this.onChanged,
  });

  final List<Position> catalogue;

  /// Resolves a post's seed so an unrenamed one shows its translated label.
  final PositionSeed? Function(Position) seedFor;

  final Set<String> selected;

  /// Null for a viewer who may not edit this person.
  final ValueChanged<Set<String>>? onChanged;

  void _toggle(String key) {
    final next = {...selected};
    if (!next.remove(key)) next.add(key);
    onChanged!(next);
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.t;
    final t = context.tokens;
    final offered = [
      for (final p in catalogue)
        if (p.active) p,
    ];

    return LabeledField(
      label: tr.positions.canHold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            offered.isEmpty
                ? tr.positions.canHoldEmpty
                : tr.positions.canHoldDesc,
            style: TextStyle(fontSize: AppText.caption, color: t.textMute),
          ),
          if (offered.isNotEmpty) ...[
            const SizedBox(height: Space.s8),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final p in offered)
                  FilterPill(
                    label: p.label(seedFor(p), tr),
                    active: selected.contains(p.key),
                    onTap: onChanged == null ? () {} : () => _toggle(p.key),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
