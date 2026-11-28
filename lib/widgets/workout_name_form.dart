import 'package:flutter/material.dart';
import 'package:count_up/gen/l10n/app_localizations.dart';

class WorkoutNameForm<T extends Object> extends StatefulWidget {
  final String initial;
  final String label;
  final String submitLabel;
  final List<String> existingNames;

  final Future<T?> Function(String) onSubmit;
  const WorkoutNameForm({
    super.key,
    required this.initial,
    required this.label,
    required this.submitLabel,
    required this.existingNames,
    required this.onSubmit,
  });
  @override
  State<WorkoutNameForm<T>> createState() => _WorkoutNameFormState<T>();
}

class _WorkoutNameFormState<T extends Object> extends State<WorkoutNameForm<T>> {
  static const double _buttonGap = 24;
  static const Duration _errorTransitionDuration = Duration(milliseconds: 170);
  static const Curve _errorTransitionCurve = Curves.fastOutSlowIn;
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  bool _saveFailed = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    // clear previous fail
    if (_saveFailed) setState(() => _saveFailed = false);

    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    T? result;
    try {
      result = await widget.onSubmit(_controller.text);
    } on Exception catch (e) {
      debugPrint('Error: Could not save workout name: $e');
    }
    if (!mounted) return;
    if (result == null) {
      setState(() {
        _saveFailed = true;
        _isSubmitting = false;
      });
    } else {
      Navigator.pop(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    return Form(
        key: _formKey,
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              // Smoothly resizes the dialog when the validation or save error appears.
              AnimatedSize(
                  duration: _errorTransitionDuration,
                  curve: _errorTransitionCurve,
                  alignment: Alignment.topCenter,
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _controller,
                          autofocus: true,
                          enableSuggestions: true,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          validator: (String? value) {
                            if (value == null || value.isEmpty) {
                              return l10n.nameRequired;
                            }
                            if (value != widget.initial && widget.existingNames.contains(value)) {
                              return l10n.workoutNameAlreadyInUse;
                            }
                            return null;
                          },
                          decoration: InputDecoration(
                            labelText: widget.label,
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: _errorTransitionDuration,
                          switchInCurve: _errorTransitionCurve,
                          switchOutCurve: _errorTransitionCurve,
                          transitionBuilder: (child, animation) => FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween(begin: const Offset(0, -0.25), end: Offset.zero)
                                  .animate(animation),
                              child: child,
                            ),
                          ),
                          child: _saveFailed
                              ? Padding(
                                  key: const ValueKey('saveFailed'),
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Row(children: [
                                    Icon(Icons.error_outline, size: 18, color: errorColor),
                                    const SizedBox(width: 6),
                                    Flexible(
                                        child: Text(l10n.saveFailedError,
                                            style: TextStyle(color: errorColor))),
                                  ]))
                              : const SizedBox.shrink(),
                        ),
                      ])),
              const SizedBox(height: _buttonGap),
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: Text(widget.submitLabel),
              )
            ]));
  }
}
