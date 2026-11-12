/// Ready-made use cases over a flow.
///
/// They let a feature keep its flow inside the domain layer: presentation
/// code receives these use cases (usually as small feature-specific
/// subclasses) and never touches `MultiStepFlow` itself.
///
/// ```dart
/// // feature domain
/// class ObserveName extends ObserveStep<void, String, NameError?> {
///   ObserveName(OnboardingFlow flow) : super(flow, const EnterName());
/// }
/// class UpdateName extends UpdateStepInput<void, String, NameError?> {
///   UpdateName(OnboardingFlow flow) : super(flow, const EnterName());
/// }
/// ```
library;

import 'dart:async';

import 'core.dart';

/// What a step screen needs to render itself.
final class StepSnapshot<P, I, V> {
  const StepSnapshot({
    required this.step,
    required this.isCurrent,
    required this.isBusy,
  });

  /// The latest version of the step.
  final Step<P, I, V> step;

  /// `false` once the flow moved to another step, for example while the
  /// screen animates out or sits lower in the back stack.
  final bool isCurrent;

  /// An action of the flow is in progress.
  final bool isBusy;

  P get payload => step.payload;
  I get userInput => step.userInput;
  V get validationResult => step.validationResult;

  /// Whether the screen should accept input: it shows the current step and
  /// no action is running.
  bool get isEnabled => isCurrent && !isBusy;

  @override
  bool operator ==(Object other) =>
      other is StepSnapshot &&
      other.step == step &&
      other.isCurrent == isCurrent &&
      other.isBusy == isBusy;

  @override
  int get hashCode => Object.hash(step, isCurrent, isBusy);

  @override
  String toString() =>
      'StepSnapshot($step, isCurrent: $isCurrent, isBusy: $isBusy)';
}

/// Observes the step of one type: its latest version, whether it is the
/// current step and whether the flow is busy.
///
/// When the flow moves on, the last seen version keeps being reported with
/// `isCurrent: false`.
class ObserveStep<P, I, V> {
  ObserveStep(MultiStepFlow<AnyStepType> flow, this.type) : _flow = flow;

  final MultiStepFlow<AnyStepType> _flow;
  final StepType<P, I, V> type;

  /// The snapshot right now. Throws [StateError] when the flow is not
  /// started or has not reached a step of [type] yet.
  StepSnapshot<P, I, V> get current => _read(null);

  /// [current] followed by every change.
  Stream<StepSnapshot<P, I, V>> call() {
    StepSnapshot<P, I, V>? last;
    return _flow.stateChanges.map((_) => last = _read(last)).distinct();
  }

  StepSnapshot<P, I, V> _read(StepSnapshot<P, I, V>? previous) {
    final flowState = _flow.stateOrNull;
    final step = flowState == null ? null : type.of(flowState.currentStep);
    if (step != null) {
      return StepSnapshot(
        step: step,
        isCurrent: true,
        isBusy: flowState!.isAnyOperationInProgress,
      );
    }
    if (previous != null) {
      return StepSnapshot(step: previous.step, isCurrent: false, isBusy: false);
    }
    if (flowState != null) {
      for (final earlier in flowState.history.reversed) {
        final typed = type.of(earlier);
        if (typed != null) {
          return StepSnapshot(step: typed, isCurrent: false, isBusy: false);
        }
      }
    }
    throw StateError('The flow has not reached a step of type $type.');
  }
}

/// Replaces the user input of the step of one type and runs its validator.
///
/// Does nothing when that step is not the current one or an action is in
/// progress, so late UI events are harmless.
class UpdateStepInput<P, I, V> {
  UpdateStepInput(MultiStepFlow<AnyStepType> flow, this.type) : _flow = flow;

  final MultiStepFlow<AnyStepType> _flow;
  final StepType<P, I, V> type;

  void call(I Function(I current) mutator) {
    _flow.whenStep(type, (_) => _flow.updateUserInput(type, mutator));
  }
}

/// The flow-wide state a host screen reacts to.
final class FlowStatus {
  const FlowStatus({
    this.isStarted = false,
    this.isBusy = false,
    this.error,
    this.outcome,
  });

  final bool isStarted;

  /// An action of the flow is in progress.
  final bool isBusy;

  /// The last failed action, until it is retried or dismissed.
  final ActionError? error;

  /// How the last run ended; reset when the flow starts again.
  final FlowOutcome? outcome;

  @override
  bool operator ==(Object other) =>
      other is FlowStatus &&
      other.isStarted == isStarted &&
      other.isBusy == isBusy &&
      identical(other.error, error) &&
      identical(other.outcome, outcome);

  @override
  int get hashCode => Object.hash(isStarted, isBusy, error, outcome);

  @override
  String toString() => 'FlowStatus(isStarted: $isStarted, isBusy: $isBusy, '
      'error: $error, outcome: $outcome)';
}

/// Observes the flow-wide status: started, busy, last error, outcome.
class ObserveFlowStatus {
  ObserveFlowStatus(MultiStepFlow<AnyStepType> flow) : _flow = flow;

  final MultiStepFlow<AnyStepType> _flow;

  FlowStatus get current => _read(null);

  /// [current] followed by every change.
  Stream<FlowStatus> call() => Stream<FlowStatus>.multi((controller) {
        FlowOutcome? outcome;
        final states = _flow.stateChanges.listen((_) {
          // Judge by the flow as it is now: events arrive late, and one from
          // before the end must not wipe the outcome.
          if (_flow.stateOrNull != null) outcome = null;
          controller.add(_read(outcome));
        });
        final outcomes = _flow.outcomes.listen((ended) {
          outcome = ended;
          controller.add(_read(outcome));
        });
        controller.onCancel = () async {
          await states.cancel();
          await outcomes.cancel();
        };
      }).distinct();

  FlowStatus _read(FlowOutcome? outcome) {
    final flowState = _flow.stateOrNull;
    return FlowStatus(
      isStarted: flowState != null,
      isBusy: flowState?.isAnyOperationInProgress ?? false,
      error: flowState?.error,
      outcome: flowState == null ? outcome : null,
    );
  }
}

/// Performs the failed action of the flow again, with the same transaction
/// id. Returns `null` when there is no error that allows a retry.
class RetryFlowAction {
  RetryFlowAction(MultiStepFlow<AnyStepType> flow) : _flow = flow;

  final MultiStepFlow<AnyStepType> _flow;

  Future<ActionResult?> call() async {
    final error = _flow.stateOrNull?.error;
    if (error == null || !error.retryAllowed) return null;
    return _flow.retry();
  }
}

/// Removes the recorded error from the flow.
class DismissFlowError {
  DismissFlowError(MultiStepFlow<AnyStepType> flow) : _flow = flow;

  final MultiStepFlow<AnyStepType> _flow;

  /// Pass the error that was shown as [only] to leave a newer error
  /// untouched, e.g. when a snack bar of an older error closes late.
  void call([ActionError? only]) {
    final error = _flow.stateOrNull?.error;
    if (error == null) return;
    if (only != null && !identical(only, error)) return;
    _flow.clearError();
  }
}

/// What a navigator needs to mirror a flow.
final class FlowNavigationState<T extends AnyStepType> {
  FlowNavigationState({required List<T> stack, required this.isBusy})
      : stack = List.unmodifiable(stack);

  /// The step types to show as pages, bottom first; empty while the flow is
  /// not started. A flow without history has a single entry.
  final List<T> stack;
  final bool isBusy;

  bool get isStarted => stack.isNotEmpty;

  @override
  bool operator ==(Object other) {
    if (other is! FlowNavigationState || other.isBusy != isBusy) return false;
    if (other.stack.length != stack.length) return false;
    for (var i = 0; i < stack.length; i++) {
      if (other.stack[i] != stack[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(isBusy, Object.hashAll(stack));

  @override
  String toString() => 'FlowNavigationState($stack, isBusy: $isBusy)';
}

/// Observes which steps a navigator should show for a flow.
class ObserveFlowNavigation<T extends AnyStepType> {
  ObserveFlowNavigation(MultiStepFlow<T> flow) : _flow = flow;

  final MultiStepFlow<T> _flow;

  FlowNavigationState<T> get current {
    final state = _flow.stateOrNull;
    if (state == null) return FlowNavigationState<T>(stack: [], isBusy: false);
    return FlowNavigationState<T>(
      stack: _flow.historyEnabled
          ? [for (final step in state.history) step.type as T]
          : [state.currentType],
      isBusy: state.isAnyOperationInProgress,
    );
  }

  /// [current] followed by every change.
  Stream<FlowNavigationState<T>> call() =>
      _flow.stateChanges.map((_) => current).distinct();
}

/// Goes one step back in the history of a flow, locally.
///
/// For a backend-driven flow use `RemoteFlowDriver.back` instead.
class GoBackInFlow<T extends AnyStepType> {
  GoBackInFlow(MultiStepFlow<T> flow) : _flow = flow;

  final MultiStepFlow<T> _flow;

  Future<ActionResult> call() => _flow.run(
        (scope) async {
          if (scope.state.canGoBack) scope.goBack();
        },
        name: 'GoBack',
      );
}
