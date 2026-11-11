part of 'core.dart';

/// The flow is in the wrong lifecycle state for the requested operation
/// (for example it is not started, or it is started already).
class IllegalFlowStateException implements Exception {
  const IllegalFlowStateException(this.message);

  final String message;

  @override
  String toString() => 'IllegalFlowStateException: $message';
}

/// The operation was used in a way the flow can never accept: a step that
/// belongs to another flow's step family, an action scope used after its
/// action finished, and similar programming errors.
class IllegalFlowException implements Exception {
  const IllegalFlowException(this.message);

  final String message;

  @override
  String toString() => 'IllegalFlowException: $message';
}

/// Thrown by an action to fail in a controlled way.
///
/// The flow records it as [ActionError] in the flow state and
/// `perform` returns `ActionFailed`. Prefer `ActionScope.fail`.
class ActionFailure implements Exception {
  const ActionFailure(this.error, {this.stackTrace, this.retryAllowed = true});

  /// The underlying cause (a domain failure, a network exception, ...).
  final Object error;
  final StackTrace? stackTrace;

  /// Whether `MultiStepFlow.retry` may run the same action again.
  final bool retryAllowed;

  @override
  String toString() => 'ActionFailure($error, retryAllowed: $retryAllowed)';
}

/// A controlled action failure as recorded in the flow state.
class ActionError implements Exception {
  const ActionError({
    required this.error,
    required this.action,
    required this.transactionId,
    required this.retryAllowed,
    this.stackTrace,
  });

  final Object error;
  final StackTrace? stackTrace;

  /// The action that failed. `MultiStepFlow.retry` performs it again.
  final FlowAction<AnyStepType> action;

  /// The id of the failed attempt. A retry reuses it, so a backend can treat
  /// it as an idempotency key.
  final String transactionId;
  final bool retryAllowed;

  @override
  String toString() =>
      'ActionError($error, action: $action, transactionId: $transactionId, '
      'retryAllowed: $retryAllowed)';
}

/// An action threw something other than [ActionFailure].
///
/// This is a programming error: every expected failure must be reported as an
/// [ActionFailure] so that errors are handled uniformly. The original error is
/// in [error].
class NotActionErrorException implements Exception {
  const NotActionErrorException(this.error, this.stackTrace, this.action);

  final Object error;
  final StackTrace stackTrace;
  final FlowAction<AnyStepType> action;

  @override
  String toString() =>
      'NotActionErrorException: action "$action" threw "$error", which is not '
      'an ActionFailure. Wrap expected failures with ActionScope.fail().\n'
      '$stackTrace';
}

/// Thrown inside an action when it touches its scope after the flow was
/// cleared or the action finished. Let it propagate: `perform` turns it into
/// `ActionCancelled`.
class ActionCancelledException implements Exception {
  const ActionCancelledException();

  @override
  String toString() =>
      'ActionCancelledException: the flow was cleared or the action finished.';
}
