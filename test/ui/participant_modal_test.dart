// The group dropdown must degrade a stale group id instead of crashing: see
// the `knownGroup` comment in participant_modal.dart.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agora/i18n/strings.g.dart';
import 'package:agora/models/person.dart';
import 'package:agora/state/groups_provider.dart';
import 'package:agora/ui/participants/participant_modal.dart';
import 'package:agora/ui/theme/app_theme.dart';
import 'package:agora/ui/theme/tokens.dart';

void main() {
  testWidgets(
    'a person whose group no longer exists shows "Sin grupo" instead of '
    'crashing',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final person = Person(
        id: 'p1',
        congregationId: 'c1',
        firstName: '',
        lastName: '',
        displayName: 'Hugo I.',
        gender: Gender.male,
        privilege: Role.publisher,
        qualifications: const [],
        originCongregation: '',
        active: true,
        notes: '',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
        // Names a group absent from groupsProvider below — the window left
        // open when a pulled group tombstone and the people that pointed at
        // it land in separate sync pages.
        groupId: 'gone',
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: ProviderScope(
            overrides: [groupsProvider.overrideWithValue(const [])],
            child: MaterialApp(
              theme: buildAppTheme(pizarra.light, Brightness.light),
              home: Scaffold(
                body: PersonModal(original: person, onClose: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Sin grupo'), findsOneWidget);
    },
  );
}
