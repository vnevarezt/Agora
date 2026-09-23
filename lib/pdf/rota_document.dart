// The monthly rota sheet: attendants and audio/video for a month of meetings.
//
// Rows are meetings and columns are posts, which is the way round the design
// package states and argues for: one post is one column and people stack
// inside the cell, never "Entrada 1 / Entrada 2", so the column count holds
// from month to month when the hall adds a third attendant and a reader looks
// for their name rather than a slot number.
//
// The principles it is drawn to (`html/09-bases-del-diseno.html`): horizontal
// rules only, because a closed grid competes with the names, which are the
// data; nothing centred, so a column can be scanned vertically; and an empty
// cell that says which kind of empty it is — a blank means nobody is assigned
// yet, and the dash means the post is not filled at that meeting at all.

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/background.dart';
import '../domain/attendants_av_type.dart';
import '../domain/program_type.dart';
import '../domain/program_types.dart';
import '../i18n/strings.g.dart';
import '../models/program_row.dart';
import 'pdf_theme.dart';

/// One month's worth of sheet: the structure ([layout]) kept apart from the
/// participant names ([assignments]). Plain data — safe to send to the
/// background isolate that renders the PDF.
typedef RotaEntry = ({RotaLayout layout, Assignments assignments});

/// The monthly rota as one portrait Letter page.
///
/// [period] ("AGOSTO 2026") and [schedule] ("viernes 19:30 · domingo 10:00")
/// arrive formatted: they come from the congregation's settings, which this
/// layer does not read. [revision] is the number printed in the header, and
/// what tells a congregation which copy on the noticeboard is current.
Future<Uint8List> buildRotaPdf({
  required AppLocale locale,
  required String congregation,
  required String period,
  required RotaEntry entry,
  String schedule = '',
  int revision = 0,
}) async {
  final fontBytes = await carlitoFontBytes();
  return runInBackground(
    () => _buildPdf(
      fontBytes: fontBytes,
      locale: locale,
      congregation: congregation,
      period: period,
      schedule: schedule,
      revision: revision,
      entry: entry,
    ),
  );
}

Future<Uint8List> _buildPdf({
  required CarlitoBytes fontBytes,
  required AppLocale locale,
  required String congregation,
  required String period,
  required String schedule,
  required int revision,
  required RotaEntry entry,
}) async {
  // Built HERE, inside the isolate: only the AppLocale enum crosses the
  // boundary, never the Translations object graph.
  final tr = locale.buildSync();
  final carlito = carlitoFromBytes(fontBytes);
  final doc = pw.Document();
  // MultiPage, not Page: one month is one SHEET, and the paper guide's own
  // verdict is that the face fills up — attendants and audio/video on the
  // front, the weekend programme on the back. Which band lands where is not
  // hardcoded: a band is an atomic block, so it moves to the next face when
  // this one is full, and a congregation with a different catalogue gets the
  // split its own catalogue implies.
  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        theme: carlito.theme,
        pageFormat: const PdfPageFormat(
          S140.pageWidth,
          S140.pageHeight,
          marginTop: S140.marginTop,
          marginBottom: S140.marginBottom,
          marginLeft: S140.marginLeft,
          marginRight: S140.marginRight,
        ),
      ),
      header: (ctx) =>
          ctx.pageNumber == 1 ? pw.SizedBox() : _continuedHeader(tr, period),
      // On every face: a reader holding the back of the sheet has to be able
      // to tell a dash from a name nobody has written yet.
      footer: (ctx) => _legend(tr),
      build: (ctx) => [
        ..._header(tr, congregation, period, schedule, revision),
        for (final band in entry.layout.bands) _band(tr, entry, band),
      ],
    ),
  );
  return doc.save();
}

List<pw.Widget> _header(
  Translations tr,
  String congregation,
  String period,
  String schedule,
  int revision,
) => [
  pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.end,
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            congregation,
            style: pw.TextStyle(
              fontSize: Rota.label,
              letterSpacing: Rota.labelTracking,
              color: S140.labelColor,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            tr.rota.title,
            style: pw.TextStyle(
              fontSize: S140.title,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(
            period,
            style: pw.TextStyle(
              fontSize: S140.week,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          if (schedule.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              schedule,
              style: pw.TextStyle(fontSize: Rota.label, color: S140.labelColor),
            ),
          ],
          pw.SizedBox(height: 2),
          // The paper is a living document: without a revision on it, two
          // versions circulate at once and nobody can tell which is current.
          pw.Text(
            tr.rota.revision(n: '$revision'),
            style: pw.TextStyle(
              fontSize: Rota.label,
              letterSpacing: Rota.labelTracking,
              color: S140.labelColor,
            ),
          ),
        ],
      ),
    ],
  ),
  pw.SizedBox(height: 6),
  pw.Container(height: 1, color: S140.lineColor),
];

/// One department: its coloured bar, the column headings, and a row per
/// meeting. The bar carries the colour AND the name — colour is never the
/// only signal, because the sheet survives a black and white photocopy.
pw.Widget _band(Translations tr, RotaEntry entry, RotaBand band) {
  final layout = entry.layout;
  // The department's place in its type's catalogue, not the band's place on
  // the page: pruning a whole department must not recolour the ones after it.
  final order = departmentOrderOf(layout.programTypeId, band.departmentKey);
  final color =
      Rota.bandColors[(order < 0 ? layout.bands.indexOf(band) : order) %
          Rota.bandColors.length];
  final department = departmentOf(layout.programTypeId, band.departmentKey);
  // Wrapped in a Container on purpose: MultiPage splits a bare Column between
  // faces, which left the coloured bar alone at the foot of one face with its
  // table overleaf. A Container is not splittable, so the whole band moves.
  return pw.Container(
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: Rota.bandGapTop),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Container(
              color: color,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: Rota.bandPadH,
                vertical: Rota.bandPadV,
              ),
              child: pw.Text(
                // A department the code no longer names still prints, under its
                // stored key: a post must not vanish because its group did.
                (department?.label(tr) ?? band.departmentKey).toUpperCase(),
                style: pw.TextStyle(
                  fontSize: Rota.label,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: Rota.labelTracking,
                  color: S140.white,
                ),
              ),
            ),
            pw.Expanded(child: pw.Container(height: 1, color: Rota.rowRule)),
          ],
        ),
        pw.SizedBox(height: Rota.bandGapBottom),
        pw.Table(
          columnWidths: {
            0: const pw.FixedColumnWidth(Rota.dayWidth),
            for (var i = 0; i < band.columns.length; i++)
              i + 1: const pw.FlexColumnWidth(),
          },
          children: [
            _headingRow(tr, layout, band),
            for (final meeting in layout.meetings)
              _meetingRow(tr, entry, band, meeting),
          ],
        ),
      ],
    ),
  );
}

/// What the back of the sheet says it is. The full header is printed once,
/// on the front; a face without this would be a page of names with nothing
/// saying which month they belong to.
pw.Widget _continuedHeader(Translations tr, String period) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 6),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        tr.rota.title,
        style: pw.TextStyle(
          fontSize: Rota.label,
          letterSpacing: Rota.labelTracking,
          color: S140.labelColor,
        ),
      ),
      pw.Text(
        period,
        style: pw.TextStyle(
          fontSize: Rota.label,
          fontWeight: pw.FontWeight.bold,
          letterSpacing: Rota.labelTracking,
          color: S140.labelColor,
        ),
      ),
    ],
  ),
);

pw.TableRow _headingRow(Translations tr, RotaLayout layout, RotaBand band) =>
    pw.TableRow(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(
            width: Rota.ruleWidth,
            color: PdfColors.grey400,
          ),
        ),
      ),
      children: [
        _headingCell(tr.rota.dayColumn),
        for (final column in band.columns)
          _headingCell(_columnLabel(tr, layout.programTypeId, column)),
      ],
    );

pw.Widget _headingCell(String text) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(
    vertical: Rota.cellPadV,
    horizontal: Rota.cellPadH,
  ),
  child: pw.Text(
    text.toUpperCase(),
    style: pw.TextStyle(
      fontSize: Rota.label,
      fontWeight: pw.FontWeight.bold,
      letterSpacing: Rota.labelTracking,
      color: S140.labelColor,
    ),
  ),
);

pw.TableRow _meetingRow(
  Translations tr,
  RotaEntry entry,
  RotaBand band,
  RotaMeeting meeting,
) => pw.TableRow(
  decoration: pw.BoxDecoration(
    border: pw.Border(
      bottom: pw.BorderSide(width: Rota.ruleWidth, color: Rota.rowRule),
    ),
  ),
  children: [
    _headingCell('${_dayLabel(tr, meeting.date)} ${meeting.date.day}'),
    for (final column in band.columns) _cell(tr, entry, column, meeting),
  ],
);

/// One cell: the names stacked, or the dash when the post is not filled at
/// this meeting. A blank cell means nobody is assigned yet — the two are
/// different facts and a sheet that spells only one of them makes the reader
/// guess.
pw.Widget _cell(
  Translations tr,
  RotaEntry entry,
  RotaColumn column,
  RotaMeeting meeting,
) {
  final padding = const pw.EdgeInsets.symmetric(
    vertical: Rota.cellPadV,
    horizontal: Rota.cellPadH,
  );
  if (!column.appliesTo.covers(meeting.kind)) {
    return pw.Padding(
      padding: padding,
      child: pw.Text(
        tr.rota.notApplicable,
        style: pw.TextStyle(fontSize: Rota.name, color: S140.labelColor),
      ),
    );
  }
  final names = [
    for (final name in entry.assignments.at(
      rotaSlotKey(meeting.key, column.positionKey),
      column.capacityMax,
    ))
      if (name.isNotEmpty) name,
  ];
  return pw.Padding(
    padding: padding,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (names.isEmpty)
          pw.Text('', style: const pw.TextStyle(fontSize: Rota.name))
        else
          for (var i = 0; i < names.length; i++) ...[
            if (i > 0) pw.SizedBox(height: Rota.nameGap),
            pw.Text(names[i], style: const pw.TextStyle(fontSize: Rota.name)),
          ],
      ],
    ),
  );
}

pw.Widget _legend(Translations tr) => pw.Text(
  tr.rota.legend,
  style: pw.TextStyle(fontSize: Rota.label, color: S140.labelColor),
);

String _columnLabel(Translations tr, String programTypeId, RotaColumn column) =>
    column.name ??
    seedOf(programTypeId, column.positionKey)?.label(tr) ??
    column.positionKey;

String _dayLabel(Translations tr, DateTime date) => switch (date.weekday) {
  DateTime.monday => tr.rota.dayMonday,
  DateTime.tuesday => tr.rota.dayTuesday,
  DateTime.wednesday => tr.rota.dayWednesday,
  DateTime.thursday => tr.rota.dayThursday,
  DateTime.friday => tr.rota.dayFriday,
  DateTime.saturday => tr.rota.daySaturday,
  _ => tr.rota.daySunday,
};
