import 'dart:math';

import 'package:count_up/models/exercise.dart';
import 'package:count_up/models/workout.dart';
import 'package:count_up/state/settings_provider.dart';
import 'package:count_up/utils/workout_constants.dart';
import 'package:count_up/widgets/break_item.dart';
import 'package:count_up/widgets/break_sheet.dart';
import 'package:count_up/widgets/exercise_item.dart';
import 'package:count_up/widgets/exercise_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:count_up/utils/assets.dart';
import 'package:flutter/semantics.dart';
import 'package:count_up/gen/l10n/app_localizations.dart';

class EditExercisesScreen extends StatefulWidget {
  final int workoutKey;
  final List<Exercise> exercises;

  /// When null, it uses the global default.
  final int? breakSeconds;
  final Future<Workout?> Function(int key,
      {required List<Exercise> exercises, required int? breakSeconds}) updateWorkout;
  final Future<bool> Function() onPop;
  final bool initiallyOpenSheet;
  const EditExercisesScreen(
      {super.key,
      required this.updateWorkout,
      required this.onPop,
      required this.workoutKey,
      required this.exercises,
      required this.breakSeconds,
      this.initiallyOpenSheet = false});

  @override
  State<EditExercisesScreen> createState() => _EditExercisesScreenState();
}

class _EditExercisesScreenState extends State<EditExercisesScreen> {
  late final List<Exercise> _exercises = List.of(widget.exercises);
  late int? _breakSeconds = widget.breakSeconds;
  bool _isSaving = false;

  bool get _hasChanges =>
      !listEquals(widget.exercises, _exercises) || _breakSeconds != widget.breakSeconds;

  @override
  void initState() {
    super.initState();
    if (widget.initiallyOpenSheet) WidgetsBinding.instance.addPostFrameCallback((_) => _add());
  }

  void _showSnackBar(SnackBar snackBar) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    if (_exercises.length >= maxExercisesPerWorkout) {
      _showSnackBar(
          SnackBar(content: Text(l10n.workoutExerciseLimitError(maxExercisesPerWorkout))));
      return;
    }
    final exercise = await showExerciseSheet(context);
    if (exercise == null || !mounted) return;
    setState(() => _exercises.add(exercise));
  }

  Future<void> _edit(int index) async {
    final exercise = await showExerciseSheet(context, initial: _exercises[index]);
    if (exercise == null || !mounted) return;
    setState(() => _exercises[index] = exercise);
  }

  void _delete(int index) {
    final l10n = AppLocalizations.of(context);
    final removed = _exercises[index];
    setState(() => _exercises.removeAt(index));
    _showSnackBar(SnackBar(
      content: Text(l10n.exerciseDeletedMessage(removed.name)),
      action: SnackBarAction(
        label: l10n.undoBtn,
        onPressed: () {
          if (!mounted) return;
          setState(() => _exercises.insert(min(index, _exercises.length), removed));
        },
      ),
    ));
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) newIndex -= 1;
      _exercises.insert(newIndex, _exercises.removeAt(oldIndex));
    });
  }

  Future<void> _save() async {
    if (!_hasChanges) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = true);
    Workout? saved;
    try {
      saved = await widget.updateWorkout(widget.workoutKey,
          exercises: List.of(_exercises), breakSeconds: _breakSeconds);
    } on Exception catch (e) {
      debugPrint('Error: Could not save exercises: $e');
    }
    if (!mounted) return;
    if (saved == null) {
      setState(() => _isSaving = false);
      _showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).saveFailedError)));
      return;
    }
    Navigator.of(context).pop();
  }

  void _onPopInvoked(bool didPop, Object? result) async {
    if (didPop) {
      // Otherwise an Undo snackbar would outlive this screen.
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      return;
    }
    if (await widget.onPop() && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  Widget _buildRow(BuildContext context, int index) {
    final l10n = AppLocalizations.of(context);
    final exercise = _exercises[index];
    return Dismissible(
      key: ObjectKey(exercise),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(index),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: Theme.of(context).colorScheme.error,
        child: Icon(Icons.delete, color: Theme.of(context).colorScheme.onError),
      ),
      // Since swiping isn't available to screen readers, expose delete as an action.
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: l10n.deleteExerciseAction): () => _delete(index),
        },
        child: ListTile(
          titleAlignment: ListTileTitleAlignment.center,
          leading: Text('${index + 1}.', style: const TextStyle(fontSize: 16)),
          minLeadingWidth: 24,
          title: ExerciseItem(exercise: exercise, truncate: true),
          trailing: ReorderableDragStartListener(
            index: index,
            child: Icon(Icons.drag_handle, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          onTap: () => _edit(index),
        ),
      ),
    );
  }

  int get _defaultBreakSeconds => SettingsProvider.of(context).breakDurationSeconds;

  Future<void> _editBreak() async {
    final result = await showBreakSheet(
      context,
      seconds: _breakSeconds,
      defaultSeconds: _defaultBreakSeconds,
    );
    if (result == null || !mounted) return;
    setState(() => _breakSeconds = result.seconds);
  }

  Widget _breakRow(BuildContext context) {
    return ListTile(
      titleAlignment: ListTileTitleAlignment.center,
      leading: const BreakIcon(),
      title: BreakItem(
        seconds: _breakSeconds ?? _defaultBreakSeconds,
        isDefault: _breakSeconds == null,
      ),
      onTap: _editBreak,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
        canPop: !_hasChanges,
        onPopInvokedWithResult: _onPopInvoked,
        child: Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
          appBar: AppBar(
            leading: CloseButton(onPressed: () => Navigator.of(context).pop()),
            title: Text(l10n.editExercisesTitle,
                style: TextStyle(fontFamily: Assets.fontEthosNova, fontWeight: FontWeight.bold)),
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FilledButton(
                    style: FilledButton.styleFrom(visualDensity: VisualDensity(vertical: -1)),
                    onPressed: _isSaving ? null : _save,
                    child: Text(l10n.saveBtn),
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: l10n.addExerciseTooltip,
            onPressed: _add,
            child: Icon(Icons.add),
          ),
          body: SafeArea(
              child: Padding(
            padding: EdgeInsets.all(16),
            child: _exercises.isEmpty
                ? Center(child: Text(l10n.noExercisesHint))
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.only(bottom: 80),
                    header: _exercises.length > 1 ? _breakRow(context) : null,
                    itemCount: _exercises.length,
                    itemBuilder: _buildRow,
                    onReorder: _reorder,
                  ),
          )),
        ));
  }
}
