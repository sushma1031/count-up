import 'package:flutter/material.dart';
import 'package:count_up/utils/assets.dart';
import 'package:count_up/screens/exercises_screen.dart';
import 'package:count_up/models/workout_display.dart';
import 'package:count_up/models/import_result.dart';
import 'package:count_up/widgets/workout_card.dart';
import 'package:count_up/widgets/settings_dialog.dart';
import 'package:count_up/widgets/danger_confirm_dialog.dart';
import 'package:count_up/utils/error_formatters.dart';
import 'package:count_up/widgets/icon_text_item.dart';
import 'package:count_up/widgets/import_failures_dialog.dart';
import '../widgets/workout_name_form.dart';
import '../services/storage_service.dart';
import '../services/workout_backup_service.dart';
import '../state/settings_provider.dart';
import 'package:count_up/gen/l10n/app_localizations.dart';

enum WorkoutCollectionAction { deleteAll, importWorkout, importBulk, exportBulk }

class WorkoutsScreen extends StatelessWidget {
  final StorageService db;

  WorkoutsScreen({super.key, required this.db});

  WorkoutBackupService get _backup => WorkoutBackupService(db);

  Future<void> _goToWorkout(BuildContext context, int workoutKey) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ExercisesScreen(
          workoutKey: workoutKey,
          db: db,
        ),
      ),
    );

    if (result != null && result == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context).workoutNoLongerAvailable),
            duration: Duration(milliseconds: 2500)),
      );
    }
  }

  Future<void> _confirmAndDeleteAllWorkouts(BuildContext context) async {
    final len = db.size;
    if (len == 0) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await DangerConfirmDialog.show(
      context,
      message: l10n.confirmDeleteWorkouts(len),
      confirmLabel: l10n.deleteAllBtn,
    );
    if (confirmed) await db.clear();
  }

  void _showSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showErrorSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).errorWithMessage(message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        appBar: AppBar(
          title: Text(
            l10n.workoutsScreenTitle,
            style: TextStyle(fontFamily: Assets.fontEthosNova, fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
                onPressed: () => showDialog<String>(
                      context: context,
                      builder: (BuildContext context) {
                        final settings = SettingsProvider.of(context);
                        return Dialog(
                          child: SettingsDialog(settings: settings),
                        );
                      },
                    ),
                icon: Icon(Icons.settings)),
            PopupMenuButton<WorkoutCollectionAction>(
                offset: Offset.fromDirection(90, 50),
                onSelected: (value) async {
                  switch (value) {
                    case WorkoutCollectionAction.importWorkout:
                      final result = await _backup.importWorkout();
                      if (!context.mounted) return;

                      switch (result) {
                        case ImportSuccess(:final workoutKey):
                          _goToWorkout(context, workoutKey);
                        case ImportFailure failure:
                          _showErrorSnackbar(context, importErrorMessage(context, failure));
                        case ImportCancelled():
                          break;
                      }
                      break;
                    case WorkoutCollectionAction.importBulk:
                      final result = await _backup.importBulkWorkouts();
                      if (!context.mounted) return;

                      switch (result) {
                        case ImportBulkCompleted(importedCount: 0, failures: []):
                          _showSnackbar(context, l10n.importBulkNoWorkouts);
                        case ImportBulkCompleted(:final importedCount, failures: []):
                          _showSnackbar(context, l10n.importBulkSuccess(importedCount));
                        case ImportBulkCompleted(:final importedCount, :final failures):
                          ImportFailuresDialog.show(context,
                              importedCount: importedCount, failures: failures);
                        case ImportBulkFailure(:final reason):
                          _showErrorSnackbar(context, importErrorMessage(context, reason));
                        case ImportBulkCancelled():
                          break;
                      }
                      break;
                    case WorkoutCollectionAction.deleteAll:
                      _confirmAndDeleteAllWorkouts(context);
                      break;
                    case WorkoutCollectionAction.exportBulk:
                      var error = await _backup.exportBulkWorkouts();
                      if (!context.mounted) return;
                      if (error != null) {
                        _showErrorSnackbar(context, exportErrorMessage(context, error));
                      }
                      break;
                  }
                },
                itemBuilder: (context) => <PopupMenuEntry<WorkoutCollectionAction>>[
                      PopupMenuItem<WorkoutCollectionAction>(
                        child: IconTextItem(icon: Icons.upload, text: l10n.importWorkoutMenuItem),
                        value: WorkoutCollectionAction.importWorkout,
                      ),
                      PopupMenuItem<WorkoutCollectionAction>(
                        child: IconTextItem(
                            icon: Icons.drive_folder_upload, text: l10n.importBulkMenuItem),
                        value: WorkoutCollectionAction.importBulk,
                      ),
                      PopupMenuItem<WorkoutCollectionAction>(
                        child: IconTextItem(icon: Icons.download, text: l10n.exportBulkMenuItem),
                        value: WorkoutCollectionAction.exportBulk,
                      ),
                      PopupMenuItem<WorkoutCollectionAction>(
                        child: IconTextItem(icon: Icons.delete_sweep, text: l10n.deleteAllMenuItem),
                        value: WorkoutCollectionAction.deleteAll,
                      )
                    ]),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          child: Icon(Icons.add),
          onPressed: () async {
            var workoutKey = await showDialog<int>(
              context: context,
              builder: (BuildContext context) {
                return AlertDialog(
                  content: WorkoutNameForm<int>(
                    initial: '',
                    label: l10n.newWorkoutLabel,
                    submitLabel: l10n.addBtn,
                    onSubmit: db.addEmptyWorkout,
                    existingNames: db.getAllWorkoutNames(),
                  ),
                );
              },
            );
            if (workoutKey != null) _goToWorkout(context, workoutKey);
          },
        ),
        body: ValueListenableBuilder(
            valueListenable: db.getListenable(),
            builder: (context, _, __) {
              var workouts = workoutDisplaysFrom(db.getWorkoutEntries());
              return Column(children: [
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.only(bottom: 72),
                    itemCount: workouts.length,
                    itemBuilder: (context, index) {
                      return Padding(
                          padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                          child: WorkoutCard(
                            workout: workouts[index],
                            onTap: () => _goToWorkout(context, workouts[index].key),
                          ));
                    },
                  ),
                ),
              ]);
            }));
  }
}
