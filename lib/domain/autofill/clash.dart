// "One person, one post per meeting", checked against what the assignments hold
// rather than against what the cascade would have proposed.
//
// This is the whole gap against Organized, which validates nothing when
// somebody edits a sheet by hand. In an app whose product is the PDF the warning
// belongs *before* the printer: an audit of a real printed sheet found the same
// brother down as microphone 2 and as chairman on Sunday 9 August, and no
// per-program validation could have seen it — the two posts can live in two
// programs, of two types, in two different projects. The meeting key is the only
// thing they share.
//
// Pure: models only. The caller joins the stored rows to the derived slots and
// hands the result over.

import '../../models/hall.dart';

/// One name on one post at one meeting, as `assignments` holds it.
///
/// [meetingKey] and [positionKey] are the slot's, resolved by the caller from
/// `(slotKey, hall)` — the seam a derived slot and a stored row meet on.
class MeetingAssignment {
  final String programId;
  final String meetingKey;
  final String positionKey;
  final String slotKey;
  final Hall hall;
  final String displayName;

  /// Null is the normal case, not an error: `assignments.personId` is nullable
  /// and free text was phase 2's default, so a congregation's whole history can
  /// be names alone.
  final String? personId;

  const MeetingAssignment({
    required this.programId,
    required this.meetingKey,
    required this.positionKey,
    required this.slotKey,
    required this.hall,
    required this.displayName,
    this.personId,
  });

  /// Who this row is about, for the purpose of the rule.
  ///
  /// The directory id when there is one, so two brothers with the same short
  /// name are two people; otherwise the name itself, folded, because free text
  /// is all a check has to work with on most rows. Null when the cell is empty —
  /// an empty cell is not a person.
  ///
  /// **The one case this cannot see** is the same human recorded once by id and
  /// once as free text. The caller resolves what it can before handing rows
  /// over; what it cannot resolve stays two people here.
  String? get identity {
    final id = personId;
    if (id != null && id.isNotEmpty) return 'id:$id';
    final name = displayName.trim().toLowerCase();
    return name.isEmpty ? null : 'name:$name';
  }
}

/// One person on more than one post at one meeting.
class MeetingClash {
  final String meetingKey;

  /// The name as the first of the clashing rows spells it, which is what a
  /// warning shows.
  final String displayName;

  /// Every post they are down for at that meeting, in the order the rows were
  /// handed over — so a caller passing programs in reading order gets them back
  /// that way.
  final List<MeetingAssignment> posts;

  const MeetingClash({
    required this.meetingKey,
    required this.displayName,
    required this.posts,
  });

  /// Whether the name [displayName] written in [slotKey] of [programId] is one
  /// of this clash's rows, which is how a cell knows to flag itself.
  ///
  /// By the row's own spelling and not by [MeetingClash.displayName]: a clash
  /// found through the directory id can join two spellings of one person, and
  /// each cell holds its own.
  bool covers({
    required String programId,
    required String slotKey,
    required String displayName,
  }) {
    final name = displayName.trim().toLowerCase();
    if (name.isEmpty) return false;
    return posts.any(
      (post) =>
          post.programId == programId &&
          post.slotKey == slotKey &&
          post.displayName.trim().toLowerCase() == name,
    );
  }
}

/// Every clash among [assignments], in meeting order and then by name.
///
/// Two rows for one person at one meeting are a clash whatever they are: two
/// posts, the same post in both halls, or the same name twice in one cell. All
/// three are somebody who cannot be in two places, and the sheet prints all
/// three the same way.
List<MeetingClash> clashesAmong(Iterable<MeetingAssignment> assignments) {
  final grouped = <(String, String), List<MeetingAssignment>>{};
  for (final assignment in assignments) {
    final identity = assignment.identity;
    if (identity == null) continue;
    grouped
        .putIfAbsent((assignment.meetingKey, identity), () => [])
        .add(assignment);
  }
  final clashes = [
    for (final entry in grouped.entries)
      if (entry.value.length > 1)
        MeetingClash(
          meetingKey: entry.key.$1,
          displayName: entry.value.first.displayName.trim(),
          posts: entry.value,
        ),
  ];
  clashes.sort((a, b) {
    final byMeeting = a.meetingKey.compareTo(b.meetingKey);
    return byMeeting != 0
        ? byMeeting
        : a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
  });
  return clashes;
}
