// Seeding the catalogue is idempotent or it is a bug: a congregation that
// pruned a post away must not get it back on the next open, and creating a
// second project is exactly when that would happen.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/data/repos/positions_repository.dart';
import 'package:agora/domain/attendants_av_type.dart';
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

  group('a congregation that runs two programs', () {
    final rota = programTypes.resolve(ProgramTypeIds.attendantsAv)!;

    test('a project of weeks alone does not seed the rota', () async {
      await newProject('Agosto');

      // Which programs a congregation runs is said by the programs it makes.
      // Seeding every registered type would put sixteen posts nobody asked
      // for into the settings of a congregation that only prints the S-140.
      expect(await repo.byType(congregationId, rota.id), isEmpty);
      expect(await repo.byType(congregationId, definition.id), isNotEmpty);
    });

    test('enabling the second type leaves the first catalogue alone', () async {
      await newProject('Agosto');
      final speaker = (await repo.byType(
        congregationId,
        definition.id,
      )).firstWhere((p) => p.key == positionSpeaker);
      await repo.setActive(speaker, false);
      final before = await repo.byType(congregationId, definition.id);

      expect(await repo.seed(congregationId, rota), rota.catalogSeed.length);

      final after = await repo.byType(congregationId, definition.id);
      expect(after.map((p) => p.id).toList(), before.map((p) => p.id).toList());
      // Including the pruning, which is the answer a congregation gave.
      expect(after.firstWhere((p) => p.key == positionSpeaker).active, isFalse);
    });

    test('seeding the second type twice adds nothing', () async {
      await newProject('Agosto');
      await repo.seed(congregationId, rota);

      expect(await repo.seed(congregationId, rota), 0);
      expect(
        await repo.byType(congregationId, rota.id),
        hasLength(rota.catalogSeed.length),
      );
    });

    test(
      'watchAll hands back both catalogues, each in its own order',
      () async {
        await newProject('Agosto');
        await repo.seed(congregationId, rota);

        final all = await repo.watchAll(congregationId).first;

        expect(all, hasLength(definition.catalogSeed.length + 16));
        final mwbKeys = [
          for (final p in all)
            if (p.programTypeId == definition.id) p.key,
        ];
        final rotaKeys = [
          for (final p in all)
            if (p.programTypeId == rota.id) p.key,
        ];
        expect(mwbKeys, definition.catalogSeed.map((s) => s.key).toList());
        expect(rotaKeys, rota.catalogSeed.map((s) => s.key).toList());
      },
    );

    test('a post of one type is not a post of the other', () async {
      await newProject('Agosto');
      await repo.seed(congregationId, rota);

      final entrance = (await repo.byType(
        congregationId,
        rota.id,
      )).firstWhere((p) => p.key == positionEntranceAttendant);
      await repo.setActive(entrance, false);

      // The catalogue is keyed by (congregation, type, key): pruning in one
      // must not reach into the other, and neither must a re-seed.
      expect(await repo.seed(congregationId, definition), 0);
      expect(
        (await repo.byType(
          congregationId,
          definition.id,
        )).every((p) => p.active),
        isTrue,
      );
    });
  });
}
