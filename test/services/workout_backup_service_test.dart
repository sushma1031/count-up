import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:count_up/models/exercise.dart';
import 'package:count_up/models/workout.dart';
import 'package:count_up/models/import_result.dart';
import 'package:count_up/services/workout_backup_service.dart';
import 'package:count_up/utils/workout_constants.dart';
import 'package:count_up/utils/workout_serialisation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mock_storage_service.dart';

Matcher _limitExceeded(int count) => isA<ImportExerciseLimitExceeded>()
    .having((f) => f.count, 'count', count)
    .having((f) => f.limit, 'limit', maxExercisesPerWorkout);

Matcher _unsupportedType(String type) =>
    isA<ImportUnsupportedExerciseType>().having((f) => f.type, 'type', type);

List<int> _zip(Map<String, String> files) {
  final archive = Archive();
  files.forEach((name, content) => archive.addFile(ArchiveFile.string(name, content)));
  return ZipEncoder().encodeBytes(archive);
}

String _workoutJson(String name, {int exercises = 1}) => jsonEncode({
      'name': name,
      'exercises': List.generate(exercises, (i) => {'name': 'Exercise $i', 'duration': 60}),
    });

void main() {
  late MockStorageService db;

  setUp(() {
    db = MockStorageService();
    db.workoutsMap[99] = Workout('Workout', []);
  });

  tearDown(() {
    db.notifier.dispose();
  });

  for (final count in [
    maxExercisesPerWorkout - 1,
    maxExercisesPerWorkout,
    maxExercisesPerWorkout + 1,
  ]) {
    test('import handles a workout with $count exercises', () async {
      final workoutJson = jsonEncode({
        'name': 'Workout',
        'exercises': List.generate(
          count,
          (i) => {'name': 'Exercise $i', 'duration': 60},
        ),
      });

      final result = await WorkoutBackupService(db).importWorkoutJson(workoutJson);

      if (count > maxExercisesPerWorkout) {
        expect(result, _limitExceeded(count));
        expect(db.writes, 0);
        expect(db.size, 1);
      } else {
        expect(result, isA<ImportSuccess>());
        expect(db.writes, 1);
        expect(db.size, 2);
        final imported = db.getWorkout((result as ImportSuccess).workoutKey)!;
        expect(imported.name, 'Workout (1)');
        expect(imported.exercises, hasLength(count));
      }
      expect(db.getWorkout(99)!.name, 'Workout');
      expect(db.getWorkout(99)!.exercises, isEmpty);
    });
  }

  test('malformed JSON returns an invalid JSON failure without accessing storage', () async {
    final result = await WorkoutBackupService(db).importWorkoutJson('{');

    expect(result, isA<ImportInvalidJson>());
    expect(db.writes, 0);
    expect(db.size, 1);
  });

  test('wrong structure returns an invalid data failure without accessing storage', () async {
    final result = await WorkoutBackupService(db).importWorkoutJson(
      jsonEncode({'name': 10, 'exercises': 'not list'}),
    );

    expect(result, isA<ImportInvalidWorkout>());
    expect(db.writes, 0);
    expect(db.size, 1);
  });

  test('unknown exercise type in a multi-exercise workout is rejected without a partial import',
      () async {
    final workoutJson = jsonEncode({
      'name': 'Workout',
      'exercises': [
        {'name': 'Crunches', 'duration': 10},
        {'type': 'burpee', 'name': 'Burpees', 'count': 10},
      ],
    });

    final result = await WorkoutBackupService(db).importWorkoutJson(workoutJson);

    expect(result, _unsupportedType('burpee'));
    expect(db.writes, 0);
    expect(db.size, 1);
  });

  test('malformed rep count in a multi-exercise workout is rejected without a partial import',
      () async {
    final workoutJson = jsonEncode({
      'name': 'Workout',
      'exercises': [
        {'name': 'Crunches', 'duration': 10},
        {'type': 'rep', 'name': 'Push-ups', 'reps': 'twelve'},
      ],
    });

    final result = await WorkoutBackupService(db).importWorkoutJson(workoutJson);

    expect(result, isA<ImportInvalidWorkout>());
    expect(db.writes, 0);
    expect(db.size, 1);
  });

  test('a failed database write returns an unexpected error', () async {
    db.failAdds = true;

    final result = await WorkoutBackupService(db).importWorkoutJson(_workoutJson('Workout'));

    expect(result, isA<ImportUnexpectedError>());
    expect(db.size, 1);
  });

  group('bulk import', () {
    test('imports every workout from a bulk export', () async {
      final zipBytes = buildWorkoutsZipBytes([
        Workout('Cardio', [DurationExercise('Jumping Jacks', 30)], 15),
        Workout('Strength', [RepExercise('Push-ups', 12)]),
      ]);

      final result = await WorkoutBackupService(db).importBulkWorkoutsZip(zipBytes);

      expect(result, isA<ImportBulkCompleted>());
      final completed = result as ImportBulkCompleted;
      expect(completed.importedCount, 2);
      expect(completed.failures, isEmpty);
      expect(db.getAllWorkoutNames(), containsAll(['Cardio', 'Strength']));
      final cardio = db.getAllWorkouts().firstWhere((w) => w.name == 'Cardio');
      expect(cardio.breakSeconds, 15);
    });

    test('renames workouts that clash with existing or earlier imported names', () async {
      final zipBytes = _zip({
        'a.json': _workoutJson('Workout'),
        'b.json': _workoutJson('Workout'),
      });

      await WorkoutBackupService(db).importBulkWorkoutsZip(zipBytes);

      expect(db.getAllWorkoutNames(), ['Workout', 'Workout (1)', 'Workout (2)']);
    });

    test('imports valid files and reports each failed file with its reason', () async {
      final zipBytes = _zip({
        'good.json': _workoutJson('Good'),
        'broken.json': '{',
        'wrong-type.json': jsonEncode({'name': 10, 'exercises': 'not list'}),
        'too-long.json': _workoutJson('Long', exercises: maxExercisesPerWorkout + 1),
        'unknown.json': jsonEncode({
          'name': 'Unknown',
          'exercises': [
            {'type': 'burpee', 'name': 'Burpees'}
          ],
        }),
      });

      final result = await WorkoutBackupService(db).importBulkWorkoutsZip(zipBytes);

      final completed = result as ImportBulkCompleted;
      expect(completed.importedCount, 1);
      expect(db.size, 2);
      expect(db.getAllWorkoutNames(), contains('Good'));
      final reasons = {for (final f in completed.failures) f.fileName: f.reason};
      expect(reasons.keys, ['broken.json', 'wrong-type.json', 'too-long.json', 'unknown.json']);
      expect(reasons['broken.json'], isA<ImportInvalidJson>());
      expect(reasons['wrong-type.json'], isA<ImportInvalidWorkout>());
      expect(reasons['too-long.json'], _limitExceeded(maxExercisesPerWorkout + 1));
      expect(reasons['unknown.json'], _unsupportedType('burpee'));
    });

    test('ignores non-JSON files and macOS metadata', () async {
      final zipBytes = _zip({
        'workouts/abs.json': _workoutJson('Abs'),
        'notes.txt': 'not a workout',
        '__MACOSX/workouts/._abs.json': 'metadata',
        'workouts/.hidden.json': 'metadata',
      });

      final result = await WorkoutBackupService(db).importBulkWorkoutsZip(zipBytes);

      final completed = result as ImportBulkCompleted;
      expect(completed.importedCount, 1);
      expect(completed.failures, isEmpty);
      expect(db.getAllWorkoutNames(), contains('Abs'));
    });

    test('an archive without workouts imports nothing', () async {
      final result =
          await WorkoutBackupService(db).importBulkWorkoutsZip(_zip({'notes.txt': 'hello'}));

      final completed = result as ImportBulkCompleted;
      expect(completed.importedCount, 0);
      expect(completed.failures, isEmpty);
      expect(db.writes, 0);
    });
  });
}
