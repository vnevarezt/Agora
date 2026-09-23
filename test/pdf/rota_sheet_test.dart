// The monthly rota sheet, byte for byte, at the density a real month reaches.
//
// Same net as `sheet_regression_test.dart` and for the same reason: the only
// other thing that can see this sheet move is a person looking at it. The
// `/ID` pair in the xref trailer is blanked so two builds of identical input
// are byte-identical, and a failure is a PDF you can open.
//
// Regenerating a reference is a claim that the sheet was MEANT to change:
//
//     UPDATE_PDF_FIXTURES=1 fvm flutter test test/pdf/rota_sheet_test.dart

import 'dart:io';
import 'dart:typed_data';

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/meeting_calendar.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/congregation_settings.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_row.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/models/week_type.dart';
import 'package:agora/pdf/rota_document.dart';
import 'package:flutter_test/flutter_test.dart';

import 'rota_fixture.dart';

const _congregation = 'CONSTITUCIÓN J.A CASTRO';
const _fixtureDir = 'test/pdf/fixtures';
const _type = AttendantsAvType();

/// Friday midweek, Sunday weekend: August 2026 is four and five.
const _settings = CongregationSettings(midweekDay: 4, weekendDay: 6);

Position _post(PositionSeed seed, {bool active = true}) => Position(
  id: 'pos-${seed.key}',
  congregationId: 'c1',
  programTypeId: ProgramTypeIds.attendantsAv,
  key: seed.key,
  department: seed.department.key,
  sortIndex: seed.sortIndex,
  minPerMeeting: seed.minPerMeeting,
  maxPerMeeting: seed.maxPerMeeting,
  appliesTo: seed.appliesTo,
  targetKind: seed.target,
  rotation: seed.rotation,
  active: active,
  createdAt: DateTime.utc(2026, 7, 1),
  updatedAt: DateTime.utc(2026, 7, 1),
);

RotaLayout _august({Set<String> pruned = const {}}) =>
    _type.buildLayout(
          ProgramContext(
            programId: 'pg1',
            anchorDate: '2026-08-01',
            weekType: WeekType.normal,
            content: null,
            startMinutes: 19 * 60 + 30,
            durationMinutes: 105,
            auxRoom: false,
            meetings: meetingsBetween(
              DateTime.utc(2026, 8, 1),
              DateTime.utc(2026, 8, 31),
              _settings,
            ),
            positions: [
              for (final seed in _type.catalogSeed)
                _post(seed, active: !pruned.contains(seed.key)),
            ],
          ),
        )
        as RotaLayout;

/// The computed month: 116 names across nine meetings.
Assignments _names() => Assignments(rotaAugust2026, const {});

/// pdf 3.13.0 seeds `/ID[<a><b>]` per save and offers no way to fix it, so
/// two builds of identical input differ in exactly those two hex strings.
/// Blanking them is what lets the reference be the bytes themselves.
Uint8List _stable(Uint8List pdf) {
  final text = String.fromCharCodes(pdf);
  final start = text.lastIndexOf('/ID[');
  if (start < 0) return pdf;
  final end = text.indexOf(']', start);
  if (end < 0) return pdf;
  final blanked = [...pdf];
  for (var i = start + 4; i < end; i++) {
    blanked[i] = 0x30; // '0'
  }
  return Uint8List.fromList(blanked);
}

Future<void> _expectSheet(String name, Uint8List pdf) async {
  final file = File('$_fixtureDir/$name.pdf');
  final bytes = _stable(pdf);
  if (Platform.environment['UPDATE_PDF_FIXTURES'] == '1') {
    await file.writeAsBytes(bytes, flush: true);
    return;
  }
  expect(
    file.existsSync(),
    isTrue,
    reason:
        'missing reference $name.pdf — regenerate with '
        'UPDATE_PDF_FIXTURES=1',
  );
  expect(
    bytes,
    await file.readAsBytes(),
    reason: '$name moved. Open both PDFs and decide whether it was meant to.',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Uint8List> sheet({
    AppLocale locale = AppLocale.es,
    RotaLayout? layout,
    Assignments? assignments,
    int revision = 1,
  }) => buildRotaPdf(
    locale: locale,
    congregation: _congregation,
    period: 'AGOSTO 2026',
    schedule: 'viernes 19:30 · domingo 10:00',
    revision: revision,
    entry: (layout: layout ?? _august(), assignments: assignments ?? _names()),
  );

  test('a full month in Spanish', () async {
    await _expectSheet('rota_es_august', await sheet());
  });

  test('the same month in English', () async {
    await _expectSheet('rota_en_august', await sheet(locale: AppLocale.en));
  });

  test('a month nobody has assigned yet', () async {
    await _expectSheet(
      'rota_es_empty',
      await sheet(assignments: Assignments.empty),
    );
  });

  test('a pruned department loses its band', () async {
    await _expectSheet(
      'rota_es_pruned',
      await sheet(
        layout: _august(
          pruned: {
            positionWeekendChairman,
            positionOpeningPrayer,
            positionPublicTalkSpeaker,
            positionWatchtowerConductor,
            positionWatchtowerReader,
            positionClosingPrayer,
          },
        ),
      ),
    );
  });

  test('two builds of the same month are the same bytes', () async {
    expect(_stable(await sheet()), _stable(await sheet()));
  });
}
