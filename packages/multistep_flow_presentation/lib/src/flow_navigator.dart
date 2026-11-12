import 'dart:async';

import 'package:flutter/material.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

/// Builds the screen for one entry of the flow history.
typedef FlowStepWidgetBuilder<T extends AnyStepType> = Widget Function(
  BuildContext context,
  T stepType,
);

/// Wraps a step screen into a [Page]. [key] must be passed on to the page.
typedef FlowPageBuilder<T extends AnyStepType> = Page<Object?> Function(
  BuildContext context,
  T stepType,
  LocalKey key,
  bool canPop,
  Widget child,
);

/// A nested [Navigator] whose page stack mirrors the history of [flow].
///
/// - A step appended to the history is pushed, a removed one is popped, so
///   transitions follow the direction the flow moved in.
/// - A step replaced by another version of the same type (new payload,
///   validation result, user input) does not touch the page stack.
/// - When the user pops a page (system back, back swipe, app bar back
///   button), [onBack] runs. The navigator shows the previous screen at once
///   and then follows whatever the flow decided: if the flow did not go back,
///   the popped screen comes back.
/// - While an action is in progress the user cannot pop.
/// - On the first step (and while the flow is not started) there is nothing
///   to go back to. Without [onExit] the pop reaches the enclosing navigator
///   (for example the go_router route hosting the flow) and the screen is
///   left. With [onExit] the pop is blocked and [onExit] runs instead, so you
///   can ask for confirmation and cancel the flow.
///
/// Do not wrap this widget in your own `PopScope` for that purpose: every
/// `PopScope` of a route is notified of a system back, also when the back was
/// consumed by going one step back.
///
/// A flow created with `historyEnabled: false` has a single page that is
/// replaced on every step change.
///
/// Step screens stay mounted while they are below the top of the stack. Each
/// should read its own step, for example with `FlowStepBuilder` or a BLoC
/// subscribed to `flow.steps(type)`.
class FlowNavigator<T extends AnyStepType> extends StatefulWidget {
  /// Mirrors [flow] directly. The simplest way to use the navigator.
  ///
  /// [onBack] defaults to going one step back in the flow locally. For a
  /// backend-driven flow pass `RemoteFlowDriver.back`.
  FlowNavigator({
    super.key,
    required MultiStepFlow<T> flow,
    required this.stepBuilder,
    FutureOr<void> Function()? onBack,
    this.onExit,
    this.pageBuilder,
    this.notStartedBuilder,
    this.observers = const [],
  })  : navigation = ObserveFlowNavigation<T>(flow),
        onBack = onBack ?? GoBackInFlow<T>(flow).call,
        _source = flow;

  /// Mirrors a flow through use cases, for apps whose presentation layer
  /// must not see the flow itself.
  const FlowNavigator.useCases({
    super.key,
    required this.navigation,
    required this.onBack,
    required this.stepBuilder,
    this.onExit,
    this.pageBuilder,
    this.notStartedBuilder,
    this.observers = const [],
  }) : _source = navigation;

  /// Tells which steps to show.
  final ObserveFlowNavigation<T> navigation;

  /// Identifies what is mirrored, to resubscribe only when it changes.
  final Object _source;

  final FlowStepWidgetBuilder<T> stepBuilder;

  /// Runs when the user pops the top page (system back, back swipe, app bar
  /// back button).
  final FutureOr<void> Function() onBack;

  /// Runs when the user tries to leave on the first step or before the flow
  /// started (system back or back swipe). When set, leaving is blocked and
  /// this callback decides what happens.
  final VoidCallback? onExit;

  /// Defaults to a [MaterialPage].
  final FlowPageBuilder<T>? pageBuilder;

  /// Shown while the flow is not started. Defaults to an empty box.
  final WidgetBuilder? notStartedBuilder;

  final List<NavigatorObserver> observers;

  @override
  State<FlowNavigator<T>> createState() => _FlowNavigatorState<T>();
}

class _FlowNavigatorState<T extends AnyStepType>
    extends State<FlowNavigator<T>> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<FlowNavigationState<T>>? _subscription;

  /// The step types shown as pages, bottom first.
  List<T> _stack = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(FlowNavigator<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._source != widget._source) {
      _subscription?.cancel();
      _subscribe();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _subscribe() {
    _apply(widget.navigation.current);
    _subscription = widget.navigation().listen((_) {
      // Always read the latest state: events are delivered asynchronously
      // and an older one must not undo an optimistic pop.
      if (mounted) setState(() => _apply(widget.navigation.current));
    });
  }

  void _apply(FlowNavigationState<T> state) {
    if (!_sameStack(state.stack, _stack)) _stack = state.stack;
    _busy = state.isBusy;
  }

  static bool _sameStack(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  LocalKey _keyOf(int index) => ValueKey<(int, T)>((index, _stack[index]));

  Future<void> _onDidRemovePage(Page<Object?> page) async {
    // Pages removed because the flow moved are no longer in the stack.
    if (_stack.isEmpty || page.key != _keyOf(_stack.length - 1)) return;

    // The user popped the top page: show the previous screen right away...
    setState(() => _stack = _stack.sublist(0, _stack.length - 1));
    await widget.onBack();
    // ...then follow what the flow actually did.
    if (mounted) setState(() => _apply(widget.navigation.current));
  }

  @override
  Widget build(BuildContext context) {
    // One PopScope decides what a system back means, so that going one step
    // back and leaving the flow can never both happen for the same gesture.
    return PopScope<Object?>(
      canPop: _stack.length <= 1 && widget.onExit == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_stack.length > 1) {
          _navigatorKey.currentState?.maybePop();
        } else {
          widget.onExit?.call();
        }
      },
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_stack.isEmpty) {
      return widget.notStartedBuilder?.call(context) ?? const SizedBox.shrink();
    }
    final canPop = !_busy;
    final pageBuilder = widget.pageBuilder ?? _materialPage;
    return Navigator(
      key: _navigatorKey,
      observers: widget.observers,
      onDidRemovePage: _onDidRemovePage,
      pages: [
        for (final (index, stepType) in _stack.indexed)
          pageBuilder(
            context,
            stepType,
            _keyOf(index),
            canPop,
            Builder(
              builder: (context) => widget.stepBuilder(context, stepType),
            ),
          ),
      ],
    );
  }

  Page<Object?> _materialPage(
    BuildContext context,
    T stepType,
    LocalKey key,
    bool canPop,
    Widget child,
  ) =>
      MaterialPage<Object?>(
        key: key,
        name: stepType.name,
        canPop: canPop,
        child: child,
      );
}
