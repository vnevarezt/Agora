import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/group.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/state/people_provider.dart';
import 'package:agora/ui/participants/participants_view.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';

// Probamos solo la UI de ParticipantsView, sobreescribiendo el provider
// síncrono con una lista fija (sin BD) para que sea determinista y rápido.

Person _h(String id, String nombre, {String? groupId}) {
  final t = DateTime.utc(2026, 6, 1);
  return Person(
    id: id,
    congregationId: 'cong-test',
    firstName: '',
    lastName: '',
    displayName: nombre,
    gender: Gender.male,
    privilege: Role.publisher,
    qualifications: const [],
    originCongregation: '',
    active: true,
    notes: '',
    createdAt: t,
    updatedAt: t,
    groupId: groupId,
  );
}

Future<void> _pump(
  WidgetTester tester,
  List<Person> lista, {
  List<Group> groups = const [],
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  // TranslationProvider igual que en main.dart: slang_flutter lo exige en el
  // árbol para resolver context.t.
  await tester.pumpWidget(
    TranslationProvider(
      child: ProviderScope(
        overrides: [
          peopleProvider.overrideWithValue(lista),
          peopleLoadingProvider.overrideWithValue(false),
          groupsProvider.overrideWithValue(groups),
        ],
        child: MaterialApp(
          theme: buildAppTheme(pizarra.light, Brightness.light),
          home: const Scaffold(body: SafeArea(child: ParticipantsView())),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('renderiza tarjetas y la búsqueda filtra sin acentos', (
    tester,
  ) async {
    await _pump(tester, [_h('a', 'Raúl Espinoza'), _h('b', 'Saúl Bravo')]);

    expect(find.text('Raúl Espinoza'), findsOneWidget);
    expect(find.text('Saúl Bravo'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Buscar participante…'),
      'raul',
    );
    await tester.pump();

    expect(find.text('Raúl Espinoza'), findsOneWidget);
    expect(find.text('Saúl Bravo'), findsNothing);
  });

  testWidgets('estado vacío y abre el modal de alta', (tester) async {
    await _pump(tester, const []);

    expect(find.textContaining('Aún no hay participantes'), findsOneWidget);

    await tester.tap(find.text('Añadir participante'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('El privilegio define qué partes se le pueden asignar.'),
      findsOneWidget,
    );
  });

  testWidgets('el filtro de grupo deja solo a los del grupo', (tester) async {
    final grupo = Group(
      id: 'g1',
      congregationId: 'cong-test',
      name: 'Grupo 1',
      sortIndex: 0,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    await _pump(
      tester,
      [
        _h('a', 'Hugo I.', groupId: 'g1'),
        _h('b', 'Ana L.'),
        _h('c', 'Bruno C.'),
      ],
      groups: [grupo],
    );

    expect(find.text('Hugo I.'), findsOneWidget);
    expect(find.text('Ana L.'), findsOneWidget);
    expect(find.text('Bruno C.'), findsOneWidget);

    await tester.tap(find.text('Grupo 1'));
    await tester.pump();

    expect(find.text('Hugo I.'), findsOneWidget);
    expect(find.text('Ana L.'), findsNothing);
    expect(find.text('Bruno C.'), findsNothing);
  });
}
