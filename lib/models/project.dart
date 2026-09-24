import '../i18n/strings.g.dart';
import 'notebook.dart';

/// Project status on the dashboard.
enum ProjectStatus { draft, complete, exported }

// Takes the active [Translations] rather than the global `t` — see the note
// on the same pattern in `person.dart`.
extension ProjectStatusX on ProjectStatus {
  /// Singular label for the badge ("Borrador").
  String label(Translations tr) => switch (this) {
    ProjectStatus.draft => tr.status.draft,
    ProjectStatus.complete => tr.status.complete,
    ProjectStatus.exported => tr.status.exported,
  };

  /// Plural label for the filter chips ("Borradores").
  String plural(Translations tr) => switch (this) {
    ProjectStatus.draft => tr.status.draftPlural,
    ProjectStatus.complete => tr.status.completePlural,
    ProjectStatus.exported => tr.status.exportedPlural,
  };
}

/// Per-week progress of a project (hero card chips).
typedef WeekProgress = ({String label, int done, int total});

/// Dashboard project CARD: view model computed from the DB rows by
/// `projectsProvider` (status/progress/edited label are derived, never
/// stored — docs/PHASE1_LOCAL_PERSISTENCE.md).
class Project {
  final String id;
  final String name;
  final String congregationId;

  /// The project's weeks, identity and printed label together — the modal
  /// needs the first to diff safely across a language change, the cards need
  /// the second to show anything.
  final List<WeekRef> weeks;
  final int done;
  final int total;
  final ProjectStatus status;

  /// Relative last-edited text ("hace 2 horas").
  final String editedLabel;

  /// Raw edit stamp (picks the hero "continue" project).
  final DateTime updatedAt;

  /// Per-week done/total, in week order (hero card chips).
  final List<WeekProgress> weekProgress;

  /// Ids of the monthly program types this project carries, so the modal can
  /// show them ticked. Derived from its programs, never a second flag that
  /// could disagree with them.
  final Set<String> monthlyTypes;

  const Project({
    required this.id,
    required this.name,
    required this.congregationId,
    required this.weeks,
    required this.done,
    required this.total,
    required this.status,
    required this.editedLabel,
    required this.updatedAt,
    this.weekProgress = const [],
    this.monthlyTypes = const {},
  });

  /// Progress fraction 0..1 for the progress bar.
  double get progress => total == 0 ? 0 : done / total;
}
