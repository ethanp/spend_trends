import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';

/// A labelled snapshot of the retirement assumptions, with the FIRE age they
/// gave when it was saved (null when no age lasted).
class const RetirementScenario({
  required final String id,
  required final String note,
  required final int? fireAge,
  required final RetirementAssumptions assumptions,

  /// When it was first saved.
  required final DateTime savedOn,
}) {
  /// Snapshots the assumptions [retirement] runs on, labelled with the
  /// trimmed [note].
  ///
  /// Throws [ArgumentError] when the note is blank: a scenario is found again
  /// by its label.
  factory fromRetirement({
    required String id,
    required String note,
    required Retirement retirement,
    required DateTime savedOn,
  }) {
    final String trimmedNote = note.trim();
    if (trimmedNote.isEmpty) throw ArgumentError('Note is required.');
    return RetirementScenario(
      id: id,
      note: trimmedNote,
      fireAge: retirement.earliestRetirementAge,
      assumptions: retirement.assumptions,
      savedOn: savedOn,
    );
  }

  /// This scenario holding what [retirement] runs on now. It keeps its id,
  /// note and [savedOn], so it keeps its place among the others.
  RetirementScenario updatedFrom(Retirement retirement) =>
      RetirementScenario.fromRetirement(
        id: id,
        note: note,
        retirement: retirement,
        savedOn: savedOn,
      );

  /// Every assumption key with the saved value, for
  /// [RetirementAssumptions.merged]: keys saved as null (birth date, spending
  /// override, Roth bracket) clear the current value instead of keeping it.
  Map<String, Object?> get assumptionsToRestore => assumptions.toJson();
}
