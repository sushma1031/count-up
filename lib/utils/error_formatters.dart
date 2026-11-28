import 'package:flutter/widgets.dart';
import 'package:count_up/gen/l10n/app_localizations.dart';
import 'package:count_up/utils/errors.dart';
import 'package:count_up/models/import_result.dart';

String errorMessageFor(BuildContext context, AppError error) {
  final l10n = AppLocalizations.of(context);
  return switch (error) {
    AppError.dbInitFailed => l10n.dbInitFailedError,
    AppError.unknown => l10n.unknownError,
  };
}

String importErrorMessage(BuildContext context, ImportFailure failure) {
  final l10n = AppLocalizations.of(context);
  return switch (failure) {
    ImportInvalidJson() => l10n.importErrorInvalidJson,
    ImportInvalidWorkout() => l10n.importErrorInvalidWorkoutData,
    ImportExerciseLimitExceeded(:final count, :final limit) =>
      l10n.importErrorExerciseLimitExceeded(count, limit),
    ImportUnsupportedExerciseType(:final type) => l10n.importErrorUnsupportedExerciseType(type),
    ImportInvalidArchive() => l10n.importErrorInvalidArchive,
    ImportUnexpectedError() => l10n.importErrorUnexpected,
  };
}

String exportErrorMessage(BuildContext context, ExportError error) {
  final l10n = AppLocalizations.of(context);
  return switch (error) {
    ExportError.empty => l10n.exportErrorEmpty,
    ExportError.fs => l10n.exportErrorFS,
    ExportError.platform => l10n.exportErrorPlatform,
    ExportError.unknown => l10n.exportErrorUnknown,
  };
}
