import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A text field whose controller is created once from [initialText].
///
/// The flow state changes on every keystroke, but the controller is never
/// rebuilt from it, so the cursor and the focus stay where the user put them.
class StepTextField extends StatefulWidget {
  const StepTextField({
    super.key,
    required this.initialText,
    required this.label,
    required this.onChanged,
    this.errorText,
    this.enabled = true,
    this.obscureText = false,
    this.keyboardType,
    this.inputFormatters,
    this.autofocus = false,
    this.onSubmitted,
  });

  final String initialText;
  final String label;
  final ValueChanged<String> onChanged;
  final String? errorText;
  final bool enabled;
  final bool obscureText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  State<StepTextField> createState() => _StepTextFieldState();
}

class _StepTextFieldState extends State<StepTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    enabled: widget.enabled,
    autofocus: widget.autofocus,
    obscureText: widget.obscureText,
    keyboardType: widget.keyboardType,
    inputFormatters: widget.inputFormatters,
    textInputAction: TextInputAction.done,
    onChanged: widget.onChanged,
    onSubmitted: (_) => widget.onSubmitted?.call(),
    decoration: InputDecoration(
      labelText: widget.label,
      errorText: widget.errorText,
      border: const OutlineInputBorder(),
    ),
  );
}
