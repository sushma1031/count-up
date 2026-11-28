import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:count_up/models/exercise.dart';
import 'package:count_up/models/workout.dart';
import 'package:count_up/models/import_result.dart';
import 'package:count_up/utils/errors.dart';
import 'package:count_up/utils/format.dart';
import 'package:count_up/utils/workout_serialisation.dart';
import 'package:count_up/utils/workout_constants.dart';
import 'storage_service.dart';

class WorkoutBackupService {
  final StorageService db;

  WorkoutBackupService(this.db);

  Future<ImportResult> importWorkout() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null) {
      return const ImportCancelled();
    }
    File file = File(picked.path!);
    String workoutJson = await file.readAsString();
    return importWorkoutJson(workoutJson);
  }

  Future<ImportResult> importWorkoutJson(String workoutJson) async {
    try {
      var workout = importFromJson(workoutJson);
      final exerciseCount = workout.exercises.length;
      if (exerciseCount > maxExercisesPerWorkout) {
        return ImportExerciseLimitExceeded(count: exerciseCount, limit: maxExercisesPerWorkout);
      }
      workout.name = getUniqueWorkoutName(db.getAllWorkoutNames(), workout.name);
      final workoutKey = await db.addWorkout(workout);
      if (workoutKey == null) return const ImportUnexpectedError();
      return ImportSuccess(workoutKey);
    } on UnknownExerciseTypeException catch (e) {
      print('Unknown exercise type: $e');
      return ImportUnsupportedExerciseType(e.type);
    } on FormatException catch (e) {
      print('Invalid JSON: $e');
      return const ImportInvalidJson();
    } on TypeError catch (e) {
      print('Type error: $e');
      return const ImportInvalidWorkout();
    } catch (e) {
      print('Unexpected error: $e');
      return const ImportUnexpectedError();
    }
  }

  Future<ImportBulkResult> importBulkWorkouts() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (picked == null) {
      return const ImportBulkCancelled();
    }
    try {
      final zipBytes = await File(picked.path!).readAsBytes();
      return await importBulkWorkoutsZip(zipBytes);
    } on FileSystemException catch (e) {
      print('File system error: $e');
      return const ImportBulkFailure(ImportUnexpectedError());
    }
  }

  /// Imports all valid workout files from the provided zipfile.
  Future<ImportBulkResult> importBulkWorkoutsZip(List<int> zipBytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (e) {
      print('Invalid ZIP: $e');
      return const ImportBulkFailure(ImportInvalidArchive());
    }

    var importedCount = 0;
    final failures = <FileImportFailure>[];
    for (final file in archive.files.where(_isJsonFile)) {
      final result = await _importArchiveFile(file);
      if (result is ImportFailure) {
        failures.add(FileImportFailure(file.name, result));
      } else {
        importedCount++;
      }
    }
    return ImportBulkCompleted(importedCount, failures);
  }

  Future<ImportResult> _importArchiveFile(ArchiveFile file) async {
    final String workoutJson;
    try {
      workoutJson = utf8.decode(file.content);
    } catch (e) {
      print('Could not read ${file.name}: $e');
      return const ImportInvalidJson();
    }
    return importWorkoutJson(workoutJson);
  }

  /// Returns `true` if [file] is a regular, non-hidden `.json` file
  static bool _isJsonFile(ArchiveFile file) {
    final baseName = file.name.split('/').last;
    return file.isFile && !baseName.startsWith('.') && baseName.toLowerCase().endsWith('.json');
  }

  Future<ExportError?> exportWorkout(Workout workout) async {
    if (workout.exercises.isEmpty) return ExportError.empty;
    try {
      final workoutJson = exportJson(workout);
      final backupFileName = generateBackupFilename(workout.name);
      final tempDir = await getTemporaryDirectory();

      final file = File('${tempDir.path}/$backupFileName.json');
      await file.writeAsString(workoutJson);

      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
      return null;
    } on FileSystemException catch (e) {
      print('File system error: $e');
      return ExportError.fs;
    } on PlatformException catch (e) {
      print('Platform share error: $e');
      return ExportError.platform;
    } on Exception catch (e) {
      print('Unexpected error: $e');
      return ExportError.unknown;
    }
  }

  Future<ExportError?> exportBulkWorkouts() async {
    final workouts = db.getAllWorkouts();
    if (workouts.isEmpty) return ExportError.empty;

    Directory tempDir;
    try {
      tempDir = await getApplicationDocumentsDirectory();
    } on MissingPlatformDirectoryException catch (e) {
      print('Could not access temporary directory: $e');
      return ExportError.platform;
    }

    final zipData = buildWorkoutsZipBytes(workouts);
    try {
      final file = File('${tempDir.path}/${generateBackupFilename("count-up")}.zip');
      await file.writeAsBytes(zipData);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'application/zip')]),
      );
      await file.delete();
      return null;
    } on FileSystemException catch (e) {
      print('File system error: $e');
      return ExportError.fs;
    } on PlatformException catch (e) {
      print('Platform share error: $e');
      return ExportError.platform;
    } on Exception catch (e) {
      print('Unexpected error: $e');
      return ExportError.unknown;
    }
  }
}
