import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('start', () {
    test(
        'given flow is not initialized, when start is invoked, start the flow and set initial step',
        () async {
      final flow = TestFlow(historyEnabled: false);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
      expect(flow.isStarted, isFalse);
      expect(flow.stateOrNull, isNull);

      final step = const First()();
      await flow.start(step);

      expect(flow.lifecycle, isA<FlowStarted>());
      expect(flow.lifecycle.sessionId, isNotEmpty);
      expect(flow.isStarted, isTrue);
      expect(flow.state.currentStep, step);
      expect(flow.state.currentType, const First());
      expect(flow.state.isAnyOperationInProgress, isFalse);
      expect(flow.state.error, isNull);
    });

    test('state throws IllegalFlowStateException while the flow is not started',
        () {
      final flow = TestFlow();
      expect(() => flow.state, throwsA(isA<IllegalFlowStateException>()));
    });

    test('with history enabled the initial step is the only history entry',
        () async {
      final flow = TestFlow(historyEnabled: true);
      final step = const First()();

      await flow.start(step);

      expect(flow.state.history, [step]);
      expect(flow.state.canGoBack, isFalse);
    });

    test('with history disabled the history stays empty', () async {
      final flow = TestFlow(historyEnabled: false);

      await flow.start(const First()());

      expect(flow.state.history, isEmpty);
    });

    test(
        'given validation is required, when start is invoked, the initial step should be validated',
        () async {
      final flow1 = TestFlow(historyEnabled: false);
      final flow2 = TestFlow(historyEnabled: false);

      await flow1.start(toValidate(invalidInput), validateUserInput: true);
      await flow2.start(toValidate(validInput), validateUserInput: true);

      expect(flow1.requireStep(const ToValidate()).validationResult, false);
      expect(flow2.requireStep(const ToValidate()).validationResult, true);
    });

    test('without validateUserInput the initial step is not validated',
        () async {
      final flow = TestFlow();

      await flow.start(toValidate(validInput));

      expect(flow.requireStep(const ToValidate()).validationResult, false);
    });

    test(
        'given validation is required, when startWithHistory is invoked, the initial steps history should be validated',
        () async {
      final flow = TestFlow(historyEnabled: true);

      await flow.startWithHistory([
        toValidate(validInput),
        toValidate(invalidInput),
      ], validateUserInput: true);

      final history = flow.state.history;
      expect(history[0].validationResult, true);
      expect(history[1].validationResult, false);
      // The current step is the last one.
      expect(flow.state.currentStep.validationResult, false);
      expect(flow.state.currentStep, history.last);
    });

    test('startWithHistory makes the last step current and keeps the history',
        () async {
      final flow = TestFlow(historyEnabled: true);
      final history = <AnyStep>[
        const First()(),
        const Third()(payload: 'p', userInput: 3),
        const Second()(),
      ];

      await flow.startWithHistory(history);

      expect(flow.state.history, history);
      expect(flow.state.currentStep, const Second()());
      expect(flow.state.canGoBack, isTrue);
    });

    test('startWithHistory without history support is refused', () async {
      final flow = TestFlow(historyEnabled: false);

      await expectLater(
        Future.sync(() => flow.startWithHistory([const First()()])),
        throwsA(isA<IllegalFlowException>()),
      );
      expect(flow.isStarted, isFalse);
    });

    test('startWithHistory with an empty history is refused', () async {
      final flow = TestFlow();

      await expectLater(
        Future.sync(() => flow.startWithHistory([])),
        throwsA(isA<ArgumentError>()),
      );
      expect(flow.isStarted, isFalse);
    });

    test(
        'given flow is started, when start is invoked, IllegalFlowStateException is thrown and step is not set',
        () async {
      final flow = TestFlow();
      final step1 = const First()();
      await flow.start(step1);

      await expectLater(flow.start(const Second()()),
          throwsA(isA<IllegalFlowStateException>()));
      await expectLater(
          Future.sync(() => flow.startWithHistory([const Second()()])),
          throwsA(isA<IllegalFlowStateException>()));

      expect(flow.state.currentStep, step1);
      expect(flow.state.history, [step1]);
    });

    test('a step of another family is refused and the flow stays not started',
        () async {
      final flow = TestFlow();

      await expectLater(
          flow.start(const Foreign()()), throwsA(isA<IllegalFlowException>()));
      await expectLater(
          Future.sync(() => flow
              .startWithHistory(<AnyStep>[const First()(), const Foreign()()])),
          throwsA(isA<IllegalFlowException>()));

      expect(flow.isStarted, isFalse);
      expect(flow.stateOrNull, isNull);
    });

    test('each start opens a new session', () async {
      final flow = TestFlow();
      await flow.start(const First()());
      final firstSession = flow.lifecycle.sessionId;
      await flow.clear();

      await flow.start(const First()());

      expect(flow.lifecycle.sessionId, isNot(firstSession));
    });

    test(
        'given flow is being cleared, when start is invoked, await clearing before starting the flow again',
        () async {
      final flow = TestFlow();
      final step1 = const First()();
      final step2 = const Second()();
      final gate = Completer<void>();
      await flow.start(step1);

      // A running action that cannot be interrupted keeps the flow clearing.
      final actionResult = flow.run((scope) async => await gate.future);
      final cleared = flow.clear();
      Object? startResult;
      var startCompleted = false;
      final started = flow.start(step2).then((_) {
        startCompleted = true;
        startResult = 'done';
      });
      await pumpEventQueue();

      expect(startCompleted, isFalse);
      expect(startResult, isNull);
      expect(flow.lifecycle, isA<FlowClearing>());
      expect(flow.state.currentStep, step1);

      gate.complete();
      await started;
      await cleared;

      expect(await actionResult, isA<ActionCancelled>());
      expect(flow.lifecycle, isA<FlowStarted>());
      expect(flow.state.currentStep, step2);
      expect(flow.state.history, [step2]);
      expect(flow.state.isAnyOperationInProgress, isFalse);
    });
  });
}
