import 'package:flutter_test/flutter_test.dart';

import 'package:agora/models/program_row.dart';
import 'package:agora/state/assignment_ops.dart';
import 'package:agora/state/program_form.dart';

void main() {
  group('listWithName', () {
    test('rellena hasta el nº de slots y coloca el nombre en su posición', () {
      expect(listWithName(null, 2, 0, 'Ana'), ['Ana', '']);
      expect(listWithName(null, 2, 1, 'Luis'), ['', 'Luis']);
    });

    test('conserva los demás valores existentes', () {
      expect(listWithName(['Ana', 'Luis'], 2, 1, 'Eva'), ['Ana', 'Eva']);
    });

    test('limpiar = escribir cadena vacía', () {
      expect(listWithName(['Ana', 'Luis'], 2, 0, ''), ['', 'Luis']);
    });
  });

  group('SlotRef', () {
    const fila = ProgramRow(
      id: 'se1',
      time: '18:31',
      kind: RowKind.part,
      title: 'Demostración',
      slots: 2,
    );

    test('claves estables para principal y auxiliar', () {
      expect(const ChairmanSlot().key, 'chairman');
      expect(const RowSlot(fila, 0).key, 'se1:0');
      expect(const RowSlot(fila, 1, aux: true).key, 'se1:aux:1');
    });

    test('every index and both halls of a row are stored under the row', () {
      expect(const ChairmanSlot().slotKey, 'chairman');
      expect(const RowSlot(fila, 0).slotKey, 'se1');
      expect(const RowSlot(fila, 1, aux: true).slotKey, 'se1');
    });

    test('igualdad por clave (instancias recreadas en cada build)', () {
      expect(const RowSlot(fila, 0), const RowSlot(fila, 0));
      expect(
        const RowSlot(fila, 0) == const RowSlot(fila, 0, aux: true),
        isFalse,
      );
    });
  });

  group('slotName / filledNames', () {
    const fila = ProgramRow(
      id: 'te0',
      time: '18:06',
      kind: RowKind.part,
      title: 'Discurso',
      slots: 1,
    );

    test('lee del mapa correcto y tolera listas cortas', () {
      final f = FormModel.initial.copyWith(
        chairman: 'Andrés',
        main: {
          'te0': ['Daniel'],
        },
      );
      expect(slotName(f, const ChairmanSlot()), 'Andrés');
      expect(slotName(f, const RowSlot(fila, 0)), 'Daniel');
      expect(slotName(f, const RowSlot(fila, 0, aux: true)), '');
    });

    test('cuenta solo entradas no vacías dentro del nº de slots', () {
      expect(filledNames(null, 2), 0);
      expect(filledNames(['Ana', ''], 2), 1);
      expect(filledNames(['Ana', 'Luis'], 2), 2);
      expect(filledNames(['  '], 1), 0);
    });
  });
}
