import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:count_up/models/workout.dart';
import 'format.dart';

String exportJson(Workout workout) {
  final workoutJson = JsonEncoder.withIndent('  ').convert(workout);
  return workoutJson;
}

Workout importFromJson(String json) {
  Map<String, dynamic> workoutMap = jsonDecode(json);
  Workout workout = Workout.fromJson(workoutMap);
  return workout;
}

List<int> buildWorkoutsZipBytes(List<Workout> workouts) {
  final archive = Archive();
  final usedNames = <String>{};
  for (final workout in workouts) {
    final workoutJson = exportJson(workout);
    final baseName =
        generateBackupFilename(workout.name, withDate: false);
    var fileName = baseName;
    var suffix = 1;

    // Archive replaces entries with the same name, so distinct workout names
    // that result in the same slug would be dropped.
    while (!usedNames.add(fileName)) {
      fileName = '$baseName-${suffix++}';
    }
    archive.addFile(ArchiveFile.string('$fileName.json', workoutJson));
  }
  return ZipEncoder().encodeBytes(archive);
}
