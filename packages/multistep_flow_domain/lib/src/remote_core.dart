import '../multistep_flow_domain.dart';

/// The state of a flow as the backend reports it.
final class RemoteFlowSnapshot {
  /// The flow continues. [history] ends with the current step.
  ///
  /// A backend that does not expose the history sends only the current step
  /// and says with [canGoBack] whether it can step back itself.
  RemoteFlowSnapshot({
    required this.flowId,
    required List<AnyStep> history,
    this.canGoBack = false,
  })  : assert(history.isNotEmpty, 'A running flow has a current step.'),
        history = List.unmodifiable(history),
        isCompleted = false,
        result = null;

  /// The backend finished the flow.
  const RemoteFlowSnapshot.completed({required this.flowId, this.result})
      : history = const [],
        canGoBack = false,
        isCompleted = true;

  /// Identifies the flow instance on the backend.
  final String flowId;
  final List<AnyStep> history;

  /// Only meaningful for a flow without local history: whether
  /// [RemoteFlowGateway.back] may be called.
  final bool canGoBack;
  final bool isCompleted;

  /// Passed to the flow outcome when [isCompleted].
  final Object? result;

  AnyStep get currentStep => history.last;
}

/// A backend call of a flow failed.
///
/// It lives in the domain layer so that presentation code can show a fitting
/// message (by [code]) without knowing how the data layer talks to the
/// backend. It arrives as `ActionError.error` of the failed action.
class RemoteFlowException implements Exception {
  const RemoteFlowException(
    this.message, {
    this.code,
    this.retryable = true,
  });

  final String message;

  /// The machine-readable error code of the backend, if it sent one.
  final String? code;

  /// Whether sending the same request again can succeed.
  final bool retryable;

  @override
  String toString() =>
      '$runtimeType(${code ?? 'no code'}: $message, retryable: $retryable)';
}

/// The calls a backend-owned flow needs. Implement it in the data layer.
///
/// Throw an `ActionFailure` to control whether the failed call may be
/// retried; any other error is reported as a retryable failure.
abstract interface class RemoteFlowGateway {
  /// Creates the flow instance on the backend.
  Future<RemoteFlowSnapshot> start({required String transactionId});

  /// Sends [command] for [step] together with the step's user input.
  ///
  /// [step] is not necessarily the step the backend considers current: with
  /// local history the user may have gone back any number of steps without
  /// the backend knowing. The backend must recognise the step (by
  /// `Step.id`), drop everything it recorded after it and continue from
  /// there.
  Future<RemoteFlowSnapshot> submit({
    required String flowId,
    required AnyStep step,
    required String command,
    required String transactionId,
  });

  /// Asks the backend to step back. Called only for flows without local
  /// history.
  Future<RemoteFlowSnapshot> back({
    required String flowId,
    required String transactionId,
  });

  /// Tells the backend the user abandoned the flow.
  Future<void> cancel({required String flowId});
}

/// Drives a `MultiStepFlow` from a backend.
///
/// With history enabled on the flow, the backend is expected to return the
/// full history with every answer. Going back is then purely local and
/// instant: no backend call is made until the user continues, and that call
/// tells the backend which step it was made from.
///
/// With history disabled, only the current step is kept and going back is a
/// backend call.
class RemoteFlowDriver<T extends AnyStepType> {
  RemoteFlowDriver({required this.flow, required this.gateway});

  /// The default [submit] command.
  static const String next = 'next';

  final MultiStepFlow<T> flow;
  final RemoteFlowGateway gateway;

  String? _flowId;
  bool _backendCanGoBack = false;

  /// The backend's id of the running flow instance, `null` before [start].
  String? get flowId => _flowId;

  /// Whether [back] can currently do anything.
  bool get canGoBack {
    final state = flow.stateOrNull;
    if (state == null) return false;
    return flow.historyEnabled ? state.canGoBack : _backendCanGoBack;
  }

  /// Creates the flow on the backend and starts the local flow with what the
  /// backend returns.
  ///
  /// Errors of the gateway are thrown to the caller, because there is no
  /// started flow yet that could hold them.
  ///
  /// Returns what the backend answered. If the backend reports the flow as
  /// completed already, the local flow is not started.
  Future<RemoteFlowSnapshot> start({String? transactionId}) async {
    final snapshot = await gateway.start(
      transactionId: transactionId ?? _transactionId(),
    );
    _flowId = snapshot.flowId;
    _backendCanGoBack = snapshot.canGoBack;
    if (snapshot.isCompleted) {
      _flowId = null;
    } else if (flow.historyEnabled) {
      await flow.startWithHistory(snapshot.history);
    } else {
      await flow.start(snapshot.currentStep);
    }
    return snapshot;
  }

  /// Sends the current step and its user input to the backend and applies
  /// the answer.
  ///
  /// A gateway error becomes an `ActionFailed` result and is stored in the
  /// flow state; `flow.retry()` sends the same request again with the same
  /// transaction id.
  ///
  /// Pass the step type of the screen that submits as [onlyFrom]: if the
  /// flow has moved to another step meanwhile (a late tap), nothing is sent
  /// and the result is `ActionRejected`.
  Future<ActionResult> submit({String command = next, AnyStepType? onlyFrom}) =>
      flow.perform(FlowAction<T>.inline(
        (scope) async {
          final step = scope.state.currentStep;
          final snapshot = await _guard(
            scope,
            () => gateway.submit(
              flowId: _requireFlowId(),
              step: step,
              command: command,
              transactionId: scope.transactionId,
            ),
          );
          _apply(scope, snapshot);
        },
        name: 'RemoteSubmit($command)',
        supportedSteps: onlyFrom == null ? null : {onlyFrom},
      ));

  /// Goes back one step.
  ///
  /// Local and immediate when the flow has history. Otherwise a backend
  /// call, provided the backend allows it. Returns `ActionRejected` when an
  /// action is in progress.
  Future<ActionResult> back() => flow.perform(FlowAction<T>.inline(
        (scope) async {
          if (flow.historyEnabled) {
            if (scope.state.canGoBack) scope.goBack();
            return;
          }
          if (!_backendCanGoBack) return;
          final snapshot = await _guard(
            scope,
            () => gateway.back(
              flowId: _requireFlowId(),
              transactionId: scope.transactionId,
            ),
          );
          _apply(scope, snapshot);
        },
        name: 'RemoteBack',
      ));

  /// Abandons the flow: clears it locally and informs the backend without
  /// waiting for the answer.
  Future<void> cancel() async {
    final flowId = _flowId;
    _flowId = null;
    if (flowId != null) {
      gateway.cancel(flowId: flowId).ignore();
    }
    await flow.clear();
  }

  void _apply(ActionScope<T> scope, RemoteFlowSnapshot snapshot) {
    scope.ensureActive();
    _flowId = snapshot.flowId;
    _backendCanGoBack = snapshot.canGoBack;
    if (snapshot.isCompleted) {
      _flowId = null;
      scope.end(snapshot.result);
    }
    scope.setHistory(snapshot.history);
  }

  Future<RemoteFlowSnapshot> _guard(
    ActionScope<T> scope,
    Future<RemoteFlowSnapshot> Function() call,
  ) async {
    try {
      return await call();
    } on ActionFailure {
      rethrow;
    } catch (error, stackTrace) {
      scope.fail(error, stackTrace: stackTrace);
    }
  }

  String _requireFlowId() =>
      _flowId ??
      (throw const IllegalFlowStateException(
          'The remote flow is not started.'));

  static int _counter = 0;

  String _transactionId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${_counter++}';
}
