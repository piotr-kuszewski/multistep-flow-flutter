import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

Step<String, int, void> third({String payload = 'p', int input = 0}) =>
    const Third()(payload: payload, userInput: input);

/// Subscribes to [stream] and collects what it emits.
({List<T> events, StreamSubscription<T> subscription}) collect<T>(
  Stream<T> stream,
) {
  final events = <T>[];
  final subscription = stream.listen(events.add);
  return (events: events, subscription: subscription);
}

/// Starts an action that stays busy until the returned completer completes.
({Completer<void> gate, Future<ActionResult> result}) holdBusy(TestFlow flow) {
  final gate = Completer<void>();
  final result = flow.run((scope) => gate.future);
  return (gate: gate, result: result);
}

void main() {
  late TestFlow flow;

  setUp(() {
    flow = TestFlow();
  });

  group('ObserveStep', () {
    late ObserveStep<String, int, void> observe;

    setUp(() {
      observe = ObserveStep(flow, const Third());
    });

    group('current', () {
      test('is current when the flow shows that step', () async {
        await flow.start(third());

        final snapshot = observe.current;

        expect(snapshot.step, third());
        expect(snapshot.isCurrent, isTrue);
        expect(snapshot.isBusy, isFalse);
        expect(snapshot.isEnabled, isTrue);
        expect(snapshot.payload, 'p');
        expect(snapshot.userInput, 0);
      });

      test('is not current when the step only sits in the history', () async {
        await flow.start(third(input: 7));
        await flow.run((scope) async => scope.setStep(const Fourth()()));

        final snapshot = observe.current;

        expect(snapshot.step, third(input: 7));
        expect(snapshot.isCurrent, isFalse);
        expect(snapshot.isEnabled, isFalse);
      });

      test('reports the most recent version found in the history', () async {
        await flow.start(third(payload: 'old'));
        await flow.run((scope) async {
          scope.setStep(const Fourth()());
          scope.setStep(third(payload: 'new'));
          scope.setStep(const Fourth()());
        });

        expect(observe.current.step.payload, 'new');
      });

      test('reports busy while an action runs', () async {
        await flow.start(third());
        final held = holdBusy(flow);

        expect(observe.current.isBusy, isTrue);
        expect(observe.current.isEnabled, isFalse);

        held.gate.complete();
        await held.result;
        expect(observe.current.isBusy, isFalse);
      });

      test('throws StateError when the flow is not started', () {
        expect(() => observe.current, throwsStateError);
      });

      test('throws StateError when the type was never reached', () async {
        await flow.start(const First()());
        await flow.run((scope) async => scope.setStep(const Second()()));

        expect(() => observe.current, throwsStateError);
      });
    });

    group('stream', () {
      test('starts with the current snapshot', () async {
        await flow.start(third());

        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();

        expect(events, [observe.current]);
        await subscription.cancel();
      });

      test('emits when the user input is updated', () async {
        await flow.start(third());
        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();

        flow.updateUserInput(const Third(), (value) => value + 5);
        await pumpEventQueue();

        expect(events.length, 2);
        expect(events.last.userInput, 5);
        expect(events.last.isCurrent, isTrue);
        await subscription.cancel();
      });

      test('isBusy is true during an action and false afterwards', () async {
        await flow.start(third());
        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();

        final held = holdBusy(flow);
        await pumpEventQueue();
        expect(events.last.isBusy, isTrue);
        expect(events.last.isEnabled, isFalse);

        held.gate.complete();
        await held.result;
        await pumpEventQueue();
        expect(events.last.isBusy, isFalse);
        expect(events.last.isEnabled, isTrue);
        await subscription.cancel();
      });

      test('reports a step replaced by the same type', () async {
        await flow.start(third(payload: 'one', input: 3));
        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();

        await flow.run(
            (scope) async => scope.setStep(third(payload: 'two', input: 99)));
        await pumpEventQueue();

        expect(events.last.payload, 'two');
        // The input the user already has is reused by default.
        expect(events.last.userInput, 3);
        expect(events.last.isCurrent, isTrue);
        expect(events.last.isBusy, isFalse);
        await subscription.cancel();
      });

      test('isCurrent turns false when the flow moves on, keeping the step',
          () async {
        await flow.start(third(input: 4));
        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();

        await flow.run((scope) async => scope.setStep(const Fourth()()));
        await pumpEventQueue();

        expect(events.last.isCurrent, isFalse);
        expect(events.last.isBusy, isFalse);
        expect(events.last.step, third(input: 4));
        await subscription.cancel();
      });

      test('keeps reporting the last seen version after moving on', () async {
        await flow.start(third());
        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();
        flow.updateUserInput(const Third(), (_) => 11);
        await pumpEventQueue();

        await flow.run((scope) async => scope.setStep(const Fourth()()));
        await pumpEventQueue();

        expect(events.last.isCurrent, isFalse);
        expect(events.last.userInput, 11);
        await subscription.cancel();
      });

      test('becomes current again when the flow comes back', () async {
        await flow.start(third(input: 2));
        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();
        await flow.run((scope) async => scope.setStep(const Fourth()()));
        await pumpEventQueue();
        expect(events.last.isCurrent, isFalse);

        await GoBackInFlow<Family>(flow)();
        await pumpEventQueue();

        expect(events.last.isCurrent, isTrue);
        expect(events.last.step, third(input: 2));
        await subscription.cancel();
      });

      test('isCurrent turns false when the flow is cleared', () async {
        await flow.start(third());
        final (:events, :subscription) = collect(observe());
        await pumpEventQueue();

        await flow.clear();
        await pumpEventQueue();

        expect(events.last.isCurrent, isFalse);
        expect(events.last.step, third());
        await subscription.cancel();
      });

      test('has no consecutive duplicates', () async {
        final observeFifth = ObserveStep(flow, const Fifth());
        await flow.start(const Fifth()(payload: 'p', userInput: TextInput('')));
        final (:events, :subscription) = collect(observeFifth());
        await pumpEventQueue();
        await flow.run((scope) async => scope
            .setStep(const Sixth()(payload: 'q', userInput: TextInput(''))));
        await pumpEventQueue();
        final afterMoving = events.length;

        // Changes of another step do not change the snapshot of Fifth.
        flow.updateUserInput(const Sixth(), (_) => const TextInput('a'));
        flow.updateUserInput(const Sixth(), (_) => const TextInput('ab'));
        await pumpEventQueue();

        expect(events.length, afterMoving);
        for (var i = 1; i < events.length; i++) {
          expect(events[i], isNot(events[i - 1]));
        }
        await subscription.cancel();
      });
    });
  });

  group('UpdateStepInput', () {
    test('updates the user input of the current step', () async {
      final update = UpdateStepInput(flow, const Third());
      await flow.start(third());

      update((value) => value + 3);

      expect(flow.state.currentStep.userInput, 3);
      expect(flow.state.history.last.userInput, 3);
    });

    test('runs the validator of the step', () async {
      final update = UpdateStepInput(flow, const ToValidate());
      await flow.start(toValidate(''));

      update((_) => validInput);
      expect(flow.state.currentStep.validationResult, isTrue);
      expect(flow.state.currentStep.userInput, validInput);

      update((_) => invalidInput);
      expect(flow.state.currentStep.validationResult, isFalse);
    });

    test('is ignored when the step is not the current one', () async {
      final update = UpdateStepInput(flow, const Third());
      await flow.start(third());
      await flow.run((scope) async => scope.setStep(const Fourth()()));
      final before = flow.state;

      expect(() => update((value) => value + 1), returnsNormally);

      expect(flow.state, before);
      expect(flow.state.history.first.userInput, 0);
    });

    test('is ignored while an action is in progress', () async {
      final update = UpdateStepInput(flow, const Third());
      await flow.start(third());
      final held = holdBusy(flow);

      update((value) => value + 1);
      expect(flow.state.currentStep.userInput, 0);

      held.gate.complete();
      await held.result;
      update((value) => value + 1);
      expect(flow.state.currentStep.userInput, 1);
    });

    test('is ignored when the flow is not started', () {
      final update = UpdateStepInput(flow, const Third());

      expect(() => update((value) => value + 1), returnsNormally);
      expect(flow.isStarted, isFalse);
    });
  });

  group('ObserveFlowStatus', () {
    late ObserveFlowStatus observe;

    setUp(() {
      observe = ObserveFlowStatus(flow);
    });

    test('current mirrors a flow that is not started', () {
      final status = observe.current;

      expect(status.isStarted, isFalse);
      expect(status.isBusy, isFalse);
      expect(status.error, isNull);
      expect(status.outcome, isNull);
      expect(status, const FlowStatus());
    });

    test('current mirrors a started, busy flow', () async {
      await flow.start(third());
      expect(observe.current.isStarted, isTrue);
      expect(observe.current.isBusy, isFalse);

      final held = holdBusy(flow);
      expect(observe.current.isBusy, isTrue);

      held.gate.complete();
      await held.result;
      expect(observe.current.isBusy, isFalse);
    });

    test('current carries the error of the flow', () async {
      await flow.start(third());
      final result = await flow.run((scope) async => scope.fail('boom'));

      expect(result, isA<ActionFailed>());
      expect(observe.current.error, same(flow.state.error));
      expect(observe.current.error!.error, 'boom');
    });

    test('stream starts with current and follows started, busy and error',
        () async {
      final (:events, :subscription) = collect(observe());
      await pumpEventQueue();
      expect(events, [const FlowStatus()]);

      await flow.start(third());
      await pumpEventQueue();
      expect(events.last.isStarted, isTrue);

      final gate = Completer<void>();
      final result = flow.run((scope) async {
        await gate.future;
        scope.fail('boom');
      });
      await pumpEventQueue();
      expect(events.last.isBusy, isTrue);

      gate.complete();
      await result;
      await pumpEventQueue();
      expect(events.last.isBusy, isFalse);
      expect(events.last.error, same(flow.state.error));
      expect(events.last.error!.error, 'boom');

      flow.clearError();
      await pumpEventQueue();
      expect(events.last.error, isNull);
      for (var i = 1; i < events.length; i++) {
        expect(events[i], isNot(events[i - 1]));
      }
      await subscription.cancel();
    });

    test('outcome is FlowCompleted with the result when an action ends it',
        () async {
      await flow.start(third());
      final (:events, :subscription) = collect(observe());
      await pumpEventQueue();

      await flow.run((scope) async => scope.end('done'));
      await pumpEventQueue();

      expect(events.last.isStarted, isFalse);
      final outcome = events.last.outcome;
      expect(outcome, isA<FlowCompleted>());
      expect((outcome! as FlowCompleted).result, 'done');
      await subscription.cancel();
    });

    test('outcome is FlowCancelled when the flow is cleared', () async {
      await flow.start(third());
      final (:events, :subscription) = collect(observe());
      await pumpEventQueue();

      await flow.clear();
      await pumpEventQueue();

      expect(events.last.isStarted, isFalse);
      expect(events.last.outcome, isA<FlowCancelled>());
      await subscription.cancel();
    });

    test('outcome is reset when the flow starts again', () async {
      await flow.start(third());
      final (:events, :subscription) = collect(observe());
      await pumpEventQueue();
      await flow.clear();
      await pumpEventQueue();
      expect(events.last.outcome, isNotNull);

      await flow.start(third());
      await pumpEventQueue();

      expect(events.last.isStarted, isTrue);
      expect(events.last.outcome, isNull);
      await subscription.cancel();
    });
  });

  group('RetryFlowAction', () {
    late RetryFlowAction retry;

    setUp(() {
      retry = RetryFlowAction(flow);
    });

    test('runs the failed action again with the same transaction id', () async {
      await flow.start(third());
      final ids = <String>[];
      var attempts = 0;
      await flow.run((scope) async {
        ids.add(scope.transactionId);
        if (attempts++ == 0) scope.fail('first');
      }, transactionId: 'tx-1');
      expect(flow.state.error, isNotNull);

      final result = await retry();

      expect(result, isA<ActionCompleted>());
      expect(ids, ['tx-1', 'tx-1']);
      expect(attempts, 2);
      expect(flow.state.error, isNull);
    });

    test('returns null when there is no error', () async {
      await flow.start(third());

      expect(await retry(), isNull);
    });

    test('returns null and keeps the error when retry is not allowed',
        () async {
      await flow.start(third());
      var runs = 0;
      await flow.run((scope) async {
        runs++;
        scope.fail('fatal', retryAllowed: false);
      });
      final error = flow.state.error;

      expect(await retry(), isNull);

      expect(runs, 1);
      expect(flow.state.error, same(error));
    });

    test('returns null when the flow is not started', () async {
      expect(await retry(), isNull);
    });
  });

  group('DismissFlowError', () {
    late DismissFlowError dismiss;

    setUp(() {
      dismiss = DismissFlowError(flow);
    });

    test('clears the error', () async {
      await flow.start(third());
      await flow.run((scope) async => scope.fail('boom'));
      expect(flow.state.error, isNotNull);

      dismiss();

      expect(flow.state.error, isNull);
    });

    test('clears the error when it is the one passed as only', () async {
      await flow.start(third());
      await flow.run((scope) async => scope.fail('boom'));

      dismiss(flow.state.error);

      expect(flow.state.error, isNull);
    });

    test('leaves a different, newer error untouched', () async {
      await flow.start(third());
      var attempts = 0;
      await flow.run((scope) async => scope.fail('error ${++attempts}'));
      final older = flow.state.error!;
      await flow.retry();
      final newer = flow.state.error!;
      expect(newer, isNot(same(older)));

      dismiss(older);
      expect(flow.state.error, same(newer));

      dismiss(newer);
      expect(flow.state.error, isNull);
    });

    test('does nothing without an error', () async {
      await flow.start(third());
      final before = flow.state;

      dismiss();

      expect(flow.state, same(before));
    });

    test('does nothing when the flow is not started', () {
      expect(() => dismiss(), returnsNormally);
      expect(flow.isStarted, isFalse);
    });
  });

  group('ObserveFlowNavigation', () {
    late ObserveFlowNavigation<Family> observe;

    setUp(() {
      observe = ObserveFlowNavigation<Family>(flow);
    });

    test('the stack mirrors the history', () async {
      await flow.start(const First()());
      await flow.run((scope) async {
        scope.setStep(const Second()());
        scope.setStep(third());
      });

      expect(observe.current.stack,
          [const First(), const Second(), const Third()]);
      expect(observe.current.isStarted, isTrue);

      await GoBackInFlow<Family>(flow)();
      expect(observe.current.stack, [const First(), const Second()]);
    });

    test('a flow without history has a single entry', () async {
      final flat = TestFlow(historyEnabled: false);
      final flatObserve = ObserveFlowNavigation<Family>(flat);
      await flat.start(const First()());
      await flat.run((scope) async => scope.setStep(const Second()()));

      expect(flatObserve.current.stack, [const Second()]);
    });

    test('the stack is empty when the flow is not started', () {
      expect(observe.current.stack, isEmpty);
      expect(observe.current.isStarted, isFalse);
      expect(observe.current.isBusy, isFalse);
    });

    test('isBusy mirrors an action in progress', () async {
      await flow.start(const First()());
      expect(observe.current.isBusy, isFalse);

      final held = holdBusy(flow);
      expect(observe.current.isBusy, isTrue);

      held.gate.complete();
      await held.result;
      expect(observe.current.isBusy, isFalse);
    });

    test('stream starts with current and follows the flow', () async {
      final (:events, :subscription) = collect(observe());
      await pumpEventQueue();
      expect(events.single.stack, isEmpty);

      await flow.start(const First()());
      await pumpEventQueue();
      expect(events.last.stack, [const First()]);

      await flow.run((scope) async => scope.setStep(const Second()()));
      await pumpEventQueue();
      expect(events.last.stack, [const First(), const Second()]);
      expect(events.last.isBusy, isFalse);

      final held = holdBusy(flow);
      await pumpEventQueue();
      expect(events.last.isBusy, isTrue);
      held.gate.complete();
      await held.result;
      await pumpEventQueue();
      expect(events.last.isBusy, isFalse);

      await flow.clear();
      await pumpEventQueue();
      expect(events.last.stack, isEmpty);
      await subscription.cancel();
    });

    test('emits nothing when only the user input changes', () async {
      await flow.start(third());
      final (:events, :subscription) = collect(observe());
      await pumpEventQueue();
      expect(events.length, 1);

      flow.updateUserInput(const Third(), (value) => value + 1);
      flow.updateUserInput(const Third(), (value) => value + 1);
      await pumpEventQueue();

      expect(events.length, 1);
      await subscription.cancel();
    });
  });

  group('GoBackInFlow', () {
    late GoBackInFlow<Family> goBack;

    setUp(() {
      goBack = GoBackInFlow<Family>(flow);
    });

    test('goes back one step', () async {
      await flow.start(const First()());
      await flow.run((scope) async {
        scope.setStep(const Second()());
        scope.setStep(third());
      });

      final result = await goBack();

      expect(result, isA<ActionCompleted>());
      expect(flow.state.currentStep.type, const Second());
      expect(flow.state.history.map((step) => step.type),
          [const First(), const Second()]);
    });

    test('does nothing on the first step but still completes', () async {
      await flow.start(const First()());
      final before = flow.state.history;

      final result = await goBack();

      expect(result, isA<ActionCompleted>());
      expect(flow.state.currentStep.type, const First());
      expect(flow.state.history, before);
      expect(flow.state.error, isNull);
    });

    test('is rejected while an action is in progress', () async {
      await flow.start(const First()());
      await flow.run((scope) async => scope.setStep(const Second()()));
      final held = holdBusy(flow);

      final result = await goBack();

      expect(result, rejectedWith(RejectionReason.anotherActionInProgress));
      expect(flow.state.currentStep.type, const Second());
      held.gate.complete();
      await held.result;
    });

    test('is rejected when the flow is not started', () async {
      expect(await goBack(), rejectedWith(RejectionReason.flowNotStarted));
    });
  });
}
