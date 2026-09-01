import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';
import 'package:agora/ui/picker/person_picker_panel.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';

Person _p(String name, {bool active = true, String? groupId}) {
  final t = DateTime.utc(2026, 6, 1);
  return Person(
    id: name,
    congregationId: 'c',
    firstName: '',
    lastName: '',
    displayName: name,
    gender: Gender.male,
    privilege: Role.publisher,
    qualifications: const [],
    originCongregation: '',
    active: active,
    notes: '',
    createdAt: t,
    updatedAt: t,
    groupId: groupId,
  );
}

Future<void> _pump(
  WidgetTester tester,
  List<Person> people, {
  double maxHeight = 1200,
  List<Group> groups = const [],
}) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    TranslationProvider(
      child: ProviderScope(
        overrides: [
          peopleProvider.overrideWithValue(people),
          groupsProvider.overrideWithValue(groups),
        ],
        child: MaterialApp(
          theme: buildAppTheme(pizarra.light, Brightness.light),
          home: Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: maxHeight,
                  maxWidth: 320,
                ),
                child: const PersonPickerPanel(
                  roleLabel: 'Lector',
                  current: '',
                  maxLength: 40,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Lays out one row at [scale] and returns (actual height, prediction).
Future<(double, double)> _measureRow(
  WidgetTester tester,
  String name,
  String? tag,
  double scale,
) async {
  late double predicted;
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        theme: buildAppTheme(pizarra.light, Brightness.light),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: Builder(
                  builder: (context) {
                    predicted = personPickerRowHeight(context);
                    return PersonPickerRow(name: name, tag: tag, onTap: () {});
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return (tester.getSize(find.byType(PersonPickerRow)).height, predicted);
}

void main() {
  // The picker virtualises with a fixed extent from personPickerRowHeight(),
  // which is only safe while every row really lays out at that height. A row
  // shorter than its extent leaves a gap; taller, it clips.
  group('personPickerRowHeight predicts the real row height', () {
    final variants = <String, (String, String?)>{
      'short name': ('Ana', null),
      'long name': ('A Considerably Longer Participant Name Here', null),
      'with privilege tag': ('Luis', 'Anciano'),
    };

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('at text scale $scale', (tester) async {
        final heights = <double>{};
        for (final v in variants.values) {
          final (actual, predicted) = await _measureRow(
            tester,
            v.$1,
            v.$2,
            scale,
          );
          heights.add(actual);
          expect(
            predicted,
            greaterThanOrEqualTo(actual),
            reason: 'a shorter extent clips the row',
          );
          expect(
            predicted - actual,
            lessThan(6),
            reason: 'prediction drifted too far above the real height',
          );
        }
        expect(
          heights,
          hasLength(1),
          reason: 'row height varies with content: $heights',
        );
      });
    }
  });

  testWidgets('lists the active people, sorted, without the inactive ones', (
    tester,
  ) async {
    await _pump(tester, [
      _p('Zacarías'),
      _p('Ana'),
      _p('Bruno', active: false),
    ]);

    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Zacarías'), findsOneWidget);
    expect(find.text('Bruno'), findsNothing);
  });

  testWidgets('search ignores accents and case', (tester) async {
    await _pump(tester, [_p('Raúl Espinoza'), _p('Saúl Bravo')]);

    await tester.enterText(find.byType(TextField), 'RAUL');
    await tester.pump();

    expect(find.text('Raúl Espinoza'), findsOneWidget);
    expect(find.text('Saúl Bravo'), findsNothing);
  });

  testWidgets('a non-matching search leaves no rows', (tester) async {
    await _pump(tester, [_p('Raúl Espinoza')]);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();

    expect(find.text('Raúl Espinoza'), findsNothing);
  });

  testWidgets('the panel still shrinks to a short list', (tester) async {
    await _pump(tester, [_p('Ana'), _p('Bruno')], maxHeight: 600);

    // Sizing to content is what shrinkWrap buys; virtualising must not cost it.
    expect(
      tester.getSize(find.byType(PersonPickerPanel)).height,
      lessThan(400),
    );
  });

  final grupo1 = Group(
    id: 'g1',
    congregationId: 'c1',
    name: 'Grupo 1',
    sortIndex: 0,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  testWidgets('the list is sectioned by field service group', (tester) async {
    await _pump(
      tester,
      [_p('Fabián G.', groupId: 'g1'), _p('Ana L.')],
      groups: [grupo1],
    );

    // A group's name is data, not chrome: it renders as typed, unlike
    // "RECIENTES" above it.
    expect(find.text('Grupo 1'), findsOneWidget);
    expect(find.text('Sin grupo'), findsOneWidget);
    expect(find.text('Fabián G.'), findsOneWidget);
    expect(find.text('Ana L.'), findsOneWidget);
  });

  testWidgets('a group heading announces itself as a heading', (tester) async {
    final handle = tester.ensureSemantics();

    await _pump(tester, [_p('Fabián G.', groupId: 'g1')], groups: [grupo1]);

    expect(
      tester.getSemantics(find.text('Grupo 1')),
      isSemantics(label: 'Grupo 1', isHeader: true),
    );

    handle.dispose();
  });

  testWidgets('a search that empties a group drops its heading', (
    tester,
  ) async {
    await _pump(
      tester,
      [_p('Fabián G.', groupId: 'g1'), _p('Ana L.')],
      groups: [grupo1],
    );

    await tester.enterText(find.byType(TextField), 'ana');
    await tester.pump();

    expect(find.text('Grupo 1'), findsNothing);
    expect(find.text('Fabián G.'), findsNothing);
    expect(find.text('Sin grupo'), findsOneWidget);
    expect(find.text('Ana L.'), findsOneWidget);
  });

  testWidgets(
    'a dangling groupId does not make its person disappear from the picker',
    (tester) async {
      // g1 is not in `groups`: the same gap group_modals.dart works around —
      // a pulled tombstone can clear the group row before the person that
      // points at it. The person must still show up somewhere, not vanish.
      await _pump(tester, [_p('Fabián G.', groupId: 'g1')]);

      expect(find.text('Sin grupo'), findsOneWidget);
      expect(find.text('Fabián G.'), findsOneWidget);
    },
  );
}
