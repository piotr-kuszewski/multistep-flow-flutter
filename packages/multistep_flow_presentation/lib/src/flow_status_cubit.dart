import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

/// The flow-wide state a host screen reacts to.
final class FlowStatus {
  const FlowStatus({
    this.isStarted = false,
    this.isStarting = false,
    this.startError,
    this.isBusy = false,
    this.error,
    this.outcome,
  });

  final bool isStarted;

  /// [FlowStatusCubit.start] is running, for example the first backend call.
  final bool isStarting;

  /// What [FlowStatusCubit.start] failed with. There is no flow yet that
  /// could hold this error, so it is kept here until the next start.
  final Object? startError;

  /// An action of the flow is in progress.
  final bool isBusy;

  /// The last failed action. Show it, then call
  /// [FlowStatusCubit.retry] or [FlowStatusCubit.dismissError].
  final ActionError? error;

  /// Set when a run of the flow ended; reset when the flow starts again.
  final FlowOutcome? outcome;

  @override
  bool operator ==(Object other) =>
      other is FlowStatus &&
      other.isStarted == isStarted &&
      other.isStarting == isStarting &&
      identical(other.startError, startError) &&
      other.isBusy == isBusy &&
      identical(other.error, error) &&
      identical(other.outcome, outcome);

  @override
  int get hashCode =>
      Object.hash(isStarted, isStarting, startError, isBusy, error, outcome);

  @override
  String toString() => 'FlowStatus(isStarted: $isStarted, '
      'isStarting: $isStarting, startError: $startError, isBusy: $isBusy, '
      'error: $error, outcome: $outcome)';
}

/// Mirrors the flow-wide status of [flow]: started, busy, the last error and
/// how the flow ended. Use one per flow screen to show errors and to leave
/// the screen when the flow is over.
///
/// Extend it to add the flow's own commands (for example cancel).
class FlowStatusCubit extends Cubit<FlowStatus> {
  FlowStatusCubit(MultiStepFlow<AnyStepType> flow)
      : _flow = flow,
        super(_read(flow)) {
    _states = flow.stateChanges.listen((_) => _sync());
    _outcomes = flow.outcomes.listen((outcome) {
      _outcome = outcome;
      _sync();
    });
  }

  final MultiStepFlow<AnyStepType> _flow;
  late final StreamSubscription<Object?> _states;
  late final StreamSubscription<FlowOutcome> _outcomes;

  Future<void> Function()? _starter;
  bool _isStarting = false;
  Object? _startError;
  FlowOutcome? _outcome;

  /// Starts the flow with [starter] (for example `driver.start` or a use
  /// case calling `flow.start`) and tracks it in [FlowStatus.isStarting] and
  /// [FlowStatus.startError]. A failed start can be repeated with [retry].
  ///
  /// Ignored while a start is running or the flow is started.
  Future<void> start(Future<void> Function() starter) async {
    if (_isStarting || _flow.stateOrNull != null) return;
    _starter = starter;
    _isStarting = true;
    _startError = null;
    _outcome = null;
    _sync();
    try {
      await starter();
    } catch (error) {
      _startError = error;
    } finally {
      _isStarting = false;
      _sync();
    }
  }

  /// Tries again: repeats a failed [start], or performs the failed action of
  /// the flow again. Returns the action's result, or `null` when a start was
  /// repeated or there is nothing that allows a retry.
  Future<ActionResult?> retry() async {
    final starter = _starter;
    if (_startError != null && starter != null) {
      await start(starter);
      return null;
    }
    final error = _flow.stateOrNull?.error;
    if (error == null || !error.retryAllowed) return null;
    return _flow.retry();
  }

  /// Removes the error from the flow. Pass the error that was shown as
  /// [only] to leave a newer error untouched, e.g. when a snack bar of an
  /// older error closes late.
  void dismissError([ActionError? only]) {
    final error = _flow.stateOrNull?.error;
    if (error == null) return;
    if (only != null && !identical(only, error)) return;
    _flow.clearError();
  }

  void _sync() {
    if (isClosed) return;
    if (_flow.stateOrNull != null) _outcome = null;
    emit(_read(_flow,
        isStarting: _isStarting, startError: _startError, outcome: _outcome));
  }

  static FlowStatus _read(
    MultiStepFlow<AnyStepType> flow, {
    bool isStarting = false,
    Object? startError,
    FlowOutcome? outcome,
  }) {
    final flowState = flow.stateOrNull;
    return FlowStatus(
      isStarted: flowState != null,
      isStarting: isStarting,
      startError: startError,
      isBusy: flowState?.isAnyOperationInProgress ?? false,
      error: flowState?.error,
      outcome: outcome,
    );
  }

  @override
  Future<void> close() async {
    await _states.cancel();
    await _outcomes.cancel();
    return super.close();
  }
}
