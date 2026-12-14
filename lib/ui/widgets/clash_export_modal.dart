import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/autofill/clash.dart';
import '../../domain/rota_labels.dart';
import '../../i18n/strings.g.dart';
import '../../state/clash_provider.dart';
import '../theme/app_theme.dart';
import '../theme/dimens.dart';
import '../theme/tokens.dart';
import 'app_modal.dart';
import 'modal_shell.dart';

/// Whether the export about to run may go ahead.
///
/// Any sheet that would print a clash is asked about first — the rota or the
/// weeks on the page. The spec wants the warning before the printer, not
/// after, and the flagged cells are on a screen the person may not be looking
/// at when they press export.
Future<bool> confirmClashFreeExport(BuildContext context, WidgetRef ref) async {
  // Listened for the length of the wait: a provider nobody listens to is
  // paused, and the streams it waits on with it, so the read never completes.
  final subscription = ref.listenManual(exportClashesProvider, (_, _) {});
  final List<MeetingClash> clashes;
  try {
    clashes = await ref.read(exportClashesProvider.future);
  } finally {
    subscription.close();
  }
  if (clashes.isEmpty) return true;
  if (!context.mounted) return false;
  final go = await showAppModal<bool>(
    context,
    builder: (ctx, sheet, close) =>
        ClashExportModal(sheet: sheet, onClose: close, clashes: clashes),
  );
  return go == true;
}

/// The clashes a sheet would print, each under the meeting it happens at.
class ClashExportModal extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final tr = context.t;
    final t = context.tokens;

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
                    meetingKeyLabel(tr, clash.meetingKey),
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
}
