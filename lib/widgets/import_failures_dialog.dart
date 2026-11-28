import 'package:count_up/gen/l10n/app_localizations.dart';
import 'package:count_up/models/import_result.dart';
import 'package:count_up/utils/error_formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ImportFailuresDialog extends StatelessWidget {
  final int importedCount;
  final List<FileImportFailure> failures;

  const ImportFailuresDialog({super.key, required this.importedCount, required this.failures});

  static Future<void> show(BuildContext context,
      {required int importedCount, required List<FileImportFailure> failures}) {
    return showDialog<void>(
      context: context,
      builder: (context) => ImportFailuresDialog(importedCount: importedCount, failures: failures),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = importedCount + failures.length;
    final summary = l10n.importBulkFailuresMessage(importedCount, total);
    final reasons = [for (final f in failures) importErrorMessage(context, f.reason)];
    final copyText = [
      summary,
      for (var i = 0; i < failures.length; i++) '${failures[i].fileName}: ${reasons[i]}',
    ].join('\n');
    const bold = TextStyle(fontWeight: FontWeight.bold);

    return AlertDialog(
      title: Text(l10n.importBulkFailuresTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(summary),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: failures.length,
                separatorBuilder: (_, __) => const Divider(height: 16),
                itemBuilder: (context, i) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(failures[i].fileName, style: bold),
                    Text(reasons[i],
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        _CopyButton(text: copyText, labelStyle: bold),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.closeBtn, style: bold),
        ),
      ],
    );
  }
}

class _CopyButton extends StatefulWidget {
  final String text;
  final TextStyle labelStyle;

  const _CopyButton({required this.text, required this.labelStyle});

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextButton.icon(
      onPressed: _copy,
      icon: Icon(_copied ? Icons.check : Icons.copy),
      label: Text(_copied ? l10n.copiedBtn : l10n.copyBtn, style: widget.labelStyle),
    );
  }
}
