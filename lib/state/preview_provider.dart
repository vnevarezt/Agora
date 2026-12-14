import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/files/file_saver.dart';
import '../domain/meeting_language.dart';
import '../i18n/strings.g.dart';
import '../pdf/pdf_rasterizer.dart';
import '../domain/rota_labels.dart';
import '../models/program_row.dart';
import '../pdf/program_document.dart';
import '../pdf/rota_document.dart';
import 'app_settings.dart';
import 'dashboard_provider.dart';
import 'editor_session.dart';
import 'program_form.dart';
import 'rota_form.dart';
import 'weeks_provider.dart';

/// Output file kind the user picked in the export menu.
enum ExportFormat { pdf, png }

/// What to do with the exported bytes.
enum ExportAction {
  /// Pick a location and write the file there (dialog / document picker).
  saveAs,

  /// Hand to the native share sheet (WhatsApp, Mail, Drive, AirDrop…).
  share,
}

/// Native save mechanism (dialog on desktop, document picker on mobile) and
/// the share sheet.
final fileSaverProvider = Provider<FileSaver>((ref) => FileSaver());

/// Language the printed program is rendered in.
///
/// This is the congregation's MEETING language, not the app language: the
/// sheet is pinned on a board for that congregation, so it must match how the
/// meeting is actually held. Running the UI in English while printing a
/// Spanish program is the normal case, not an edge one.
final programLocaleProvider = Provider<AppLocale>((ref) {
  final congregationId = ref.watch(editorCongregationIdProvider);
  for (final c in ref.watch(congregationsProvider)) {
    if (c.id == congregationId) {
      return programLocaleFor(c.settings.meetingLanguage);
    }
  }
  return programLocaleFor('spanish');
});

/// Everything the rota sheet needs, or null when the editor is on the weeks.
///
/// Built here rather than in the document because the header strings come
/// from the congregation's settings, which the PDF layer does not read — the
/// same boundary the meetings and the catalogue already cross.
typedef RotaSheet = ({
  RotaEntry entry,
  String congregation,
  String period,
  String schedule,
  int revision,
});

final rotaSheetProvider = Provider<RotaSheet?>((ref) {
  final program = ref.watch(editorRotaProvider);
  final layout = ref.watch(rotaLayoutProvider);
  if (program == null || layout == null) return null;
  final assignments =
      ref.watch(rotaAssignmentsProvider).value ?? Assignments.empty;
  // The MEETING language, like the S-140: the sheet is pinned on a board for
  // a congregation, not read in whatever language the app happens to be in.
  final tr = ref.watch(programLocaleProvider).buildSync();
  final congregationId = ref.watch(editorCongregationIdProvider);
  final congregation = ref
      .watch(congregationsProvider)
      .where((c) => c.id == congregationId)
      .firstOrNull;
  return (
    entry: (layout: layout, assignments: assignments),
    congregation: congregation?.name ?? '',
    period: rotaPeriodLabel(tr, program.periodStart),
    schedule: congregation == null
        ? ''
        : rotaScheduleLabel(tr, congregation.settings),
    revision: program.revision,
  );
});

/// The programs the sheet would print if it were exported now: the open rota,
/// or the weeks on the page — two of them when two weeks share a sheet.
final sheetProgramIdsProvider = Provider<Set<String>>((ref) {
  if (ref.watch(rotaSheetProvider) != null) {
    final rota = ref.watch(editorRotaProvider);
    return rota == null ? const {} : {rota.id};
  }
  final programs = ref.watch(weekProgramsProvider);
  return {
    for (final i in sheetWeekIndices(
      ref.watch(formProvider.select((f) => f.weekIndex)),
      programs.length,
      ref.watch(twoPerSheetProvider),
    ))
      programs[i].id,
  };
});

/// Live preview: rasterizes the page (pdfium) when the data changes, with a
/// debounce so typing feels real-time.
final previewProvider =
    NotifierProvider<PreviewController, AsyncValue<ui.Image>>(
      PreviewController.new,
    );

class PreviewController extends Notifier<AsyncValue<ui.Image>> {
  Timer? _debounce;
  int _seq = 0; // discards stale renders
  double _scale = 3.0; // raster resolution; grows with zoom
  ui.Image? _current;

  @override
  AsyncValue<ui.Image> build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _current?.dispose();
    });
    // Re-render when the sheet's content changes. [sheetEntriesProvider] already
    // covers the week(s), schedule, names, chairman and the two-per-sheet flag;
    // congregation and auxRoom are document-level, watched separately.
    ref.listen(sheetEntriesProvider, (_, _) => _scheduleRender());
    ref.listen(
      formProvider.select((f) => (f.congregationId, f.auxRoom)),
      (_, _) => _scheduleRender(),
    );
    // The sheet is rendered in the congregation's MEETING language, so it is
    // that — not the app language — that invalidates it.
    ref.listen(programLocaleProvider, (_, _) => _scheduleRender());
    // The rota is a different document with its own data; switching to it, or
    // writing a name into it, invalidates the same preview.
    ref.listen(rotaSheetProvider, (_, _) => _scheduleRender());
    _scheduleRender();
    return const AsyncValue.loading();
  }

  void _scheduleRender() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), _render);
  }

  /// The document the editor currently has open, as PDF bytes. Null when
  /// there is nothing to draw — no weeks picked, and no rota selected.
  Future<Uint8List?> _currentPdf() async {
    final rota = ref.read(rotaSheetProvider);
    if (rota != null) {
      return buildRotaPdf(
        locale: ref.read(programLocaleProvider),
        congregation: rota.congregation,
        period: rota.period,
        schedule: rota.schedule,
        revision: rota.revision,
        entry: rota.entry,
      );
    }
    final entries = ref.read(sheetEntriesProvider);
    if (entries.isEmpty) return null;
    final f = ref.read(formProvider);
    return buildProgramSheetPdf(
      locale: ref.read(programLocaleProvider),
      congregation: f.congregationId,
      entries: entries,
      auxRoom: f.auxRoom,
      twoPerSheet: ref.read(twoPerSheetProvider),
    );
  }

  Future<void> _render() async {
    final seq = ++_seq;
    try {
      final pdf = await _currentPdf();
      if (pdf == null) return;
      final img = await rasterizePage(pdf, scale: _scale);
      if (seq != _seq) {
        img.dispose();
        return;
      }
      _current?.dispose();
      _current = img;
      state = AsyncValue.data(img);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Re-rasterizes at higher resolution based on the zoom level (sharpness).
  void adjustZoomQuality(double zoom) {
    final target = (zoom * 2.0).clamp(3.0, 6.0);
    if ((target - _scale).abs() >= 0.5) {
      _scale = target;
      _render();
    }
  }

  /// Builds the current sheet in [format] and either saves it where the user
  /// chooses or opens the share sheet, per [action]. [shareOrigin] anchors the
  /// share popover on iPad/macOS (global rect of the button that opened it).
  Future<SaveOutcome> export({
    required ExportFormat format,
    required ExportAction action,
    ui.Rect? shareOrigin,
  }) async {
    final pdf = await _currentPdf();
    if (pdf == null) {
      // Surfaced to the user by `ui/widgets/export_actions.dart`, so it has
      // to be localized. Global `t`: no BuildContext in a provider.
      throw Exception(t.export.noWeeks);
    }

    final Uint8List bytes;
    final String extension;
    final String mimeType;
    switch (format) {
      case ExportFormat.pdf:
        bytes = pdf;
        extension = 'pdf';
        mimeType = 'application/pdf';
      case ExportFormat.png:
        bytes = await renderPagePng(pdf);
        extension = 'png';
        mimeType = 'image/png';
    }

    final name = _suggestedName(extension);
    final saver = ref.read(fileSaverProvider);
    return switch (action) {
      ExportAction.saveAs => saver.saveAs(
        bytes: bytes,
        suggestedName: name,
        extension: extension,
        mimeType: mimeType,
        typeLabel: extension.toUpperCase(),
      ),
      ExportAction.share => saver.share(
        bytes: bytes,
        suggestedName: name,
        mimeType: mimeType,
        originRect: shareOrigin,
      ),
    };
  }

  /// e.g. `programa-202605-s3.pdf` (one week) or `programa-202605-s3-s4.png`
  /// (two-per-sheet). The suffix lists every week printed on the sheet.
  String _suggestedName(String extension) {
    final rota = ref.read(rotaSheetProvider);
    if (rota != null) {
      // The month, not a week range: a file called `programa-202608-s1` for a
      // whole month is a file nobody finds again.
      final month = ref.read(editorRotaProvider)?.date ?? '';
      return 'tareas-$month.$extension';
    }
    final f = ref.read(formProvider);
    final weeks = ref.read(weeksProvider).asData?.value ?? const [];
    final indices = sheetWeekIndices(
      f.weekIndex,
      weeks.length,
      ref.read(twoPerSheetProvider),
    );
    final label = indices.map((i) => 's${i + 1}').join('-');
    return 'programa-${f.issue}-$label.$extension';
  }
}
