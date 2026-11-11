import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

/// Gives a running flow its own get_it scope.
///
/// [register] runs when the widget is inserted, before the first build of
/// [child], so everything the flow needs can be resolved by the widgets below.
/// When the widget is disposed the scope is dropped, which runs the `dispose`
/// callbacks of its registrations (the flow clears itself).
class FlowScope extends StatefulWidget {
  const FlowScope({
    super.key,
    required this.name,
    required this.register,
    required this.child,
    this.getIt,
  });

  final String name;
  final void Function(GetIt getIt) register;
  final Widget child;

  /// Defaults to `GetIt.I`.
  final GetIt? getIt;

  @override
  State<FlowScope> createState() => _FlowScopeState();
}

class _FlowScopeState extends State<FlowScope> {
  late final GetIt _getIt = widget.getIt ?? GetIt.I;

  @override
  void initState() {
    super.initState();
    _getIt.pushNewScope(scopeName: widget.name, init: widget.register);
  }

  @override
  void dispose() {
    if (_getIt.hasScope(widget.name)) _getIt.dropScope(widget.name);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
