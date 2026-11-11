import 'package:flutter/material.dart';

/// The frame shared by all step screens: a title, a scrollable body and a
/// fixed action area. The first step shows a close button; later steps get
/// the back button of the navigator.
class StepScaffold extends StatelessWidget {
  const StepScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.action,
    this.onClose,
  });

  final String title;
  final Widget body;
  final Widget action;

  /// Shown as a close button when not null (first step only).
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      leading: onClose == null
          ? null
          : IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Close',
              onPressed: onClose,
            ),
    ),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: SingleChildScrollView(child: body)),
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    ),
  );
}
