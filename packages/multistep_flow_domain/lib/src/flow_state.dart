part of 'core.dart';

/// Where a flow is in its life.
sealed class FlowLifecycle {
  const FlowLifecycle(this.sessionId);

  /// Identifies one run of the flow, from start to clear. Empty when the flow
  /// is not initialized.
  final String sessionId;

  bool get isStarted => this is FlowStarted;

  @override
  bool operator ==(Object other) =>
      other is FlowLifecycle &&
      other.runtimeType == runtimeType &&
      other.sessionId == sessionId;

  @override
  int get hashCode => Object.hash(runtimeType, sessionId);

  @override
  String toString() => '$runtimeType($sessionId)';
}

final class FlowNotInitialized extends FlowLifecycle {
  const FlowNotInitialized() : super('');
}

final class FlowStarted extends FlowLifecycle {
  const FlowStarted(super.sessionId);
}

/// The flow is being cleared and waits for the running action to finish.
final class FlowClearing extends FlowLifecycle {
  const FlowClearing(super.sessionId);
}

/// How a run of a flow ended.
sealed class FlowOutcome {
  const FlowOutcome(this.sessionId);

  /// The session that ended.
  final String sessionId;
}

/// An action ended the flow with `ActionScope.end`.
final class FlowCompleted extends FlowOutcome {
  const FlowCompleted(super.sessionId, this.result);

  /// Whatever the ending action passed to `end`.
  final Object? result;

  @override
  String toString() => 'FlowCompleted($result)';
}

/// The flow was cleared with `MultiStepFlow.clear`.
final class FlowCancelled extends FlowOutcome {
  const FlowCancelled(super.sessionId);

  @override
  String toString() => 'FlowCancelled()';
}

/// An immutable snapshot of a started flow.
final class FlowState<T extends AnyStepType> {
  FlowState({
    required this.currentStep,
    required List<AnyStep> history,
    required this.lifecycle,
    this.currentAction,
    this.error,
  }) : history = List.unmodifiable(history);

  final AnyStep currentStep;

  /// The steps visited so far, oldest first. The last one is [currentStep].
  /// Always empty when the flow was created with `historyEnabled: false`.
  final List<AnyStep> history;

  final FlowLifecycle lifecycle;

  /// The action being performed right now, if any.
  final FlowAction<AnyStepType>? currentAction;

  /// The last controlled action failure. It stays until
  /// `MultiStepFlow.clearError` or `MultiStepFlow.retry` is called.
  final ActionError? error;

  /// The type of [currentStep], typed with the flow's step family so that a
  /// `switch` over it is exhaustive for sealed families.
  T get currentType => currentStep.type as T;

  bool get isAnyOperationInProgress => currentAction != null;

  /// Whether there is an earlier step in [history] to go back to.
  bool get canGoBack => history.length > 1;

  // Use the operations of `MultiStepFlow` and `ActionScope` to
  // change a flow.
  FlowState<T> _copyWith({
    AnyStep? currentStep,
    List<AnyStep>? history,
    FlowLifecycle? lifecycle,
    FlowAction<AnyStepType>? Function()? currentAction,
    ActionError? Function()? error,
  }) =>
      FlowState<T>(
        currentStep: currentStep ?? this.currentStep,
        history: history ?? this.history,
        lifecycle: lifecycle ?? this.lifecycle,
        currentAction:
            currentAction == null ? this.currentAction : currentAction(),
        error: error == null ? this.error : error(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FlowState &&
          currentStep == other.currentStep &&
          lifecycle == other.lifecycle &&
          identical(currentAction, other.currentAction) &&
          identical(error, other.error) &&
          _listEquals(history, other.history);

  @override
  int get hashCode => Object.hash(
        currentStep,
        lifecycle,
        currentAction,
        error,
        Object.hashAll(history),
      );

  @override
  String toString() => 'FlowState(currentStep: $currentStep, '
      'isAnyOperationInProgress: $isAnyOperationInProgress, '
      'lifecycle: $lifecycle, error: $error, '
      'history: [${history.map((step) => step.type.name).join(', ')}])';
}

bool _listEquals(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
