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

/// Every catalogue the congregation has, across program types.
///
/// Which types a congregation runs is data, not a second flag beside it: a
/// type it has never used has no rows, and one it started using has them from
/// the moment its first program was created.
final congregationCatalogueProvider =
    StreamProvider.family<List<Position>, String>(
      (ref, congregationId) =>
          ref.watch(positionsRepositoryProvider).watchAll(congregationId),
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

/// One department of one program type, which is one section of the settings
/// card. Two types can name a department the same thing, so the section is
/// keyed by the pair and never by the department alone.
typedef CatalogueSection = ({
  String programTypeId,
  String key,
  PositionDepartment? seed,
  List<Position> posts,
});

/// Every department of every type the congregation runs, in the order the
/// registry declares the types and the catalogue orders the posts.
///
/// A type the registry no longer knows still gets its sections: its posts are
/// the congregation's data, and a program printed against them still has to
/// resolve.
List<CatalogueSection> catalogueSections(List<Position> posts) {
  final order = <String>[];
  final byType = <String, List<Position>>{};
  for (final p in posts) {
    if (!byType.containsKey(p.programTypeId)) order.add(p.programTypeId);
    byType.putIfAbsent(p.programTypeId, () => []).add(p);
  }
  // Ranked rather than compared: an unknown type sorts after every known one
  // and two unknowns keep the order their rows arrived in, which a comparator
  // returning 0 would leave to `List.sort` — and that sort is not stable.
  final known = [for (final d in programTypes.all) d.id];
  final rank = {
    for (var i = 0; i < order.length; i++)
      order[i]: known.contains(order[i])
          ? known.indexOf(order[i])
          : known.length + i,
  };
  order.sort((a, b) => rank[a]!.compareTo(rank[b]!));
  return [
    for (final typeId in order)
      for (final department in byDepartment(
        byType[typeId]!,
        programTypes.resolve(typeId),
      ))
        (
          programTypeId: typeId,
          key: department.key,
          seed: department.seed,
          posts: department.posts,
        ),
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
