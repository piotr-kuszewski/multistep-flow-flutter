import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

/// Rebuilds with the latest version of the step of [type] while it is the
/// current step of [flow].
///
/// When the flow moves on, the widget keeps showing the last version it saw,
/// which is what a screen needs while it animates out or sits lower in the
/// back stack. A lightweight alternative to a BLoC for simple screens.
class FlowStepBuilder<P, I, V> extends StatefulWidget {
  const FlowStepBuilder({
    super.key,
    required this.flow,
    required this.type,
    required this.builder,
  });

  final MultiStepFlow<AnyStepType> flow;
  final StepType<P, I, V> type;
  final Widget Function(BuildContext context, Step<P, I, V> step) builder;

  @override
  State<FlowStepBuilder<P, I, V>> createState() =>
      _FlowStepBuilderState<P, I, V>();
}

class _FlowStepBuilderState<P, I, V> extends State<FlowStepBuilder<P, I, V>> {
  StreamSubscription<Step<P, I, V>>? _subscription;
  Step<P, I, V>? _step;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(FlowStepBuilder<P, I, V> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flow != widget.flow || oldWidget.type != widget.type) {
      _subscription?.cancel();
      _subscribe();
    }
  }

  void _subscribe() {
    _step = widget.flow.stepOrNull(widget.type) ?? _step;
    _subscription = widget.flow.steps(widget.type).listen((step) {
      if (step != _step) setState(() => _step = step);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    return step == null
        ? const SizedBox.shrink()
        : widget.builder(context, step);
  }
}
