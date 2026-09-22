import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/program_type.dart';
import '../domain/program_types.dart';
import '../models/position.dart';
import 'dashboard_provider.dart';

/// The catalogue of one congregation and program type, reactive.
final catalogueProvider =
    StreamProvider.family<
      List<Position>,
      ({String congregationId, String type})
    >(
      (ref, key) => ref
          .watch(positionsRepositoryProvider)
          .watchByType(key.congregationId, key.type),
    );

/// A catalogue split into its departments, in the order the posts come back.
///
/// Nineteen posts in one list is about five times what a reader holds at
/// once, so the screen never renders the flat list — it renders these.
typedef CatalogueDepartment = ({
  String key,
  PositionDepartment? seed,
  List<Position> posts,
});

List<CatalogueDepartment> byDepartment(
  List<Position> posts,
  ProgramTypeDefinition? definition,
) {
  final seeds = {
    for (final s in definition?.catalogSeed ?? const <PositionSeed>[])
      s.department.key: s.department,
  };
  final order = <String>[];
  final grouped = <String, List<Position>>{};
  for (final p in posts) {
    if (!grouped.containsKey(p.department)) order.add(p.department);
    grouped.putIfAbsent(p.department, () => []).add(p);
  }
  return [
    for (final key in order)
      // A department whose seed is gone still renders, keyed by its stored
      // string: a post must never vanish because the code that named its
      // group did. The screen falls back to that key as the heading.
      (key: key, seed: seeds[key], posts: grouped[key]!),
  ];
}

/// The seed a stored post came from, or null once the code no longer has one.
/// It is what resolves the label of a post the congregation never renamed.
PositionSeed? seedFor(Position p) {
  final definition = programTypes.resolve(p.programTypeId);
  if (definition == null) return null;
  for (final s in definition.catalogSeed) {
    if (s.key == p.key) return s;
  }
  return null;
}
