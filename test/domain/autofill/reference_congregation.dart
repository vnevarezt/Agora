// The congregation the design package's computed month was built for, as
// Agora's own models: 22 publishers, their privileges and the posts each one is
// enabled for, read off `generadores/gen_month.py`'s ROSTER and ELIGIBLE.
//
// It is the only congregation the cascade can be graded against, because
// `month.json` is the answer the reference implementation gives for it: nine
// meetings, no clashes, and a per-person load between 3 and 7. A port that
// spreads the work differently on this input has changed the algorithm.
//
// Two posts of Agora's seeded catalogue are absent on purpose. The reference
// never assigns `security` ("si aplica") or `public-talk-speaker` (a visiting
// speaker, who comes off the talk schedule and not off a rota), so a comparison
// that filled them would be grading a different month.

import 'package:agora/domain/attendants_av_type.dart';
import 'package:agora/models/person.dart';
import 'package:agora/models/position.dart';
import 'package:agora/models/program_type_ids.dart';

/// Posts the reference congregation does not fill from this rota.
const referenceUnusedPosts = {positionSecurity, positionPublicTalkSpeaker};

/// Roster order is the cascade's last tie-break, so it is the order the
/// reference holds them in — `NAMES.index(p)` in `gen_month.py`.
final referencePeople = <Person>[
  _person('p00', 'Adrián B.', Role.elder, const [
    'weekend-chairman',
    'watchtower-conductor',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p01', 'Bruno C.', Role.ministerialServant, const [
    'entrance-attendant',
    'auditorium-attendant',
    'microphone-1',
    'microphone-2',
    'platform',
    'watchtower-reader',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p02', 'César D.', Role.publisher, const [
    'entrance-attendant',
    'auditorium-attendant',
    'parking-attendant',
    'microphone-1',
    'microphone-2',
    'platform',
  ]),
  _person('p03', 'Damián E.', Role.ministerialServant, const [
    'entrance-attendant',
    'auditorium-attendant',
    'sound',
    'video',
    'video-conference',
    'watchtower-reader',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p04', 'Elías F.', Role.publisher, const [
    'entrance-attendant',
    'parking-attendant',
    'microphone-1',
    'microphone-2',
  ]),
  _person('p05', 'Fabián G.', Role.elder, const [
    'weekend-chairman',
    'watchtower-conductor',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p06', 'Gabriel H.', Role.ministerialServant, const [
    'entrance-attendant',
    'auditorium-attendant',
    'microphone-1',
    'microphone-2',
    'platform',
    'watchtower-reader',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p07', 'Hugo I.', Role.publisher, const [
    'entrance-attendant',
    'auditorium-attendant',
    'parking-attendant',
    'sound',
    'microphone-1',
    'microphone-2',
  ]),
  _person('p08', 'Iván J.', Role.ministerialServant, const [
    'entrance-attendant',
    'sound',
    'video',
    'video-conference',
    'watchtower-reader',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p09', 'Joaquín L.', Role.elder, const [
    'weekend-chairman',
    'watchtower-conductor',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p10', 'Leandro M.', Role.publisher, const [
    'entrance-attendant',
    'auditorium-attendant',
    'parking-attendant',
    'microphone-1',
    'microphone-2',
    'platform',
  ]),
  _person('p11', 'Marcos N.', Role.ministerialServant, const [
    'entrance-attendant',
    'auditorium-attendant',
    'sound',
    'video',
    'video-conference',
    'watchtower-reader',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p12', 'Néstor O.', Role.elder, const [
    'weekend-chairman',
    'watchtower-conductor',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p13', 'Óscar P.', Role.ministerialServant, const [
    'entrance-attendant',
    'auditorium-attendant',
    'sound',
    'video',
    'microphone-1',
    'microphone-2',
    'video-conference',
    'watchtower-reader',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p14', 'Pablo Q.', Role.publisher, const [
    'auditorium-attendant',
    'sound',
    'video',
    'video-conference',
  ]),
  _person('p15', 'Rubén R.', Role.elder, const [
    'weekend-chairman',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p16', 'Samuel S.', Role.ministerialServant, const [
    'entrance-attendant',
    'auditorium-attendant',
    'microphone-1',
    'microphone-2',
    'platform',
    'watchtower-reader',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p17', 'Tomás U.', Role.publisher, const [
    'entrance-attendant',
    'auditorium-attendant',
    'parking-attendant',
    'microphone-1',
    'microphone-2',
    'platform',
  ]),
  _person('p18', 'Víctor V.', Role.elder, const [
    'weekend-chairman',
    'watchtower-conductor',
    'opening-prayer',
    'closing-prayer',
  ]),
  _person('p19', 'Andrés Z.', Role.publisher, const [
    'entrance-attendant',
    'auditorium-attendant',
    'parking-attendant',
    'microphone-1',
    'microphone-2',
    'platform',
  ]),
  _person('p20', 'Emilio R.', Role.publisher, const [
    'sound',
    'video',
    'microphone-1',
    'microphone-2',
    'video-conference',
  ]),
  _person('p21', 'Sergio T.', Role.publisher, const [
    'entrance-attendant',
    'auditorium-attendant',
    'parking-attendant',
    'video',
    'microphone-1',
    'microphone-2',
  ]),
];

/// The reference congregation's catalogue: every seeded post of
/// `attendants-av` except the two it does not use.
List<Position> referenceCatalogue() => [
  for (final seed in const AttendantsAvType().catalogSeed)
    if (!referenceUnusedPosts.contains(seed.key))
      Position(
        id: 'pos-${seed.key}',
        congregationId: 'c1',
        programTypeId: ProgramTypeIds.attendantsAv,
        key: seed.key,
        department: seed.department.key,
        sortIndex: seed.sortIndex,
        minPerMeeting: seed.minPerMeeting,
        maxPerMeeting: seed.maxPerMeeting,
        appliesTo: seed.appliesTo,
        requiresPrivilege: seed.requiresPrivilege,
        targetKind: seed.target,
        rotation: seed.rotation,
        createdAt: DateTime.utc(2026, 7, 1),
        updatedAt: DateTime.utc(2026, 7, 1),
      ),
];

Person _person(
  String id,
  String name,
  Role privilege,
  List<String> qualifications,
) => Person(
  id: id,
  congregationId: 'c1',
  firstName: name,
  lastName: '',
  displayName: name,
  gender: Gender.male,
  privilege: privilege,
  qualifications: qualifications,
  originCongregation: '',
  active: true,
  notes: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);
