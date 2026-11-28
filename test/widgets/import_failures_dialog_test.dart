import 'package:count_up/models/import_result.dart';
import 'package:count_up/widgets/import_failures_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_app.dart';

void main() {
  const failures = [
    FileImportFailure('broken.json', ImportInvalidJson()),
    FileImportFailure('unknown.json', ImportUnsupportedExerciseType('burpee')),
    FileImportFailure('long.json', ImportExerciseLimitExceeded(count: 54, limit: 50)),
  ];

  Future<void> pumpDialog(WidgetTester tester) async {
    await tester.pumpWidget(localizedApp(Builder(
      builder: (context) => TextButton(
        onPressed: () => ImportFailuresDialog.show(context, importedCount: 3, failures: failures),
        child: const Text('open'),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('lists each failed file with its reason', (tester) async {
    await pumpDialog(tester);

    expect(find.textContaining('Imported 3 of 6 workouts'), findsOneWidget);
    expect(find.text('broken.json'), findsOneWidget);
    expect(find.text('Invalid file format.'), findsOneWidget);
    expect(find.text('unknown.json'), findsOneWidget);
    expect(find.text('Unsupported exercise type: burpee'), findsOneWidget);
    expect(find.text('long.json'), findsOneWidget);
    expect(find.text('Too many exercises (max 50): 54'), findsOneWidget);
  });

  testWidgets('copies the report to the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await pumpDialog(tester);
    await tester.tap(find.text('Copy'));
    await tester.pump();

    expect(copied, contains('Imported 3 of 6 workouts'));
    expect(copied, contains('broken.json: Invalid file format.'));
    expect(copied, contains('unknown.json: Unsupported exercise type: burpee'));
    expect(copied, contains('long.json: Too many exercises (max 50): 54'));
    expect(find.text('Copied'), findsOneWidget);
  });

  testWidgets('closes when Close is tapped', (tester) async {
    await pumpDialog(tester);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(ImportFailuresDialog), findsNothing);
  });
}
