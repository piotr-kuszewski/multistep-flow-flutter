import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

/// What a step screen needs to render itself.
final class FlowStepState<P, I, V> {
  const FlowStepState({
    required this.step,
    required this.isCurrent,
    required this.isBusy,
  });

  /// The latest version of the step this screen shows.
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
      other is FlowStepState &&
      other.step == step &&
      other.isCurrent == isCurrent &&
      other.isBusy == isBusy;

  @override
  int get hashCode => Object.hash(step, isCurrent, isBusy);

  @override
  String toString() =>
      'FlowStepState($step, isCurrent: $isCurrent, isBusy: $isBusy)';
}

/// The base cubit of one step screen. The flow stays the single source of
/// truth; the cubit mirrors the step of [type] and forwards input to it.
///
/// Create it when the screen of the step is built, that is while the step is
/// the current one or part of the history.
///
/// ```dart
/// class EnterNameCubit extends FlowStepCubit<void, String, NameError?> {
///   EnterNameCubit(this._flow, this._next)
///       : super(flow: _flow, type: const EnterName());
///
///   final OnboardingFlow _flow;
///   final ContinueOnboarding _next;
///
///   void nameChanged(String value) => updateInput((_) => value);
///   Future<void> continuePressed() => act(() => _flow.perform(_next));
/// }
/// ```
class FlowStepCubit<P, I, V> extends Cubit<FlowStepState<P, I, V>> {
  FlowStepCubit({
    required MultiStepFlow<AnyStepType> flow,
    required this.type,
  })  : _flow = flow,
        super(_read(flow, type, null)) {
    _subscription = flow.stateChanges.listen((_) => _sync());
  }

  final MultiStepFlow<AnyStepType> _flow;
  final StepType<P, I, V> type;
  late final StreamSubscription<Object?> _subscription;

  /// Replaces the user input of the step and runs its validator. Ignored
  /// when the step is not current or an action is in progress.
  void updateInput(I Function(I current) mutator) {
    _flow.whenStep(type, (_) => _flow.updateUserInput(type, mutator));
    _sync();
  }

  /// Runs [body] (typically `flow.perform(...)` or `driver.submit()`) only
  /// when the step is current and no action is in progress, which makes
  /// double taps and late taps harmless. Returns `null` when skipped.
  Future<R?> act<R>(Future<R> Function() body) async {
    if (_flow.whenStep(type, (_) => true) != true) return null;
    final result = await body();
    _sync();
    return result;
  }

  void _sync() {
    if (!isClosed) emit(_read(_flow, type, state));
  }

  static FlowStepState<P, I, V> _read<P, I, V>(
    MultiStepFlow<AnyStepType> flow,
    StepType<P, I, V> type,
    FlowStepState<P, I, V>? previous,
  ) {
    final flowState = flow.stateOrNull;
    final current = flowState == null ? null : type.of(flowState.currentStep);
    if (current != null) {
      return FlowStepState(
        step: current,
        isCurrent: true,
        isBusy: flowState!.isAnyOperationInProgress,
      );
    }
    if (previous != null) {
      return FlowStepState(
          step: previous.step, isCurrent: false, isBusy: false);
    }
    if (flowState == null) {
      throw StateError(
          'FlowStepCubit for $type was created while the flow is not started.');
    }
    return FlowStepState(
      step: flow.stepFromHistory(type),
      isCurrent: false,
      isBusy: false,
    );
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
