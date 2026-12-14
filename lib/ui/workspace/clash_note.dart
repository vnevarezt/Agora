import 'package:flutter/material.dart';

import '../../i18n/strings.g.dart';
import '../theme/app_theme.dart';
import '../theme/dimens.dart';
import '../theme/tokens.dart';

/// Why a cell is flagged, under it: the border alone would say something is
/// wrong without saying what, and a screen reader would get nothing at all.
class ClashNote extends StatelessWidget {
  const ClashNote({super.key, required this.name});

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
