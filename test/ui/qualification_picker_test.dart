// Which posts a person can hold. The field behind it, `Person.qualifications`,
// was declared, persisted and synced from the start with no writer anywhere —
// this picker is the first one, and phase 4's hard filter reads the column as
// one of three rules.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/domain/mwb_s140_type.dart';
import 'package:agora/domain/program_type.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/ui/participants/qualification_picker.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/widgets/filter_pill.dart';

void main() {
  const definition = MwbS140Type();
  final es = AppLocale.es.buildSync();

  PositionSeed seed(String key) =>
      definition.catalogSeed.firstWhere((s) => s.key == key);

  Position post(String key, {String? name, bool active = true}) => Position(
    id: key,
    congregationId: 'c1',
    programTypeId: ProgramTypeIds.mwbS140,
    key: key,
    name: name,
    department: seed(key).department.key,
    sortIndex: seed(key).sortIndex,
    active: active,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  Future<Set<String>?> pump(
    WidgetTester tester, {
    required List<Position> catalogue,
    Set<String> selected = const {},
    bool editable = true,
  }) async {
    Set<String>? written;
    await tester.pumpWidget(
      // TranslationProvider OUTSIDE the app, the way main.dart does it.
      TranslationProvider(
        child: MaterialApp(
          theme: buildAppTheme(pizarra.light, Brightness.light),
          home: Scaffold(
            body: QualificationPicker(
              catalogue: catalogue,
              seedFor: (p) => seed(p.key),
              selected: selected,
              onChanged: editable ? (next) => written = next : null,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return written;
  }

  testWidgets('every active post is offered, under its catalogue name', (
    tester,
  ) async {
    await pump(
      tester,
      catalogue: [post(positionChairman), post(positionPrayer)],
    );

    expect(find.text(seed(positionChairman).label(es)), findsOneWidget);
    expect(find.text(seed(positionPrayer).label(es)), findsOneWidget);
  });

  testWidgets('a renamed post is offered under the congregation\'s name', (
    tester,
  ) async {
    await pump(
      tester,
      catalogue: [post(positionChairman, name: 'Quien preside')],
    );

    expect(find.text('Quien preside'), findsOneWidget);
    expect(find.text(seed(positionChairman).label(es)), findsNothing);
  });

  // A post switched off is not one anybody can be assigned to, so offering it
  // would let a congregation tick a qualification that can never be used.
  testWidgets('a pruned post is not offered', (tester) async {
    await pump(
      tester,
      catalogue: [post(positionChairman), post(positionSpeaker, active: false)],
    );

    expect(find.text(seed(positionSpeaker).label(es)), findsNothing);
    expect(find.byType(FilterPill), findsOneWidget);
  });

  testWidgets('tapping an unticked post adds its key', (tester) async {
    Set<String>? written;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: buildAppTheme(pizarra.light, Brightness.light),
          home: Scaffold(
            body: QualificationPicker(
              catalogue: [post(positionChairman), post(positionPrayer)],
              seedFor: (p) => seed(p.key),
              selected: const {positionPrayer},
              onChanged: (next) => written = next,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(seed(positionChairman).label(es)));
    await tester.pump();

    expect(written, {positionChairman, positionPrayer});
  });

  testWidgets('tapping a ticked post removes its key', (tester) async {
    Set<String>? written;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: buildAppTheme(pizarra.light, Brightness.light),
          home: Scaffold(
            body: QualificationPicker(
              catalogue: [post(positionChairman), post(positionPrayer)],
              seedFor: (p) => seed(p.key),
              selected: const {positionChairman, positionPrayer},
              onChanged: (next) => written = next,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(seed(positionChairman).label(es)));
    await tester.pump();

    expect(written, {positionPrayer});
  });

  // A key for a post the congregation has since pruned stays on the person:
  // dropping it here would un-qualify somebody the moment a post was switched
  // off, and switching it back on would not bring them back.
  testWidgets('a key for a pruned post is kept, not dropped', (tester) async {
    Set<String>? written;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: buildAppTheme(pizarra.light, Brightness.light),
          home: Scaffold(
            body: QualificationPicker(
              catalogue: [
                post(positionChairman),
                post(positionSpeaker, active: false),
              ],
              seedFor: (p) => seed(p.key),
              selected: const {positionSpeaker},
              onChanged: (next) => written = next,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(seed(positionChairman).label(es)));
    await tester.pump();

    expect(written, {positionChairman, positionSpeaker});
  });

  testWidgets('an empty catalogue says so instead of showing nothing', (
    tester,
  ) async {
    await pump(tester, catalogue: const []);

    expect(find.text(es.positions.canHoldEmpty), findsOneWidget);
    expect(find.byType(FilterPill), findsNothing);
  });
}
