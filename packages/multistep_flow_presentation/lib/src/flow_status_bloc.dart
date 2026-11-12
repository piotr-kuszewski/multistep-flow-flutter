import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

/// The base class of the events of a flow screen's bloc. Extend it for the
/// flow's own events, for example leaving the flow.
abstract class FlowStatusEvent {
  const FlowStatusEvent();
}

/// Start the flow. Ignored while a start is running or the flow is started.
final class FlowStartRequested extends FlowStatusEvent {
  const FlowStartRequested();
}

/// Try again: repeats a failed start, or performs the failed action again.
final class FlowRetryRequested extends FlowStatusEvent {
  const FlowRetryRequested();
}

/// Remove the error from the flow. Pass the error that was shown to leave a
/// newer error untouched.
final class FlowErrorDismissed extends FlowStatusEvent {
  const FlowErrorDismissed([this.error]);

  final ActionError? error;
}

final class _StatusChanged extends FlowStatusEvent {
  const _StatusChanged(this.status);

  final FlowStatus status;
}

/// The flow-wide state a host screen reacts to.
final class FlowStatusState {
  const FlowStatusState({
    this.isStarted = false,
    this.isStarting = false,
    this.startError,
    this.isBusy = false,
    this.error,
    this.outcome,
  });

  final bool isStarted;

  /// The start is running, for example the first backend call.
  final bool isStarting;

  /// What the start failed with. There is no flow yet that could hold this
  /// error, so it is kept here until the next start.
  final Object? startError;

  /// An action of the flow is in progress.
  final bool isBusy;

  /// The last failed action. Show it, then add [FlowRetryRequested] or
  /// [FlowErrorDismissed].
  final ActionError? error;

  /// Set when a run of the flow ended; reset when the flow starts again.
  final FlowOutcome? outcome;

  @override
  bool operator ==(Object other) =>
      other is FlowStatusState &&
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
  String toString() => 'FlowStatusState(isStarted: $isStarted, '
      'isStarting: $isStarting, startError: $startError, isBusy: $isBusy, '
      'error: $error, outcome: $outcome)';
}

/// The bloc of a flow screen: starts the flow, mirrors its status, retries
/// and dismisses errors. One per flow screen.
///
/// It reaches the flow only through use cases. [start] is the feature's own
/// start use case (for a backend-driven flow, the one calling
/// `RemoteFlowDriver.start`).
///
/// Extend it to handle the flow's own events:
///
/// ```dart
/// final class CardRequestLeft extends FlowStatusEvent {
///   const CardRequestLeft();
/// }
///
/// class CardRequestBloc extends FlowStatusBloc {
///   CardRequestBloc({..., required CancelCardRequest cancel})
///       : super(...) {
///     on<CardRequestLeft>((_, __) => cancel());
///   }
/// }
/// ```
class FlowStatusBloc extends Bloc<FlowStatusEvent, FlowStatusState> {
  FlowStatusBloc({
    required ObserveFlowStatus observe,
    required Future<void> Function() start,
    required RetryFlowAction retry,
    required DismissFlowError dismissError,
  })  : _start = start,
        super(_combine(observe.current)) {
    on<_StatusChanged>((event, emit) => emit(_combine(event.status,
        isStarting: state.isStarting, startError: state.startError)));
    on<FlowStartRequested>(_onStart);
    on<FlowRetryRequested>((event, emit) async {
      if (state.startError != null) {
        await _onStart(const FlowStartRequested(), emit);
      } else {
        await retry();
      }
    });
    on<FlowErrorDismissed>((event, emit) => dismissError(event.error));
    _subscription = observe().listen((status) {
      if (!isClosed) add(_StatusChanged(status));
    });
  }

  final Future<void> Function() _start;
  late final StreamSubscription<FlowStatus> _subscription;

  Future<void> _onStart(
    FlowStartRequested event,
    Emitter<FlowStatusState> emit,
  ) async {
    if (state.isStarting || state.isStarted) return;
    emit(_copy(isStarting: true, startError: null));
    Object? startError;
    try {
      await _start();
    } catch (error) {
      startError = error;
    }
    emit(_copy(isStarting: false, startError: startError));
  }

  FlowStatusState _copy({required bool isStarting, Object? startError}) =>
      FlowStatusState(
        isStarted: state.isStarted,
        isStarting: isStarting,
        startError: startError,
        isBusy: state.isBusy,
        error: state.error,
        outcome: isStarting ? null : state.outcome,
      );

  static FlowStatusState _combine(
    FlowStatus status, {
    bool isStarting = false,
    Object? startError,
  }) =>
      FlowStatusState(
        isStarted: status.isStarted,
        isStarting: isStarting,
        startError: startError,
        isBusy: status.isBusy,
        error: status.error,
        outcome: status.outcome,
      );

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
