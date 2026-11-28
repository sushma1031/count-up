import 'dart:async';

import 'package:count_up/widgets/workout_name_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_app.dart';

void main() {
  testWidgets('rejects an empty name', (tester) async {
    final form = _FormHarness();
    await form.pump(tester);

    await _submit(tester, '');

    expect(find.text('Please enter a name'), findsOneWidget);
    expect(form.submitted, isEmpty);
    expect(find.byType(WorkoutNameForm<String>), findsOneWidget);
  });

  testWidgets('rejects a name already in use', (tester) async {
    final form = _FormHarness();
    await form.pump(tester);

    await _submit(tester, 'Legs');

    expect(find.text('Name already in use'), findsOneWidget);
    expect(form.submitted, isEmpty);
  });

  testWidgets('allows preserving the initial name even though it is in use', (tester) async {
    final form = _FormHarness(initial: 'Abs');
    await form.pump(tester);

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(form.submitted, ['Abs']);
  });

  testWidgets('submits a new name and closes with the onSubmit result', (tester) async {
    final form = _FormHarness();
    await form.pump(tester);

    await _submit(tester, 'Core');

    expect(form.submitted, ['Core']);
    expect(form.dialogResult, 'result:Core');
    expect(find.byType(WorkoutNameForm<String>), findsNothing);
  });

  testWidgets('stays open with an error when saving fails, and retries on submit', (tester) async {
    final form = _FormHarness(failSave: true);
    await form.pump(tester);

    await _submit(tester, 'Core');

    expect(find.text('Could not save. Please try again.'), findsOneWidget);
    expect(find.byType(WorkoutNameForm<String>), findsOneWidget);
    expect(form.dialogResult, isNull);

    form.failSave = false;
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(form.submitted, ['Core', 'Core']);
    expect(form.dialogResult, 'result:Core');
    expect(find.byType(WorkoutNameForm<String>), findsNothing);
  });

  testWidgets('keeps the save error while editing and clears it on the next submit',
      (tester) async {
    final form = _FormHarness(failSave: true);
    await form.pump(tester);

    await _submit(tester, 'Core');
    await tester.enterText(find.byType(TextFormField), '');
    await tester.pumpAndSettle();

    expect(find.text('Could not save. Please try again.'), findsOneWidget);

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(find.text('Could not save. Please try again.'), findsNothing);
    expect(find.text('Please enter a name'), findsOneWidget);
  });

  testWidgets('disable repeated submits while a save is in progress', (tester) async {
    final form = _FormHarness(pendingSave: Completer<void>());
    await form.pump(tester);

    await tester.enterText(find.byType(TextFormField), 'Core');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.text('Submit'));
    await tester.pump();

    expect(form.submitted, ['Core']);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    form.pendingSave!.complete();
    await tester.pumpAndSettle();
    expect(form.dialogResult, 'result:Core');
  });
}

class _FormHarness {
  final String initial;
  bool failSave;
  final Completer<void>? pendingSave;
  final submitted = <String>[];
  Object? dialogResult;

  _FormHarness({this.initial = '', this.failSave = false, this.pendingSave});

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(localizedApp(const SizedBox()));
    showDialog<String>(
      context: tester.element(find.byType(SizedBox)),
      builder: (_) => AlertDialog(
        content: WorkoutNameForm<String>(
          initial: initial,
          label: 'Name',
          submitLabel: 'Submit',
          existingNames: const ['Abs', 'Legs'],
          onSubmit: (name) async {
            submitted.add(name);
            await pendingSave?.future;
            return failSave ? null : 'result:$name';
          },
        ),
      ),
    ).then((result) => dialogResult = result);
    await tester.pumpAndSettle();
  }
}

Future<void> _submit(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextFormField), name);
  await tester.tap(find.text('Submit'));
  await tester.pumpAndSettle();
}
