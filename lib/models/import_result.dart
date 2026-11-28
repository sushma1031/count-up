/// Outcome of a workout import.
sealed class ImportResult {
  const ImportResult();
}

final class ImportSuccess extends ImportResult {
  final int workoutKey;
  const ImportSuccess(this.workoutKey);
}

final class ImportCancelled extends ImportResult {
  const ImportCancelled();
}

sealed class ImportFailure extends ImportResult {
  const ImportFailure();
}

final class ImportInvalidJson extends ImportFailure {
  const ImportInvalidJson();
}

final class ImportInvalidWorkout extends ImportFailure {
  const ImportInvalidWorkout();
}

final class ImportExerciseLimitExceeded extends ImportFailure {
  final int count;
  final int limit;
  const ImportExerciseLimitExceeded({required this.count, required this.limit});
}

final class ImportUnsupportedExerciseType extends ImportFailure {
  final String type;
  const ImportUnsupportedExerciseType(this.type);
}

final class ImportInvalidArchive extends ImportFailure {
  const ImportInvalidArchive();
}

final class ImportUnexpectedError extends ImportFailure {
  const ImportUnexpectedError();
}

sealed class ImportBulkResult {
  const ImportBulkResult();
}

final class ImportBulkCompleted extends ImportBulkResult {
  final int importedCount;
  final List<FileImportFailure> failures;
  const ImportBulkCompleted(this.importedCount, this.failures);
}

final class ImportBulkCancelled extends ImportBulkResult {
  const ImportBulkCancelled();
}

final class ImportBulkFailure extends ImportBulkResult {
  final ImportFailure reason;
  const ImportBulkFailure(this.reason);
}

final class FileImportFailure {
  final String fileName;
  final ImportFailure reason;
  const FileImportFailure(this.fileName, this.reason);
}
