// Seeding the catalogue is idempotent or it is a bug: a congregation that
// pruned a post away must not get it back on the next open, and creating a
// second project is exactly when that would happen.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/data/repos/positions_repository.dart';
import 'package:agora/domain/mwb_s140_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/state/dashboard_provider.dart';
import 'package:agora/state/db_provider.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late PositionsRepository repo;
  late String congregationId;

  final definition = programTypes.resolve(ProgramTypeIds.mwbS140)!;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
    congregationId = await container
        .read(congregationsRepositoryProvider)
        .ensureDefault();
    repo = container.read(positionsRepositoryProvider);
  });

  Future<void> newProject(String name) => container
      .read(projectsRepositoryProvider)
      .create(
        name: name,
        congregationId: congregationId,
        weeks: [(start: '2026-08-03', label: '3-9 DE AGOSTO')],
      );

  test('creating a project seeds the catalogue for its type', () async {
    expect(await repo.byType(congregationId, definition.id), isEmpty);

    await newProject('Agosto');

    final catalogue = await repo.byType(congregationId, definition.id);
    expect(
      catalogue.map((p) => p.key).toSet(),
      definition.catalogSeed.map((s) => s.key).toSet(),
    );
    // Seeded, not renamed: the label still follows the interface language.
    expect(catalogue.every((p) => p.name == null), isTrue);
    expect(catalogue.every((p) => p.active), isTrue);
  });

  test('a second project does not seed a second catalogue', () async {
    await newProject('Agosto');
    final first = await repo.byType(congregationId, definition.id);

    await newProject('Septiembre');

    final second = await repo.byType(congregationId, definition.id);
    expect(second.map((p) => p.id).toList(), first.map((p) => p.id).toList());
  });

  test('pruning survives the next project', () async {
    await newProject('Agosto');
    final speaker = (await repo.byType(
      congregationId,
      definition.id,
    )).firstWhere((p) => p.key == positionSpeaker);
    await repo.setActive(speaker, false);

    await newProject('Septiembre');

    final after = (await repo.byType(
      congregationId,
      definition.id,
    )).firstWhere((p) => p.key == positionSpeaker);
    expect(after.id, speaker.id);
    expect(after.active, isFalse);
  });

  // Pruning is `active = false`, but sync can still hand us a tombstone. A
  // re-seed that only looked at alive rows would insert a fresh post beside
  // the tombstone and undo the deletion.
  test('a tombstoned post is not resurrected by a re-seed', () async {
    await newProject('Agosto');
    final prayer = (await repo.byType(
      congregationId,
      definition.id,
    )).firstWhere((p) => p.key == positionPrayer);
    await repo.save(prayer.copyWith(deletedAt: DateTime.now().toUtc()));

    expect(await repo.seed(congregationId, definition), 0);

    final alive = await repo.byType(congregationId, definition.id);
    expect(alive.where((p) => p.key == positionPrayer), isEmpty);
  });

  test('a rename is the congregation\'s and a re-seed leaves it', () async {
    await newProject('Agosto');
    final chairman = (await repo.byType(
      congregationId,
      definition.id,
    )).firstWhere((p) => p.key == positionChairman);
    await repo.save(chairman.copyWith(name: 'Quien preside'));

    expect(await repo.seed(congregationId, definition), 0);

    final after = (await repo.byType(
      congregationId,
      definition.id,
    )).firstWhere((p) => p.key == positionChairman);
    expect(after.name, 'Quien preside');
    // And the seed's label is what an untouched post still resolves to.
    final t = AppLocale.es.buildSync();
    final untouched = (await repo.byType(
      congregationId,
      definition.id,
    )).firstWhere((p) => p.key == positionPrayer);
    expect(
      untouched.label(
        definition.catalogSeed.firstWhere((s) => s.key == positionPrayer),
        t,
      ),
      t.positions.prayer,
    );
  });

  test('the catalogue comes back in seed order', () async {
    await newProject('Agosto');

    final keys = (await repo.byType(
      congregationId,
      definition.id,
    )).map((p) => p.key).toList();
    expect(keys, definition.catalogSeed.map((s) => s.key).toList());
  });

  test('a reorder writes every moved post and leaves the rest', () async {
    await newProject('Agosto');
    final original = await repo.byType(congregationId, definition.id);

    await repo.reorder(original.reversed.toList());

    final reordered = await repo.byType(congregationId, definition.id);
    expect(
      reordered.map((p) => p.key).toList(),
      original.reversed.map((p) => p.key).toList(),
    );
  });
}
