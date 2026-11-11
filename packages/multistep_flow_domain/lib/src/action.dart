part of 'core.dart';

/// A unit of work that moves a flow forward: call a service, then set the
/// next step, go back, restart or end the flow.
///
/// Actions are the only place where the current step and the history of a
/// flow can change, because the operations that change them exist only on
/// the [ActionScope] an action receives. A flow performs one action at a
/// time.
///
/// Report expected failures with [ActionScope.fail]. Anything else an action
/// throws is treated as a programming error.
///
/// Write an action that works with every flow as a generic class:
/// `class Cancel<T extends AnyStepType> extends FlowAction<T>`.
abstract class FlowAction<T extends AnyStepType> {
  const FlowAction();

  /// Creates an action from a function.
  factory FlowAction.inline(
    Future<void> Function(ActionScope<T> scope) body, {
    String? name,
    Set<AnyStepType>? supportedSteps,
  }) = _InlineAction<T>;

  /// The step types this action may be performed on, or `null` for any.
  ///
  /// `perform` rejects the action when the current step is of another type.
  /// This guards against a late tap that arrives after the step changed.
  Set<AnyStepType>? get supportedSteps => null;

  Future<void> perform(ActionScope<T> scope);

  @override
  String toString() => runtimeType.toString();
}

final class _InlineAction<T extends AnyStepType> extends FlowAction<T> {
  _InlineAction(this._body, {String? name, Set<AnyStepType>? supportedSteps})
      : _name = name,
        _supportedSteps = supportedSteps;

  final Future<void> Function(ActionScope<T> scope) _body;
  final String? _name;
  final Set<AnyStepType>? _supportedSteps;

  @override
  Set<AnyStepType>? get supportedSteps => _supportedSteps;

  @override
  Future<void> perform(ActionScope<T> scope) => _body(scope);

  @override
  String toString() => _name ?? 'InlineAction';
}

/// The result of `MultiStepFlow.perform`.
sealed class ActionResult {
  const ActionResult();

  bool get isCompleted => this is ActionCompleted;
}

/// The action ran to its end.
final class ActionCompleted extends ActionResult {
  const ActionCompleted(this.step);

  /// The current step after the action, or `null` when the action ended the
  /// flow.
  final AnyStep? step;

  @override
  String toString() => 'ActionCompleted($step)';
}

/// The action failed in a controlled way. The error is also available in the
/// flow state until it is cleared.
final class ActionFailed extends ActionResult {
  const ActionFailed(this.error);

  final ActionError error;

  @override
  String toString() => 'ActionFailed($error)';
}

/// The flow was cleared while the action was running. Whatever the action
/// did afterwards was discarded.
final class ActionCancelled extends ActionResult {
  const ActionCancelled();

  @override
  String toString() => 'ActionCancelled()';
}

/// The action was not started.
final class ActionRejected extends ActionResult {
  const ActionRejected(this.reason);

  final RejectionReason reason;

  @override
  String toString() => 'ActionRejected(${reason.name})';
}

enum RejectionReason {
  /// The flow is not started or is being cleared.
  flowNotStarted,

  /// Another action is still running. Actions are never queued.
  anotherActionInProgress,

  /// The current step is not one of the action's `supportedSteps`.
  stepNotSupported,
}
