// The printed sheet, byte for byte.
//
// Nothing else in the suite can see the sheet move: test/pdf_test.dart asserts
// the file starts with %PDF and is over a kilobyte, which a sheet with every
// row missing also does. This is the net the program-type registry is refactored
// against — if the abstraction changes the output, it is the wrong abstraction.
//
// `pw.Document` writes exactly one non-deterministic run: the `/ID[<a><b>]`
// pair in the xref trailer, seeded per save and not configurable in pdf 3.13.0.
// Blank it and two builds of identical input are byte-identical, so the
// reference can be the bytes themselves — no pdfium, no rasterising, and a
// failure you can open in a viewer.
//
// Regenerating a reference is a claim that the sheet was MEANT to change, the
// same claim `--update-goldens` makes about an image. It is deliberately not
// automatic:
//
//     UPDATE_PDF_FIXTURES=1 fvm flutter test test/pdf/sheet_regression_test.dart

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:agora/domain/schedule_rules.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/week.dart';
import 'package:agora/pdf/program_document.dart';
import 'package:flutter_test/flutter_test.dart';

const _congregation = 'CONSTITUCIÓN J.A CASTRO';
const _fixtureDir = 'test/pdf/fixtures';

/// A full workbook week: both songs, a talk and a demonstration in the
/// ministry section, and a Congregation Bible Study to close — so every role
/// the renderer knows how to print appears on the sheet.
Week _week({required String date, required String weekStart}) => Week(
  date: date,
  weekStart: weekStart,
  reading: 'JEREMÍAS 26-28',
  openingSong: '77',
  middleSong: '16',
  closingSong: '71',
  parts: const [
    Part(
      section: Section.treasures,
      number: 1,
      title: 'No se deje engañar por los que hablan mal de Jehová',
      minutes: 10,
    ),
    Part(
      section: Section.treasures,
      number: 2,
      title: 'Busquemos perlas escondidas',
      minutes: 10,
    ),
    Part(
      section: Section.treasures,
      number: 3,
      title: 'Lectura de la Biblia',
      minutes: 4,
    ),
    Part(
      section: Section.ministry,
      number: 4,
      title: 'Empiece conversaciones',
      minutes: 3,
    ),
    Part(
      section: Section.ministry,
      number: 5,
      title: 'Haga revisitas',
      minutes: 4,
    ),
    Part(
      section: Section.ministry,
      number: 6,
      title: 'Explique sus creencias',
      minutes: 5,
      isTalk: true,
    ),
    Part(
      section: Section.christianLife,
      number: 7,
      title: 'Necesidades de la congregación',
      minutes: 15,
    ),
    Part(
      section: Section.christianLife,
      number: 8,
      title: 'Estudio bíblico de la congregación',
      minutes: 30,
    ),
  ],
);

/// Fills every slot the schedule declares, in row order, from a fixed pool.
/// A half-empty sheet would not exercise `nameLines` or the borrowed-column
/// path, and the names have to be stable or the bytes are not.
Assignments _fillSlots(ProgramSchedule schedule, {required bool auxRoom}) {
  const pool = [
    'Rafael G',
    'J.M Lugo',
    'Esteban R',
    'Carlos A',
    'Manuel V',
    'Héctor N',
    'Andrés P',
    'Luis F',
  ];
  final main = <String, List<String>>{};
  final auxiliary = <String, List<String>>{};
  var i = 0;
  String next() => pool[i++ % pool.length];
  for (final r in schedule.rows) {
    if (r.slots > 0) main[r.id] = [for (var k = 0; k < r.slots; k++) next()];
    if (auxRoom && r.auxSlots > 0) {
      auxiliary[r.id] = [for (var k = 0; k < r.auxSlots; k++) next()];
    }
  }
  return Assignments(main, auxiliary);
}

WeekEntry _entry(
  Week week, {
  bool circuitOverseer = false,
  bool auxRoom = false,
}) {
  final schedule = buildSchedule(
    week,
    18 * 60 + 30,
    105,
    circuitOverseer: circuitOverseer,
  );
  return (
    week: week,
    schedule: schedule,
    assignments: _fillSlots(schedule, auxRoom: auxRoom),
    chairman: 'Rafael G',
  );
}

final _idPattern = RegExp(r'/ID\s*\[\s*<[0-9A-Fa-f]*>\s*<[0-9A-Fa-f]*>\s*\]');
final _hexRun = RegExp(r'<[0-9A-Fa-f]*>');

/// Zeroes the hex inside every `/ID[<a><b>]`, preserving length so byte
/// offsets stay where the xref table says they are. [ids] is the number of
/// runs it found: zero means the normalizer stopped matching what the pdf
/// package writes, which would make the comparison pass for the wrong reason.
({Uint8List bytes, int ids}) _normalize(Uint8List raw) {
  // latin1 is a lossless byte<->char mapping, so the binary content streams
  // survive the round trip untouched.
  final text = latin1.decode(raw);
  final out = StringBuffer();
  var last = 0;
  var ids = 0;
  for (final m in _idPattern.allMatches(text)) {
    out.write(text.substring(last, m.start));
    out.write(
      text
          .substring(m.start, m.end)
          .replaceAllMapped(
            _hexRun,
            (h) => '<${'0' * (h.group(0)!.length - 2)}>',
          ),
    );
    last = m.end;
    ids++;
  }
  out.write(text.substring(last));
  return (bytes: latin1.encode(out.toString()), ids: ids);
}

/// Compares against the committed reference, or writes it when
/// UPDATE_PDF_FIXTURES is set.
Future<void> _expectSheet(
  String name,
  Future<Uint8List> Function() build,
) async {
  final raw = await build();
  final normalized = _normalize(raw);
  expect(
    normalized.ids,
    greaterThan(0),
    reason:
        'No /ID run found: the pdf package changed what it writes and the '
        'normalizer is no longer neutralising anything.',
  );

  final reference = File('$_fixtureDir/$name.pdf');
  if (Platform.environment['UPDATE_PDF_FIXTURES'] == '1') {
    reference.writeAsBytesSync(raw);
    return;
  }

  expect(
    reference.existsSync(),
    isTrue,
    reason:
        'Missing ${reference.path}. Generate it with '
        'UPDATE_PDF_FIXTURES=1 and LOOK at the sheet before committing it.',
  );
  final expected = _normalize(reference.readAsBytesSync());
  if (normalized.bytes.length == expected.bytes.length &&
      _sameBytes(normalized.bytes, expected.bytes)) {
    return;
  }

  final dump = File(
    '${Directory.systemTemp.createTempSync('agora_pdf').path}/$name.pdf',
  )..writeAsBytesSync(raw);
  fail(
    'The printed sheet moved for "$name".\n'
    '  reference: ${reference.absolute.path} (${expected.bytes.length} bytes)\n'
    '  produced:  ${dump.path} (${normalized.bytes.length} bytes)\n'
    '  first difference at byte ${_firstDiff(normalized.bytes, expected.bytes)}\n'
    'Open both. Do NOT regenerate the reference unless the change was intended.',
  );
}

bool _sameBytes(Uint8List a, Uint8List b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

int _firstDiff(Uint8List a, Uint8List b) {
  final n = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    if (a[i] != b[i]) return i;
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final week = _week(date: '3-9 DE AGOSTO', weekStart: '2026-08-03');
  final nextWeek = _week(date: '10-16 DE AGOSTO', weekStart: '2026-08-10');

  Future<Uint8List> single(
    AppLocale locale, {
    bool circuitOverseer = false,
    bool auxRoom = false,
  }) {
    final e = _entry(week, circuitOverseer: circuitOverseer, auxRoom: auxRoom);
    return buildProgramPdf(
      locale: locale,
      congregation: _congregation,
      week: e.week,
      schedule: e.schedule,
      assignments: e.assignments,
      chairman: e.chairman,
      auxRoom: auxRoom,
    );
  }

  group('the normalization the comparison rests on', () {
    test(
      'only the /ID pair moves between two builds of the same input',
      () async {
        final a = await single(AppLocale.es);
        final b = await single(AppLocale.es);

        expect(
          a.length,
          b.length,
          reason: 'a second difference would shift offsets',
        );
        expect(_normalize(a).bytes, _normalize(b).bytes);
      },
    );

    test('the /ID it blanks was not already zero', () async {
      final raw = latin1.decode(await single(AppLocale.es));
      final match = _idPattern.firstMatch(raw);
      expect(match, isNotNull);
      expect(
        RegExp(r'[1-9a-fA-F]').hasMatch(match!.group(0)!),
        isTrue,
        reason: 'the normalizer would be dead code if the ID were constant',
      );
    });
  });

  group('the printed sheet', () {
    test('a normal week, es', () async {
      await _expectSheet('sheet_es_normal', () => single(AppLocale.es));
    });

    // The same week in another locale: the part titles come from the workbook
    // and cannot move, so anything that differs here is a Translations-derived
    // label. A registry that resolved the locale later would move all of them.
    test('the same week, en', () async {
      await _expectSheet('sheet_en_normal', () => single(AppLocale.en));
    });

    // RowKind.circuitOverseerTalk changes the row count and the slot arity —
    // Assignments._fit exists because of this case.
    test('a circuit overseer visit', () async {
      await _expectSheet(
        'sheet_es_circuit_overseer',
        () => single(AppLocale.es, circuitOverseer: true),
      );
    });

    // auxSlots / auxEligible widen the columns.
    test('the auxiliary room on', () async {
      await _expectSheet(
        'sheet_es_aux_room',
        () => single(AppLocale.es, auxRoom: true),
      );
    });

    // A different layout path, and the one sheet_fit measures.
    test('two weeks, 2-up', () async {
      await _expectSheet(
        'sheet_es_two_up',
        () => buildProgramSheetPdf(
          locale: AppLocale.es,
          congregation: _congregation,
          entries: [_entry(week), _entry(nextWeek)],
          twoPerSheet: true,
        ),
      );
    });
  });
}
