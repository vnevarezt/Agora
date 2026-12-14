import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/autofill/clash.dart';
import '../../domain/program_type.dart';
import '../../domain/rota_labels.dart';
import '../../i18n/strings.g.dart';
import '../../state/clash_provider.dart';
import '../../state/preview_provider.dart';
import '../../state/rota_form.dart';
import '../theme/app_theme.dart';
import '../theme/dimens.dart';
import '../theme/tokens.dart';
import 'app_modal.dart';
import 'modal_shell.dart';

/// Whether the export about to run may go ahead.
///
/// A rota with a clash is asked about first and every other export passes: the
/// spec wants the warning before the printer, not after, and the flagged cells
/// are on a screen the person may not be looking at when they press export.
Future<bool> confirmClashFreeExport(BuildContext context, WidgetRef ref) async {
  if (ref.read(rotaSheetProvider) == null) return true;
  final clashes = ref.read(rotaClashesProvider);
  if (clashes.isEmpty) return true;
  final go = await showAppModal<bool>(
    context,
    builder: (ctx, sheet, close) =>
        ClashExportModal(sheet: sheet, onClose: close, clashes: clashes),
  );
  return go == true;
}

/// The clashes a sheet would print, each under the meeting it happens at.
class ClashExportModal extends ConsumerWidget {
  const ClashExportModal({
    super.key,
    required this.sheet,
    required this.onClose,
    required this.clashes,
  });

  final bool sheet;
  final VoidCallback onClose;
  final List<MeetingClash> clashes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.t;
    final t = context.tokens;
    final meetings = ref.watch(rotaLayoutProvider)?.meetings ?? const [];

    return ModalShell(
      sheet: sheet,
      onClose: onClose,
      title: tr.rota.clashTitle,
      desc: tr.rota.clashExportDesc,
      primaryLabel: tr.rota.clashExportAnyway,
      onPrimary: () => Navigator.of(context).pop(true),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final clash in clashes)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _meetingLabel(tr, meetings, clash.meetingKey),
                    style: TextStyle(
                      fontSize: AppText.small,
                      fontWeight: FontWeight.w700,
                      color: t.text,
                    ),
                  ),
                  const SizedBox(height: Space.s2),
                  Text(
                    tr.rota.clash(name: clash.displayName),
                    style: TextStyle(fontSize: AppText.small, color: t.warning),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _meetingLabel(
    Translations tr,
    List<RotaMeeting> meetings,
    String meetingKey,
  ) {
    for (final meeting in meetings) {
      if (meeting.key == meetingKey) return rotaMeetingLabel(tr, meeting);
    }
    return meetingKey;
  }
}
