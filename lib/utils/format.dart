// Utility functions to format and generate strings

import 'package:intl/intl.dart';

final _illegalFilenameChars = RegExp(r'[\\/:*?"<>|]');
final _whitespace = RegExp(r'\s+');
final _leadingDots = RegExp(r'^\.+');

String formatDuration(Duration d) {
  if (d.inMinutes == 0) return d.inSeconds.toString();
  int seconds = d.inSeconds - (d.inMinutes * Duration.secondsPerMinute);
  return '${d.inMinutes.toString().padLeft(2, '0')} : ${seconds.toString().padLeft(2, '0')}';
}

String generateBackupFilename(String name, {bool withDate = true}) {
  var sanitisedSlug = name
      .toLowerCase()
      .replaceAll(_illegalFilenameChars, '')
      .replaceAll(_whitespace, '-')
      .replaceFirst(_leadingDots, '');

  if (sanitisedSlug.isEmpty) sanitisedSlug = 'workout';

  if (!withDate) {
    return sanitisedSlug;
  }
  final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
  return '$sanitisedSlug-$date';
}

String getUniqueWorkoutName(List<String> existingNames, String baseName) {
  if (!existingNames.contains(baseName)) return baseName;

  int suffix = 1;
  String newName;
  do {
    newName = '$baseName ($suffix)';
    suffix++;
  } while (existingNames.contains(newName));

  return newName;
}
