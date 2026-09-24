// `attendants-av` behind the program type interface.
//
// The first type whose axis is the meetings of a month rather than the parts
// of a week. Its slots come from the congregation's catalogue and its own
// meeting calendar, so it downloads nothing and snapshots nothing:
// `ProgramContext.content` is null for this type, and every date is derived
// from `anchorDate` plus the congregation's configured meeting weekdays. A
// frozen copy of those dates would disagree with the meeting key every other
// program derives, and that key is the only thing that can see a brother
// booked twice across two programs.
//
// The seed is the maintainer's own catalogue (`html/07-catalogo-de-roles.html`
// in the design package): sixteen posts in three departments. It is a starting
// point a congregation prunes, never published policy — the security plan it
// draws on is not openly published, so no surface may present it as an
// instruction.

import '../i18n/strings.g.dart';
import '../models/hall.dart';
import '../models/position.dart';
import '../models/program_type_ids.dart';
import 'meeting_calendar.dart';
import 'program_type.dart';

/// A slot's identity inside one month: the meeting it belongs to and the post
/// it fills. Built in one place because `assignments` stores this string and
/// the sheet reads it back — phase 1 minted a key the assignments row did not
/// use, and the two halves have to be derived from the same function to stay
/// the same string.
String rotaSlotKey(String meetingKey, String positionKey) =>
    '$meetingKey|$positionKey';

/// Position keys for the posts this program fills. Stable: they are stored.
const positionEntranceAttendant = 'entrance-attendant';
const positionAuditoriumAttendant = 'auditorium-attendant';
const positionParkingAttendant = 'parking-attendant';
const positionSecurity = 'security';
const positionSound = 'sound';
const positionVideo = 'video';
const positionMicrophone1 = 'microphone-1';
const positionMicrophone2 = 'microphone-2';
const positionPlatform = 'platform';
const positionVideoConference = 'video-conference';
const positionWeekendChairman = 'weekend-chairman';
const positionOpeningPrayer = 'opening-prayer';
const positionPublicTalkSpeaker = 'public-talk-speaker';
const positionWatchtowerConductor = 'watchtower-conductor';
const positionWatchtowerReader = 'watchtower-reader';
const positionClosingPrayer = 'closing-prayer';

/// The three departments the sheet prints as bands. They are also the three
/// groups the settings card chunks by — the first catalogue with more than
/// one, which is what the chunking was built for.
const attendantsDepartment = PositionDepartment(
  key: 'attendants',
  label: _deptAttendants,
);
const audioVideoDepartment = PositionDepartment(
  key: 'audio-video',
  label: _deptAudioVideo,
);
const weekendDepartment = PositionDepartment(
  key: 'weekend-meeting',
  label: _deptWeekend,
);

String _deptAttendants(Translations t) => t.positions.deptAttendants;
String _deptAudioVideo(Translations t) => t.positions.deptAudioVideo;
String _deptWeekend(Translations t) => t.positions.deptWeekend;

String _entranceAttendant(Translations t) => t.positions.entranceAttendant;
String _auditoriumAttendant(Translations t) => t.positions.auditoriumAttendant;
String _parkingAttendant(Translations t) => t.positions.parkingAttendant;
String _security(Translations t) => t.positions.security;
String _sound(Translations t) => t.positions.sound;
String _video(Translations t) => t.positions.video;
String _microphone1(Translations t) => t.positions.microphone1;
String _microphone2(Translations t) => t.positions.microphone2;
String _platform(Translations t) => t.positions.platform;
String _videoConference(Translations t) => t.positions.videoConference;
String _weekendChairman(Translations t) => t.positions.weekendChairman;
String _openingPrayer(Translations t) => t.positions.openingPrayer;
String _publicTalkSpeaker(Translations t) => t.positions.publicTalkSpeaker;
String _watchtowerConductor(Translations t) => t.positions.watchtowerConductor;
String _watchtowerReader(Translations t) => t.positions.watchtowerReader;
String _closingPrayer(Translations t) => t.positions.closingPrayer;

final class AttendantsAvType implements ProgramTypeDefinition {
  const AttendantsAvType();

  @override
  String get id => ProgramTypeIds.attendantsAv;

  @override
  String label(Translations tr) => tr.programTypes.attendantsAv;

  @override
  Cadence get cadence => Cadence.monthly;

  /// None: a month's rota covers both meetings, several times over. Its slots
  /// carry a meeting each, and one kind for the whole emission would name the
  /// wrong one.
  @override
  MeetingKind? get meetingKind => null;

  /// The whole calendar month [ProgramContext.anchorDate] falls in, so a
  /// program anchored anywhere inside August covers all of August. UTC, like
  /// `meeting_calendar.dart`, so the arithmetic never lands on 23:00 the day
  /// before.
  @override
  DateRange? periodOf(ProgramContext c) {
    final anchor = _parseIsoDate(c.anchorDate);
    if (anchor == null) return null;
    // Day zero of the next month is the last day of this one, which is the
    // only form that needs no leap-year table.
    return DateRange(
      DateTime.utc(anchor.year, anchor.month, 1),
      DateTime.utc(anchor.year, anchor.month + 1, 0),
    );
  }

  /// Sixteen posts in three departments. Two more entries on the source
  /// catalogue page are cross-references rather than posts — the midweek
  /// chairman and reader belong to `mwb-s140`, and the cleaning rota is its
  /// own program — so neither is seeded here.
  ///
  /// No post fixes a privilege. Phase 2 set one on the midweek chairman
  /// because S-38 publishes that instruction; the equivalent for these posts
  /// is not openly published, and a guess here hides people from the picker
  /// with no way for the congregation to see why. A congregation that wants
  /// the restriction sets it on the post itself.
  @override
  List<PositionSeed> get catalogSeed => const [
    // Entrance and auditorium are the only two the hall is never without, and
    // the two that stack: a third name is a third line in the same cell, not
    // an "Entrada 2" column, so the sheet keeps its column count month to
    // month.
    PositionSeed(
      key: positionEntranceAttendant,
      label: _entranceAttendant,
      department: attendantsDepartment,
      sortIndex: 0,
      minPerMeeting: 1,
      maxPerMeeting: 3,
    ),
    PositionSeed(
      key: positionAuditoriumAttendant,
      label: _auditoriumAttendant,
      department: attendantsDepartment,
      sortIndex: 1,
      minPerMeeting: 1,
      maxPerMeeting: 3,
    ),
    PositionSeed(
      key: positionParkingAttendant,
      label: _parkingAttendant,
      department: attendantsDepartment,
      sortIndex: 2,
    ),
    PositionSeed(
      key: positionSecurity,
      label: _security,
      department: attendantsDepartment,
      sortIndex: 3,
    ),
    PositionSeed(
      key: positionSound,
      label: _sound,
      department: audioVideoDepartment,
      sortIndex: 4,
    ),
    PositionSeed(
      key: positionVideo,
      label: _video,
      department: audioVideoDepartment,
      sortIndex: 5,
    ),
    PositionSeed(
      key: positionMicrophone1,
      label: _microphone1,
      department: audioVideoDepartment,
      sortIndex: 6,
    ),
    PositionSeed(
      key: positionMicrophone2,
      label: _microphone2,
      department: audioVideoDepartment,
      sortIndex: 7,
    ),
    PositionSeed(
      key: positionPlatform,
      label: _platform,
      department: audioVideoDepartment,
      sortIndex: 8,
    ),
    PositionSeed(
      key: positionVideoConference,
      label: _videoConference,
      department: audioVideoDepartment,
      sortIndex: 9,
    ),
    PositionSeed(
      key: positionWeekendChairman,
      label: _weekendChairman,
      department: weekendDepartment,
      sortIndex: 10,
      appliesTo: PositionAppliesTo.weekend,
    ),
    PositionSeed(
      key: positionOpeningPrayer,
      label: _openingPrayer,
      department: weekendDepartment,
      sortIndex: 11,
      appliesTo: PositionAppliesTo.weekend,
    ),
    PositionSeed(
      key: positionPublicTalkSpeaker,
      label: _publicTalkSpeaker,
      department: weekendDepartment,
      sortIndex: 12,
      appliesTo: PositionAppliesTo.weekend,
    ),
    PositionSeed(
      key: positionWatchtowerConductor,
      label: _watchtowerConductor,
      department: weekendDepartment,
      sortIndex: 13,
      appliesTo: PositionAppliesTo.weekend,
    ),
    PositionSeed(
      key: positionWatchtowerReader,
      label: _watchtowerReader,
      department: weekendDepartment,
      sortIndex: 14,
      appliesTo: PositionAppliesTo.weekend,
    ),
    PositionSeed(
      key: positionClosingPrayer,
      label: _closingPrayer,
      department: weekendDepartment,
      sortIndex: 15,
      appliesTo: PositionAppliesTo.weekend,
    ),
  ];

  /// One slot per active post per meeting the post covers.
  ///
  /// Both halves come from the context: the meetings because they need the
  /// congregation's weekdays, the posts because they are the congregation's
  /// own catalogue. A month with five midweek meetings is five rows, and a
  /// post the congregation pruned is none.
  @override
  List<ProgramSlot> buildSlots(ProgramContext c) => [
    for (final meeting in c.meetings)
      for (final post in _postsOf(c))
        if (post.appliesTo.covers(meeting.kind))
          ProgramSlot(
            slotKey: rotaSlotKey(meeting.key, post.key),
            positionKey: post.key,
            // No auxiliary room on this sheet. Which meeting a slot belongs
            // to is [ProgramSlot.meetingKey] and never the hall.
            hall: Hall.main,
            capacityMin: post.minPerMeeting,
            capacityMax: post.maxPerMeeting,
            meetingKey: meeting.key,
            target: post.targetKind,
          ),
  ];

  @override
  ProgramLayout buildLayout(ProgramContext c) {
    final bands = <String, List<RotaColumn>>{};
    for (final post in _postsOf(c)) {
      bands
          .putIfAbsent(post.department, () => [])
          .add(
            RotaColumn(
              positionKey: post.key,
              name: post.name,
              capacityMin: post.minPerMeeting,
              capacityMax: post.maxPerMeeting,
              appliesTo: post.appliesTo,
            ),
          );
    }
    return RotaLayout(
      programTypeId: id,
      // Insertion order, which is the catalogue's order: a department the
      // congregation moved moves with its posts, and one the code no longer
      // names still prints under its stored key.
      bands: [
        for (final entry in bands.entries)
          RotaBand(departmentKey: entry.key, columns: entry.value),
      ],
      meetings: [
        for (final meeting in c.meetings)
          RotaMeeting(key: meeting.key, date: meeting.date, kind: meeting.kind),
      ],
    );
  }

  /// The catalogue rows this type prints: its own, alive and not pruned.
  ///
  /// The type id is checked rather than assumed. The catalogue is keyed by
  /// (congregation, type, key), so a caller handing over the wrong type's
  /// rows would silently print the S-140's posts as rota columns.
  Iterable<Position> _postsOf(ProgramContext c) => c.positions.where(
    (p) => p.programTypeId == id && p.active && p.deletedAt == null,
  );

  /// One sheet a month for the whole congregation, its rows the month's
  /// meetings. Everything that shares its cadence, its readers and that axis
  /// can share the paper; the S-140 fails the axis test.
  @override
  PrintAffinity get printAffinity => (
    replacement: ReplacementCadence.monthly,
    audience: PrintAudience.congregation,
    rowAxis: PrintRowAxis.meeting,
  );
}

DateTime? _parseIsoDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  return DateTime.utc(year, month, day);
}
