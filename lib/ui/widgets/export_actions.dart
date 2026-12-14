import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_snack_bar.dart';
import 'clash_export_modal.dart';
import '../../data/files/file_saver.dart';
import '../../i18n/strings.g.dart';
import '../../state/preview_provider.dart';
import '../../state/ui_state.dart';

/// Runs one export (build → save-as or share) and reports the outcome via a
/// snackbar. Shared by the desktop export menu and the mobile export sheet so
/// both behave identically. [context] must stay mounted for the messenger, so
/// pass a bar/screen context, not a menu item that closes first.
Future<void> runExport(
  BuildContext context,
  WidgetRef ref, {
  required ExportFormat format,
  required ExportAction action,
  Rect? shareOrigin,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final tr = context.t;
  final bool go;
  try {
    go = await confirmClashFreeExport(context, ref);
  } catch (e) {
    showAppSnack(
      messenger,
      message: tr.export.error(error: e),
      kind: AppSnackKind.failure,
    );
    return;
  }
  if (!go || !context.mounted) return;
  ref.read(exportBusyProvider.notifier).set(true);
  try {
    final outcome = await ref
        .read(previewProvider.notifier)
        .export(format: format, action: action, shareOrigin: shareOrigin);
    switch (outcome) {
      case SaveDone(:final path):
        showAppSnack(
          messenger,
          message: tr.export.success(path: path),
          kind: AppSnackKind.success,
        );
      case SaveShared():
        showAppSnack(
          messenger,
          message: tr.export.shared,
          kind: AppSnackKind.success,
        );
      case SaveCanceled():
        break; // user's choice, no feedback needed
    }
  } catch (e) {
    showAppSnack(
      messenger,
      message: tr.export.error(error: e),
      kind: AppSnackKind.failure,
    );
  } finally {
    ref.read(exportBusyProvider.notifier).set(false);
  }
}

/// Global rect of the widget at [context], used to anchor the share popover on
/// iPad/macOS. Null when the box isn't laid out yet.
Rect? originRectOf(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}
