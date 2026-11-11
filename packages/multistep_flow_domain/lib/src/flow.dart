part of 'core.dart';

/// Hosts the steps of one process and guards how they change.
///
/// [T] is the family of step types the flow accepts. Use a sealed base class
/// of your step types to get exhaustive `switch` statements, or [AnyStepType]
/// for an open flow.
///
/// Reading the flow and updating the user input of the current step is
/// possible from anywhere. Changing the current step or the history is
/// possible only inside an action, see [perform] and [ActionScope].
///
/// A flow has no built-in persistence: when the app process dies, the flow is
/// gone.
///
/// Create one subclass per flow so that a service locator can tell flows
/// apart: `class LoginFlow extends MultiStepFlow<LoginStep> {}`.
class MultiStepFlow<T extends AnyStepType> {
  MultiStepFlow({this.historyEnabled = true});

  /// Whether the flow records the steps it visited. Without history there is
  /// nothing to go back to locally.
  final bool historyEnabled;

  final Object _zoneKey = Object();
  final StreamController<FlowState<T>?> _changes =
      StreamController<FlowState<T>?>.broadcast();
  final StreamController<FlowOutcome> _outcomes =
      StreamController<FlowOutcome>.broadcast();

  FlowState<T>? _state;
  _ActionRun<T>? _run;

  // ---------------------------------------------------------------- reading

  FlowLifecycle get lifecycle =>
      _state?.lifecycle ?? const FlowNotInitialized();

  bool get isStarted => lifecycle is FlowStarted;

  /// The current state, or `null` when the flow is not started.
  FlowState<T>? get stateOrNull => _state;

  /// The current state. Throws [IllegalFlowStateException] when the flow is
  /// not started.
  FlowState<T> get state =>
      _state ??
      (throw IllegalFlowStateException('Flow $runtimeType is not started.'));

  /// The current state followed by every later state, `null` while the flow
  /// is not started. Events are delivered asynchronously and none is skipped.
  Stream<FlowState<T>?> get stateChanges => Stream.multi((controller) {
        controller.add(_state);
        final subscription = _changes.stream.listen(
          controller.add,
          onError: controller.addError,
          onDone: controller.close,
        );
        controller.onCancel = subscription.cancel;
      });

  /// Like [stateChanges] but only while the flow is started and without
  /// consecutive duplicates.
  Stream<FlowState<T>> get states => stateChanges
      .where((state) => state != null)
      .map((state) => state!)
      .distinct();

  /// The current lifecycle followed by every change of it.
  Stream<FlowLifecycle> get lifecycleChanges => stateChanges
      .map((state) => state?.lifecycle ?? const FlowNotInitialized())
      .distinct();

  /// Emits once each time a run of the flow ends.
  Stream<FlowOutcome> get outcomes => _outcomes.stream;

  /// The current step when it is of [type] (or one of [orTypes]), then every
  /// later version of such a step. Other steps are skipped.
  Stream<Step<P, I, V>> steps<P, I, V>(
    StepType<P, I, V> type, [
    List<StepType<P, I, V>> orTypes = const [],
  ]) =>
      // Duplicates are dropped before filtering by type, so a step that is
      // entered again after another step is emitted again.
      states
          .map((state) => state.currentStep)
          .distinct()
          .map((step) => _cast(step, type, orTypes))
          .where((step) => step != null)
          .map((step) => step!);

  /// The current step typed as [type], or `null` when the flow is not started
  /// or the current step is of another type.
  Step<P, I, V>? stepOrNull<P, I, V>(
    StepType<P, I, V> type, [
    List<StepType<P, I, V>> orTypes = const [],
  ]) {
    final state = _state;
    return state == null ? null : _cast(state.currentStep, type, orTypes);
  }

  /// The current step typed as [type]. Throws [ArgumentError] when the
  /// current step is of another type and [IllegalFlowStateException] when the
  /// flow is not started.
  Step<P, I, V> requireStep<P, I, V>(
    StepType<P, I, V> type, [
    List<StepType<P, I, V>> orTypes = const [],
  ]) =>
      _cast(state.currentStep, type, orTypes) ??
      (throw ArgumentError(
          'Current step ${state.currentStep.type} does not match the requested type.'));

  /// Completes with the current step as soon as it is of [type].
  Future<Step<P, I, V>> awaitStep<P, I, V>(
    StepType<P, I, V> type, [
    List<StepType<P, I, V>> orTypes = const [],
  ]) =>
      steps(type, orTypes).first;

  /// Runs [block] with the current step when it is of [type]; otherwise does
  /// nothing and returns `null`.
  ///
  /// By default the block is also skipped while an action is in progress,
  /// which makes it a convenient guard for UI event handlers.
  R? whenStep<P, I, V, R>(
    StepType<P, I, V> type,
    R Function(Step<P, I, V> step) block, {
    bool skipIfAnyOperationInProgress = true,
  }) {
    final state = _state;
    if (state == null) return null;
    if (skipIfAnyOperationInProgress && state.isAnyOperationInProgress) {
      return null;
    }
    final step = type.of(state.currentStep);
    return step == null ? null : block(step);
  }

  /// The most recent step of [type] in the history. Throws [ArgumentError]
  /// when there is none (always the case without history).
  Step<P, I, V> stepFromHistory<P, I, V>(
    StepType<P, I, V> type, [
    List<StepType<P, I, V>> orTypes = const [],
  ]) {
    for (final step in state.history.reversed) {
      final typed = _cast(step, type, orTypes);
      if (typed != null) return typed;
    }
    throw ArgumentError('Step type $type was not found in the flow history.');
  }

  // ------------------------------------------------------------- lifecycle

  /// Starts the flow at [initialStep].
  ///
  /// If the flow is being cleared, waits for that to finish first. Throws
  /// [IllegalFlowStateException] when the flow is started already.
  Future<void> start(AnyStep initialStep, {bool validateUserInput = false}) =>
      _start([initialStep], validateUserInput);

  /// Starts the flow in the middle: the last step of [history] becomes the
  /// current one. Use it to continue a flow whose state comes from elsewhere,
  /// for example from a backend.
  Future<void> startWithHistory(
    List<AnyStep> history, {
    bool validateUserInput = false,
  }) async {
    if (!historyEnabled) {
      throw const IllegalFlowException(
          'Cannot start the flow with a history: history is disabled for this flow.');
    }
    if (history.isEmpty) {
      throw ArgumentError('Cannot start the flow with an empty history.');
    }
    return _start(List.of(history), validateUserInput);
  }

  Future<void> _start(List<AnyStep> steps, bool validateUserInput) async {
    steps.forEach(_checkStepFamily);
    if (_state?.lifecycle is FlowClearing) {
      await _changes.stream
          .firstWhere((state) => state?.lifecycle is! FlowClearing);
    }
    if (_state != null) {
      throw IllegalFlowStateException('Flow $runtimeType is already started.');
    }
    final lifecycle = FlowStarted(_newId());
    var history = steps;
    if (validateUserInput) {
      final draft = FlowState<T>(
        currentStep: steps.last,
        history: historyEnabled ? steps : const [],
        lifecycle: lifecycle,
      );
      history = [for (final step in steps) step._fullyValidated(draft)];
    }
    _emit(FlowState<T>(
      currentStep: history.last,
      history: historyEnabled ? history : const [],
      lifecycle: lifecycle,
    ));
  }

  /// Ends the flow and drops its state. The outcome is [FlowCancelled].
  ///
  /// A running action is cancelled: everything it does to the flow from now
  /// on is discarded and its `perform` returns [ActionCancelled]. Because Dart
  /// cannot interrupt a running future, the flow stays in [FlowClearing]
  /// until the action returns, and this method completes after that.
  ///
  /// Called from inside an action of this flow, it ends the flow immediately
  /// and does not return; prefer [ActionScope.end] there.
  Future<void> clear() {
    final state = _state;
    if (state == null) return Future<void>.value();

    // Not async on purpose: inside an action this must throw synchronously,
    // so the action stops even when the call is not awaited.
    final zoneRun = Zone.current[_zoneKey];
    if (zoneRun is _ActionRun<T> && !zoneRun.closed && !zoneRun.flowEnded) {
      _endFromAction(zoneRun, FlowCancelled(state.lifecycle.sessionId));
    }
    return _clear(state);
  }

  Future<void> _clear(FlowState<T> state) async {
    final lifecycle = state.lifecycle;
    if (lifecycle is FlowClearing) {
      await _changes.stream
          .firstWhere((state) => state?.lifecycle != lifecycle);
      return;
    }

    final clearing = FlowClearing(_newId());
    final run = _run;
    run?.cancelled = true;
    _emit(state._copyWith(lifecycle: clearing));
    if (run != null) await run.done.future;
    if (_state?.lifecycle == clearing) {
      _endSession(FlowCancelled(lifecycle.sessionId));
    }
  }

  // ----------------------------------------------------- input and errors

  /// Replaces the user input of the current step, which must be of [type],
  /// and runs the step's validator for the change.
  ///
  /// Throws [ArgumentError] when the current step is of another type and
  /// [IllegalFlowStateException] when the flow is not started.
  void updateUserInput<P, I, V>(
    StepType<P, I, V> type,
    I Function(I current) mutator,
  ) {
    final state = _state;
    if (state == null) {
      throw IllegalFlowStateException(
          'Cannot update user input - flow $runtimeType is not started.');
    }
    final step = type.of(state.currentStep);
    if (step == null) {
      throw ArgumentError(
          'Cannot update current step - its type is ${state.currentStep.type}, not $type.');
    }
    final updated = step._withUpdatedInput(mutator, state);
    _emit(state._copyWith(
      currentStep: updated,
      history:
          historyEnabled ? _replaceLast(state.history, updated) : state.history,
    ));
  }

  /// Removes the recorded action error from the state.
  void clearError() {
    final state = this.state;
    if (state.error != null) _emit(state._copyWith(error: () => null));
  }

  // ---------------------------------------------------------------- actions

  /// Performs [action] and completes when it has finished.
  ///
  /// Never throws for expected situations; inspect the [ActionResult]:
  /// - [ActionCompleted]: the action ran to its end,
  /// - [ActionFailed]: it failed with [ActionScope.fail]; the error is also
  ///   stored in [FlowState.error],
  /// - [ActionCancelled]: the flow was cleared meanwhile,
  /// - [ActionRejected]: it was not started (flow not started, another
  ///   action in progress, or current step not supported by the action).
  ///
  /// Throws [NotActionErrorException] when the action throws anything other
  /// than an [ActionFailure], which is a programming error.
  ///
  /// [transactionId] identifies the attempt and is available to the action;
  /// a random one is generated when omitted.
  Future<ActionResult> perform(
    FlowAction<T> action, {
    String? transactionId,
  }) =>
      _perform(action, transactionId, clearError: false);

  Future<ActionResult> _perform(
    FlowAction<T> action,
    String? transactionId, {
    required bool clearError,
  }) async {
    final state = _state;
    if (state == null || state.lifecycle is! FlowStarted) {
      return const ActionRejected(RejectionReason.flowNotStarted);
    }
    if (_run != null) {
      return const ActionRejected(RejectionReason.anotherActionInProgress);
    }
    final supportedSteps = action.supportedSteps;
    if (supportedSteps != null &&
        !supportedSteps.contains(state.currentStep.type)) {
      return const ActionRejected(RejectionReason.stepNotSupported);
    }

    final run = _ActionRun<T>(this, action, transactionId ?? _newId());
    _run = run;
    _emit(state._copyWith(
      currentAction: () => action,
      error: clearError ? () => null : null,
    ));
    try {
      await runZoned(
        () => action.perform(run.scope),
        zoneValues: {_zoneKey: run},
      );
      if (run.flowEnded) return const ActionCompleted(null);
      if (run.cancelled) return const ActionCancelled();
      return ActionCompleted(_state?.currentStep);
    } on _FlowEndedSignal {
      return const ActionCompleted(null);
    } on ActionCancelledException {
      if (run.flowEnded) return const ActionCompleted(null);
      return const ActionCancelled();
    } on ActionFailure catch (failure, stackTrace) {
      if (run.flowEnded) return const ActionCompleted(null);
      if (run.cancelled) return const ActionCancelled();
      final error = ActionError(
        error: failure.error,
        stackTrace: failure.stackTrace ?? stackTrace,
        action: action,
        transactionId: run.transactionId,
        retryAllowed: failure.retryAllowed,
      );
      run.error = error;
      return ActionFailed(error);
    } catch (error, stackTrace) {
      throw NotActionErrorException(error, stackTrace, action);
    } finally {
      _finish(run);
    }
  }

  /// Performs [body] as an action. Shorthand for [perform] with
  /// [FlowAction.inline].
  Future<ActionResult> run(
    Future<void> Function(ActionScope<T> scope) body, {
    String? name,
    String? transactionId,
  }) =>
      perform(FlowAction<T>.inline(body, name: name),
          transactionId: transactionId);

  /// Performs the failed action again with the same transaction id. The
  /// error is cleared once the action starts; if the retry is rejected, the
  /// error stays so it can be retried later.
  ///
  /// Fails with [IllegalFlowStateException] when there is no error or the
  /// error does not allow a retry.
  Future<ActionResult> retry() async {
    final error = state.error;
    if (error == null) {
      throw const IllegalFlowStateException(
          'There is no failed action to retry.');
    }
    if (!error.retryAllowed) {
      throw IllegalFlowStateException(
          'Action ${error.action} does not allow a retry.');
    }
    return _perform(error.action as FlowAction<T>, error.transactionId,
        clearError: true);
  }

  void _finish(_ActionRun<T> run) {
    run.closed = true;
    if (identical(_run, run)) _run = null;
    final state = _state;
    if (state != null && !run.flowEnded) {
      final error = run.error;
      _emit(state._copyWith(
        currentAction: () => null,
        error: error == null ? null : () => error,
      ));
    }
    run.done.complete();
  }

  // ------------------------------------------------ engine (used by scope)

  void _setStep(
    AnyStep step, {
    required bool reuseUserInput,
    required bool validateUserInput,
    AnyStepType? clearHistoryTo,
    AnyStep? clearHistoryToStep,
    required bool clearHistoryInclusive,
  }) {
    _checkStepFamily(step);
    final state = this.state;

    AnyStep? anchor;
    if (clearHistoryToStep != null) {
      if (!state.history.contains(clearHistoryToStep)) {
        throw ArgumentError(
            'Step $clearHistoryToStep cannot be found in the history.');
      }
      anchor = clearHistoryToStep;
    } else if (clearHistoryTo != null) {
      anchor = state.history.reversed
          .cast<AnyStep?>()
          .firstWhere((s) => s!.type == clearHistoryTo, orElse: () => null);
      if (anchor == null) {
        throw ArgumentError(
            'There is no step of type $clearHistoryTo in the history.');
      }
    }

    var base = state.history;
    AnyStep? previous = state.currentStep;
    if (anchor != null) {
      final index = base.lastIndexOf(anchor);
      base = base.sublist(0, clearHistoryInclusive ? index : index + 1);
      previous = base.isEmpty ? null : base.last;
    }

    final sameType = previous != null && previous.type == step.type;
    var newStep =
        sameType && reuseUserInput ? step._reusingInputOf(previous) : step;

    List<AnyStep> historyWith(AnyStep last) {
      if (!historyEnabled) return state.history;
      return sameType ? _replaceLast(base, last) : [...base, last];
    }

    if (validateUserInput && !reuseUserInput && newStep.validator != null) {
      final draft = state._copyWith(
        currentStep: newStep,
        history: historyWith(newStep),
      );
      newStep = newStep._fullyValidated(draft);
    }

    _emit(state._copyWith(
      currentStep: newStep,
      history: historyWith(newStep),
    ));
  }

  void _truncateHistory(int length) {
    final state = this.state;
    final history = state.history.sublist(0, length);
    _emit(state._copyWith(currentStep: history.last, history: history));
  }

  void _setHistory(List<AnyStep> history) {
    if (history.isEmpty) {
      throw ArgumentError('The history must contain at least one step.');
    }
    history.forEach(_checkStepFamily);
    _emit(state._copyWith(
      currentStep: history.last,
      history: historyEnabled ? history : const [],
    ));
  }

  void _restart(AnyStep initialStep) {
    _checkStepFamily(initialStep);
    final state = this.state;
    _emit(FlowState<T>(
      currentStep: initialStep,
      history: historyEnabled ? [initialStep] : const [],
      lifecycle: FlowStarted(_newId()),
      currentAction: state.currentAction,
    ));
  }

  Never _endFromAction(_ActionRun<T> run, FlowOutcome outcome) {
    run.flowEnded = true;
    _endSession(outcome);
    throw const _FlowEndedSignal();
  }

  void _endSession(FlowOutcome outcome) {
    _emit(null);
    _outcomes.add(outcome);
  }

  void _emit(FlowState<T>? state) {
    _state = state;
    _changes.add(state);
  }

  void _checkStepFamily(AnyStep step) {
    if (step.type is! T) {
      throw IllegalFlowException(
          'Step ${step.type} does not belong to the step family $T of flow $runtimeType.');
    }
  }

  @override
  String toString() {
    final state = _state;
    return '$runtimeType('
        'lifecycle: $lifecycle, '
        'currentStep: ${state?.currentStep.type.name ?? '[none]'}, '
        'isAnyOperationInProgress: ${state?.isAnyOperationInProgress ?? false}, '
        'history: ${state?.history.map((step) => step.type.name).toList() ?? '[none]'})';
  }
}

/// What an action may do to the flow it is performed on.
///
/// A scope is valid only while its action runs and the flow is not cleared.
/// After that every operation throws [ActionCancelledException]; let it
/// propagate out of the action.
final class ActionScope<T extends AnyStepType> {
  ActionScope._(this._run);

  final _ActionRun<T> _run;

  /// The flow the action is performed on. Use it for reading.
  MultiStepFlow<T> get flow => _run.flow;

  /// Identifies this attempt. Stays the same when the action is retried, so
  /// it can serve as an idempotency key for backend calls.
  String get transactionId => _run.transactionId;

  /// The current state of the flow.
  FlowState<T> get state {
    ensureActive();
    return flow.state;
  }

  /// `false` once the flow was cleared or the action finished. Check it
  /// after long awaits to skip work that is no longer needed.
  bool get isActive => !_run.closed && !_run.cancelled && !_run.flowEnded;

  /// Throws [ActionCancelledException] unless [isActive].
  void ensureActive() {
    if (!isActive) throw const ActionCancelledException();
  }

  /// Fails the action in a controlled way. See [ActionFailure].
  Never fail(Object error,
          {StackTrace? stackTrace, bool retryAllowed = true}) =>
      throw ActionFailure(error,
          stackTrace: stackTrace, retryAllowed: retryAllowed);

  /// Makes [step] the current step.
  ///
  /// A step of another type than the current one is appended to the history.
  /// A step of the same type replaces the current one; with [reuseUserInput]
  /// (the default) it keeps the user input and validation result the user
  /// already has on screen, so only the payload changes.
  ///
  /// [clearHistoryTo] / [clearHistoryToStep] first drop the history after the
  /// most recent step of that type / after that step ([clearHistoryInclusive]
  /// drops that step too). The rules above then apply relative to the last
  /// remaining step.
  ///
  /// [validateUserInput] runs the validator of [step] on its user input. It
  /// has no effect together with [reuseUserInput], because reused input keeps
  /// its validation result.
  void setStep(
    AnyStep step, {
    bool reuseUserInput = true,
    bool validateUserInput = false,
    AnyStepType? clearHistoryTo,
    AnyStep? clearHistoryToStep,
    bool clearHistoryInclusive = false,
  }) {
    assert(clearHistoryTo == null || clearHistoryToStep == null,
        'Pass either clearHistoryTo or clearHistoryToStep, not both.');
    ensureActive();
    flow._setStep(
      step,
      reuseUserInput: reuseUserInput,
      validateUserInput: validateUserInput,
      clearHistoryTo: clearHistoryTo,
      clearHistoryToStep: clearHistoryToStep,
      clearHistoryInclusive: clearHistoryInclusive,
    );
  }

  /// Goes back one step. Throws [IllegalFlowStateException] when there is no
  /// earlier step, see [FlowState.canGoBack].
  void goBack() {
    final history = state.history;
    if (history.length < 2) {
      throw const IllegalFlowStateException(
          'Cannot go back: there is no earlier step in the history.');
    }
    flow._truncateHistory(history.length - 1);
  }

  /// Goes back to the most recent step of [type], dropping every step after
  /// it. Throws [ArgumentError] when the history has no such step.
  void goBackTo(AnyStepType type) {
    final history = state.history;
    final index = history.lastIndexWhere((step) => step.type == type);
    if (index < 0) {
      throw ArgumentError('Step type $type was not found in the flow history.');
    }
    flow._truncateHistory(index + 1);
  }

  /// Goes back to [step], dropping every step after it. Throws
  /// [ArgumentError] when the history does not contain it.
  void goBackToStep(AnyStep step) {
    final index = state.history.lastIndexOf(step);
    if (index < 0) {
      throw ArgumentError('Step $step was not found in the flow history.');
    }
    flow._truncateHistory(index + 1);
  }

  /// Replaces the whole history; its last step becomes the current one.
  ///
  /// This is how a backend-owned flow applies the state the backend returned.
  /// On a flow without history only the last step is kept.
  void setHistory(List<AnyStep> history) {
    ensureActive();
    flow._setHistory(List.of(history));
  }

  /// Starts the flow over at [initialStep] with a fresh history and session.
  /// The action keeps running.
  void restart(AnyStep initialStep) {
    ensureActive();
    flow._restart(initialStep);
  }

  /// Ends the flow with outcome [FlowCompleted] carrying [result].
  ///
  /// Does not return: the rest of the action is skipped.
  Never end([Object? result]) {
    ensureActive();
    flow._endFromAction(_run, FlowCompleted(flow.lifecycle.sessionId, result));
  }

  /// Runs [action] right now as part of the current action, sharing its
  /// scope and transaction id.
  Future<void> performChild(FlowAction<T> action) {
    final supportedSteps = action.supportedSteps;
    if (supportedSteps != null &&
        !supportedSteps.contains(state.currentStep.type)) {
      throw IllegalFlowException(
          'Child action $action does not support step ${state.currentStep.type}.');
    }
    return action.perform(this);
  }
}

final class _ActionRun<T extends AnyStepType> {
  _ActionRun(this.flow, this.action, this.transactionId);

  final MultiStepFlow<T> flow;
  final FlowAction<T> action;
  final String transactionId;
  final Completer<void> done = Completer<void>();
  late final ActionScope<T> scope = ActionScope<T>._(this);

  /// The action returned or threw.
  bool closed = false;

  /// The flow was cleared from outside while the action was running.
  bool cancelled = false;

  /// The action itself ended the flow.
  bool flowEnded = false;

  ActionError? error;
}

/// Unwinds an action that ended its own flow. Deliberately not an
/// [Exception], so `on Exception` handlers in actions do not swallow it.
final class _FlowEndedSignal {
  const _FlowEndedSignal();
}

Step<P, I, V>? _cast<P, I, V>(
  AnyStep step,
  StepType<P, I, V> type,
  List<StepType<P, I, V>> orTypes,
) =>
    step.type == type || orTypes.contains(step.type)
        ? step as Step<P, I, V>
        : null;

List<AnyStep> _replaceLast(List<AnyStep> list, AnyStep item) =>
    [...list.sublist(0, list.length - 1), item];

final Random _random = Random.secure();

String _newId() => List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
