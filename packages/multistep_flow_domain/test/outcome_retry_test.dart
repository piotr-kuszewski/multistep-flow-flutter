import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestFlow flow;

  setUp(() {
    flow = TestFlow();
  });

  group('outcomes', () {
    test('scope.end publishes FlowCompleted with the result of the session',
        () async {
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      await flow.start(const First()());
      final session = flow.lifecycle.sessionId;

      final result = await flow.run((scope) async => scope.end('receipt-42'));
      await pumpEventQueue();

      expect(result, completedWith(null));
      expect(outcomes, hasLength(1));
      final outcome = outcomes.single as FlowCompleted;
      expect(outcome.result, 'receipt-42');
      expect(outcome.sessionId, session);
      expect(flow.stateOrNull, isNull);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
    });

    test('scope.end without result completes with null', () async {
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      await flow.start(const First()());

      await flow.run((scope) async => scope.end());
      await pumpEventQueue();

      expect((outcomes.single as FlowCompleted).result, isNull);
    });

    test('scope.end skips the rest of the action', () async {
      await flow.start(const First()());
      var after = false;

      await flow.run((scope) async {
        scope.end('done');
        after = true; // ignore: dead_code
      });

      expect(after, isFalse);
    });

    test('scope.end is not swallowed by an exception handler in the action',
        () async {
      await flow.start(const First()());
      var after = false;

      final result = await flow.run((scope) async {
        try {
          scope.end('done');
        } on Exception {
          // Does not catch the end signal.
        }
        after = true;
      });

      expect(after, isFalse);
      expect(result, completedWith(null));
      expect(flow.stateOrNull, isNull);
    });

    test('changes made before scope.end are not visible once the flow ended',
        () async {
      await flow.start(const First()());

      await flow.run((scope) async {
        scope.setStep(const Second()());
        scope.end('x');
      });

      expect(flow.stateOrNull, isNull);
    });

    test('clear publishes FlowCancelled with the session id', () async {
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      await flow.start(const First()());
      final session = flow.lifecycle.sessionId;

      await flow.clear();
      await pumpEventQueue();

      expect(outcomes, hasLength(1));
      expect(outcomes.single, isA<FlowCancelled>());
      expect(outcomes.single.sessionId, session);
    });

    test(
        'clear with a running action publishes FlowCancelled after the action returned',
        () async {
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      final gate = Completer<void>();
      await flow.start(const First()());
      final result = flow.run((scope) async => await gate.future);

      final cleared = flow.clear();
      await pumpEventQueue();
      expect(outcomes, isEmpty);

      gate.complete();
      await cleared;
      await pumpEventQueue();

      expect(await result, isA<ActionCancelled>());
      expect(outcomes.single, isA<FlowCancelled>());
    });

    test('outcomes of successive sessions arrive in order', () async {
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);

      await flow.start(const First()());
      await flow.run((scope) async => scope.end(1));
      await flow.start(const First()());
      await flow.clear();
      await flow.start(const First()());
      await flow.run((scope) async => scope.end(3));
      await pumpEventQueue();

      expect(outcomes.map((o) => o.runtimeType),
          [FlowCompleted, FlowCancelled, FlowCompleted]);
      expect(outcomes.map((o) => o.sessionId).toSet(), hasLength(3));
      expect((outcomes.first as FlowCompleted).result, 1);
      expect((outcomes.last as FlowCompleted).result, 3);
    });

    test('a failed or rejected action publishes no outcome', () async {
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      await flow.start(const First()());

      await flow.run((scope) async => scope.fail('x'));
      await pumpEventQueue();

      expect(outcomes, isEmpty);
    });

    test('a flow can be started again after it was completed', () async {
      await flow.start(const First()());
      await flow.run((scope) async => scope.end());

      await flow.start(const Second()());

      expect(flow.state.currentStep, const Second()());
    });

    test('performing an action on a completed flow is rejected', () async {
      await flow.start(const First()());
      await flow.run((scope) async => scope.end());

      expect(await flow.run((scope) async {}),
          rejectedWith(RejectionReason.flowNotStarted));
    });
  });

  group('retry', () {
    test(
        'runs the failed action again with the same transaction id and clears the error',
        () async {
      await flow.start(const First()());
      final transactionIds = <String>[];
      final errorsSeen = <ActionError?>[];
      var attempt = 0;
      final action = FlowAction<Family>.inline((scope) async {
        transactionIds.add(scope.transactionId);
        errorsSeen.add(scope.state.error);
        if (++attempt == 1) scope.fail('network down');
        scope.setStep(const Second()());
      }, name: 'Pay');

      final failed = await flow.perform(action);
      final firstError = (failed as ActionFailed).error;
      expect(flow.state.error, same(firstError));

      final retried = await flow.retry();

      expect(retried, completedWith(const Second()()));
      expect(transactionIds, hasLength(2));
      expect(transactionIds[1], transactionIds[0]);
      expect(transactionIds[0], firstError.transactionId);
      // The error is cleared before the action runs again.
      expect(errorsSeen, [null, null]);
      expect(flow.state.error, isNull);
      expect(flow.state.currentStep, const Second()());
    });

    test('keeps the given transaction id', () async {
      await flow.start(const First()());
      final ids = <String>[];
      var attempt = 0;
      final action = FlowAction<Family>.inline((scope) async {
        ids.add(scope.transactionId);
        if (++attempt == 1) scope.fail('x');
      });

      await flow.perform(action, transactionId: 'fixed');
      await flow.retry();

      expect(ids, ['fixed', 'fixed']);
    });

    test('a failing retry records a new error that can be retried again',
        () async {
      await flow.start(const First()());
      var attempt = 0;
      final action = FlowAction<Family>.inline((scope) async {
        attempt++;
        if (attempt < 3) scope.fail('attempt $attempt');
      });

      await flow.perform(action, transactionId: 'tx');
      final second = await flow.retry();

      expect(second, isA<ActionFailed>());
      expect((second as ActionFailed).error.error, 'attempt 2');
      expect(second.error.transactionId, 'tx');
      expect(flow.state.error, same(second.error));

      final third = await flow.retry();
      expect(third, isA<ActionCompleted>());
      expect(attempt, 3);
      expect(flow.state.error, isNull);
    });

    test('a retry that is rejected keeps the error so it can be retried later',
        () async {
      await flow.start(const First()());
      var attempt = 0;
      final action = FlowAction<Family>.inline((scope) async {
        if (++attempt == 1) scope.fail('x');
      });
      final failed = await flow.perform(action);
      final gate = Completer<void>();
      final other = flow.run((scope) async => await gate.future);

      final rejected = await flow.retry();
      gate.complete();
      await other;

      expect(rejected, rejectedWith(RejectionReason.anotherActionInProgress));
      expect(flow.state.error, same((failed as ActionFailed).error));
      expect(await flow.retry(), isA<ActionCompleted>());
    });

    test('throws IllegalFlowStateException when there is no error', () async {
      await flow.start(const First()());

      await expectLater(
          Future.sync(flow.retry), throwsA(isA<IllegalFlowStateException>()));
    });

    test(
        'throws IllegalFlowStateException when the error does not allow a retry',
        () async {
      await flow.start(const First()());
      var runs = 0;
      await flow.run((scope) async {
        runs++;
        scope.fail('fatal', retryAllowed: false);
      });

      await expectLater(
          Future.sync(flow.retry), throwsA(isA<IllegalFlowStateException>()));

      expect(runs, 1);
      expect(flow.state.error, isNotNull);
    });

    test('throws IllegalFlowStateException when the flow is not started',
        () async {
      await expectLater(
          Future.sync(flow.retry), throwsA(isA<IllegalFlowStateException>()));
    });

    test('is rejected while another action is in progress', () async {
      await flow.start(const First()());
      await flow.run((scope) async => scope.fail('x'));
      final gate = Completer<void>();
      final other = flow.run((scope) async => await gate.future);

      final retried = await flow.retry();
      gate.complete();
      await other;

      expect(retried, rejectedWith(RejectionReason.anotherActionInProgress));
    });
  });

  group('clearError', () {
    test('removes the recorded error', () async {
      await flow.start(const First()());
      await flow.run((scope) async => scope.fail('x'));
      expect(flow.state.error, isNotNull);

      flow.clearError();

      expect(flow.state.error, isNull);
    });

    test('does not emit a state when there is no error', () async {
      await flow.start(const First()());
      final states = <FlowState<Family>?>[];
      final sub = flow.stateChanges.listen(states.add);
      await pumpEventQueue();
      states.clear();

      flow.clearError();
      await pumpEventQueue();
      await sub.cancel();

      expect(states, isEmpty);
    });

    test('throws IllegalFlowStateException when the flow is not started', () {
      expect(
          () => flow.clearError(), throwsA(isA<IllegalFlowStateException>()));
    });

    test('the error stays in the state after a later successful action',
        () async {
      await flow.start(const First()());
      final failed = await flow.run((scope) async => scope.fail('x'));

      await flow.run((scope) async {});

      expect(flow.state.error, same((failed as ActionFailed).error));
    });

    test('a retry is no longer possible after the error was cleared', () async {
      await flow.start(const First()());
      await flow.run((scope) async => scope.fail('x'));
      flow.clearError();

      await expectLater(
          Future.sync(flow.retry), throwsA(isA<IllegalFlowStateException>()));
    });
  });
}
