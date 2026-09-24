// The catalogue editor: the three things a congregation does to it — prune,
// rename and reorder — plus the read-only shape a member without the
// program-type capability gets.
//
// The writes go to a real database, because the point of the screen is that
// they stick. The card's stream is handed a snapshot instead of drift's live
// query: a live subscription open when `testWidgets` tears the database down
// deadlocks inside FakeAsync, and rendering a list is not what that stream is
// there to prove.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agora/data/db/app_database.dart';
import 'package:agora/data/repos/positions_repository.dart';
import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/domain/mwb_s140_type.dart';
import 'package:agora/domain/program_types.dart';
import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';
import 'package:agora/state/dashboard_provider.dart';
import 'package:agora/state/db_provider.dart';
import 'package:agora/state/positions_provider.dart';
import 'package:agora/ui/config/positions_card.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';
import 'package:agora/ui/widgets/app_switch.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late PositionsRepository repo;
  late String cid;

  final definition = programTypes.resolve(ProgramTypeIds.mwbS140)!;
  final es = AppLocale.es.buildSync();

  String seedLabel(String key) =>
      definition.catalogSeed.firstWhere((s) => s.key == key).label(es);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
    cid = await container.read(congregationsRepositoryProvider).ensureDefault();
    repo = container.read(positionsRepositoryProvider);
    await repo.seed(cid, definition);
  });

  // Every database call inside a testWidgets body goes through runAsync:
  // testWidgets runs in FakeAsync, where a real drift query's timers never
  // fire, so a bare `await` there hangs the test instead of failing it.
  Future<List<Position>> catalogue(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.byType(cid, definition.id)))!;

  Future<void> write(
    WidgetTester tester,
    Future<void> Function() action,
  ) async => tester.runAsync(action);

  Future<void> pump(
    WidgetTester tester, {
    bool editable = true,
    List<Position>? posts,
  }) async {
    // Tall enough for the whole catalogue: on the default 800x600 surface the
    // last rows sit below the fold, and a control off the fold cannot be
    // tapped even inside a scroll view.
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final snapshot = posts ?? await catalogue(tester);
    await tester.pumpWidget(
      // TranslationProvider OUTSIDE ProviderScope, the way main.dart does it:
      // slang_flutter needs it in the tree for context.t to resolve.
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            dbProvider.overrideWithValue(db),
            congregationCatalogueProvider.overrideWith(
              (ref, key) => Stream.value(snapshot),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(pizarra.light, Brightness.light),
            home: Scaffold(
              body: SingleChildScrollView(
                child: PositionsCard(
                  congregationId: cid,
                  editable: (_) => editable,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // Not pumpAndSettle: the card shows an AppSpinner while the stream has
    // not emitted, and a CircularProgressIndicator never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Finder rowOf(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(PositionRow));

  testWidgets('the catalogue is chunked by department', (tester) async {
    await pump(tester);

    // SectionHeader uppercases what it is given.
    expect(
      find.text(midweekMeetingDepartment.label(es).toUpperCase()),
      findsOneWidget,
    );
    for (final s in definition.catalogSeed) {
      expect(find.text(s.label(es)), findsOneWidget, reason: s.key);
    }
  });

  testWidgets('pruning a post deactivates it and never deletes', (
    tester,
  ) async {
    await pump(tester);
    final before = await catalogue(tester);
    final speaker = before.firstWhere((p) => p.key == positionSpeaker);

    await tester.tap(
      find.descendant(
        of: rowOf(seedLabel(positionSpeaker)),
        matching: find.byType(AppSwitch),
      ),
    );
    await tester.pump();

    final after = await catalogue(tester);
    // Still there, still the same row: a printed sheet references it.
    expect(after, hasLength(before.length));
    final pruned = after.firstWhere((p) => p.id == speaker.id);
    expect(pruned.active, isFalse);
    expect(pruned.deletedAt, isNull);
  });

  testWidgets('a renamed post shows its own name, not the seed\'s', (
    tester,
  ) async {
    final chairman = (await catalogue(
      tester,
    )).firstWhere((p) => p.key == positionChairman);
    await write(
      tester,
      () => repo.save(chairman.copyWith(name: 'Quien preside')),
    );
    await pump(tester);

    expect(find.text('Quien preside'), findsOneWidget);
    expect(find.text(seedLabel(positionChairman)), findsNothing);
  });

  testWidgets('clearing the name falls back to the translated seed', (
    tester,
  ) async {
    final chairman = (await catalogue(
      tester,
    )).firstWhere((p) => p.key == positionChairman);
    await write(
      tester,
      () => repo.save(chairman.copyWith(name: 'Quien preside')),
    );
    await write(tester, () => repo.save(chairman.copyWith(name: null)));
    await pump(tester);

    expect(find.text(seedLabel(positionChairman)), findsOneWidget);
  });

  testWidgets('moving a post down swaps it with the next one', (tester) async {
    await pump(tester);
    final before = await catalogue(tester);
    final first = before[0];
    final second = before[1];

    await tester.tap(
      find.descendant(
        of: rowOf(seedLabel(first.key)),
        matching: find.byIcon(Icons.keyboard_arrow_down),
      ),
    );
    await tester.pump();

    final after = await catalogue(tester);
    expect(after[0].id, second.id);
    expect(after[1].id, first.id);
  });

  testWidgets('the ends of a department have no arrow to press', (
    tester,
  ) async {
    await pump(tester);
    final posts = await catalogue(tester);

    final up = tester.widget<IconButton>(
      find.descendant(
        of: rowOf(seedLabel(posts.first.key)),
        matching: find.widgetWithIcon(IconButton, Icons.keyboard_arrow_up),
      ),
    );
    expect(up.onPressed, isNull);
  });

  testWidgets('a member who may not edit gets no action at all', (
    tester,
  ) async {
    await pump(tester, editable: false);

    for (final button in tester.widgetList<IconButton>(
      find.byType(IconButton),
    )) {
      expect(button.onPressed, isNull);
    }
    for (final s in tester.widgetList<AppSwitch>(find.byType(AppSwitch))) {
      // Null, not merely greyed: the rules would bounce the write and one
      // bounced doc fails the whole push batch.
      expect(s.onChanged, isNull);
    }
  });

  testWidgets('a congregation running two programs sees both catalogues', (
    tester,
  ) async {
    final rota = programTypes.resolve(ProgramTypeIds.attendantsAv)!;
    await tester.runAsync(() => repo.seed(cid, rota));
    final both = (await tester.runAsync(() => repo.watchAll(cid).first))!;

    await pump(tester, posts: both);

    // Four departments, one heading each: the S-140's one chunk plus the
    // rota's three. The card has no heading per program type — a department
    // already names the work.
    for (final label in [
      midweekMeetingDepartment.label(es),
      attendantsDepartment.label(es),
      audioVideoDepartment.label(es),
      weekendDepartment.label(es),
    ]) {
      expect(find.text(label.toUpperCase()), findsOneWidget, reason: label);
    }
    expect(find.byType(PositionRow), findsNWidgets(both.length));
  });

  testWidgets('a post is reordered inside its own type, not across them', (
    tester,
  ) async {
    final rota = programTypes.resolve(ProgramTypeIds.attendantsAv)!;
    await tester.runAsync(() => repo.seed(cid, rota));
    final before = (await tester.runAsync(() => repo.watchAll(cid).first))!;
    await pump(tester, posts: before);

    // sortIndex is per congregation AND type, so moving a rota post must
    // renumber the rota alone — renumbering across types would rewrite a
    // catalogue nobody touched.
    final auditorium = before.firstWhere(
      (p) => p.key == positionAuditoriumAttendant,
    );
    await tester.tap(
      find.descendant(
        of: rowOf(auditorium.label(seedFor(auditorium), es)),
        matching: find.byTooltip(es.positions.moveUp),
      ),
    );
    await tester.pump();

    final after = (await tester.runAsync(() => repo.watchAll(cid).first))!;
    final mwb = after.where((p) => p.programTypeId == ProgramTypeIds.mwbS140);
    expect(
      mwb.map((p) => p.sortIndex).toList(),
      before
          .where((p) => p.programTypeId == ProgramTypeIds.mwbS140)
          .map((p) => p.sortIndex)
          .toList(),
    );
    final moved = after.firstWhere((p) => p.key == positionAuditoriumAttendant);
    expect(moved.sortIndex, 0);
  });
}
