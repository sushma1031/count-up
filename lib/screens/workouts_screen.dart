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

enum WorkoutCollectionAction { deleteWorkouts, importWorkout, importBulk, exportBulk }

class WorkoutsScreen extends StatefulWidget {
  final StorageService db;

  WorkoutsScreen({super.key, required this.db});

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  // Null when not in selection mode.
  Set<int>? _selected;

  StorageService get db => widget.db;

  WorkoutBackupService get _backup => WorkoutBackupService(db);

  bool get _inSelectionMode => _selected != null;

  void _enterSelection([int? initialKey]) {
    setState(() => _selected = {if (initialKey != null) initialKey});
  }

  void _exitSelection() => setState(() => _selected = null);

  void _toggleSelected(int key) {
    setState(() {
      // If the key was previously deselected, `remove()` returns false , so it gets added now.
      // Otherwise, `remove()` removes the previously selected key and returns true.
      if (!_selected!.remove(key)) _selected!.add(key);
    });
  }

  void _toggleSelectAll(List<int> allKeys) {
    setState(() {
      _selected = _selected!.length == allKeys.length ? {} : allKeys.toSet();
    });
  }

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

  Future<void> _confirmAndDeleteSelected(BuildContext context) async {
    final keys = _selected;
    if (keys == null || keys.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await DangerConfirmDialog.show(
      context,
      message: l10n.confirmDeleteWorkouts(keys.length),
      confirmLabel: l10n.deleteCountBtn(keys.length),
    );
    if (!confirmed) return;
    await db.deleteWorkouts(keys);
    if (mounted) _exitSelection();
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
    return ValueListenableBuilder(
        valueListenable: db.getListenable(),
        builder: (context, _, __) {
          final workouts = workoutDisplaysFrom(db.getWorkoutEntries());
          return PopScope(
            canPop: !_inSelectionMode,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _exitSelection();
            },
            child: Scaffold(
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
              appBar: _inSelectionMode
                  ? _buildSelectionAppBar(context, workouts.map((w) => w.key).toList())
                  : _buildDefaultAppBar(context, hasWorkouts: workouts.isNotEmpty),
              floatingActionButton: _inSelectionMode ? null : _buildAddWorkoutButton(context),
              body: ListView.builder(
                padding: EdgeInsets.only(bottom: 72),
                itemCount: workouts.length,
                itemBuilder: (context, index) {
                  final key = workouts[index].key;
                  return Padding(
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: WorkoutCard(
                        workout: workouts[index],
                        selectable: _inSelectionMode,
                        selected: _selected?.contains(key) ?? false,
                        onTap: () =>
                            _inSelectionMode ? _toggleSelected(key) : _goToWorkout(context, key),
                        onLongPress: _inSelectionMode ? null : () => _enterSelection(key),
                      ));
                },
              ),
            ),
          );
        });
  }

  AppBar _buildSelectionAppBar(BuildContext context, List<int> allKeys) {
    final l10n = AppLocalizations.of(context);
    final count = _selected!.length;
    final allSelected = count == allKeys.length;
    return AppBar(
      leading: IconButton(
        icon: Icon(Icons.close),
        tooltip: l10n.exitSelectionTooltip,
        onPressed: _exitSelection,
      ),
      title: Text(l10n.selectedCount(count)),
      actions: [
        Tooltip(
          message: allSelected ? l10n.clearSelectionTooltip : l10n.selectAllTooltip,
          child: Checkbox(
            tristate: true,
            value: allSelected ? true : (count == 0 ? false : null),
            onChanged: (_) => _toggleSelectAll(allKeys),
          ),
        ),
        IconButton(
          icon: Icon(Icons.delete),
          tooltip: l10n.deleteSelectedTooltip,
          onPressed: count == 0 ? null : () => _confirmAndDeleteSelected(context),
        ),
      ],
    );
  }

  Widget _buildAddWorkoutButton(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FloatingActionButton(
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
    );
  }

  AppBar _buildDefaultAppBar(BuildContext context, {required bool hasWorkouts}) {
    final l10n = AppLocalizations.of(context);
    return AppBar(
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
                case WorkoutCollectionAction.deleteWorkouts:
                  _enterSelection();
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
                    enabled: hasWorkouts,
                    child:
                        IconTextItem(icon: Icons.delete_sweep, text: l10n.deleteWorkoutsMenuItem),
                    value: WorkoutCollectionAction.deleteWorkouts,
                  )
                ]),
      ],
    );
  }
}
