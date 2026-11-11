import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('restart', () {
    test(
        'given history enabled, when restart(step) is invoked, steps history is cleared and initial step is set',
        () async {
      final flow = TestFlow(historyEnabled: true);
      final stepOne = const First()();
      final stepTwo = const Second()();
      final stepThree = const Fourth()();
      await flow.start(stepOne);

      final result = await flow.run((scope) async {
        scope.setStep(stepTwo);
        scope.restart(stepThree);
      });

      expect(result, completedWith(stepThree));
      expect(flow.state.currentStep, stepThree);
      expect(flow.state.history.first, stepThree);
      expect(flow.state.history, hasLength(1));
    });

    test(
        'given history disabled, when restart(step) is invoked, history is left empty and step is set',
        () async {
      final flow = TestFlow(historyEnabled: false);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.restart(const Fourth()());
      });

      expect(flow.state.currentStep, const Fourth()());
      expect(flow.state.history, isEmpty);
    });

    test(
        'when restart(step) is invoked with a step of another family, IllegalFlowException is thrown',
        () async {
      final flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      final thrown = await thrownInAction(
          flow, (scope) => scope.restart(const Foreign()()));

      expect(thrown, isA<IllegalFlowException>());
      expect(flow.state.currentStep, const First()());
      expect(flow.state.history, [const First()()]);
    });

    test('restart opens a new session and the action keeps running', () async {
      final flow = TestFlow();
      await flow.start(const First()());
      final oldSession = flow.lifecycle.sessionId;
      final log = <String>[];

      final result = await flow.run((scope) async {
        scope.restart(const Second()());
        log.add('after restart');
        expect(flow.state.isAnyOperationInProgress, isTrue);
        scope.setStep(const Fourth()());
      });

      expect(log, ['after restart']);
      expect(result, completedWith(const Fourth()()));
      expect(flow.lifecycle, isA<FlowStarted>());
      expect(flow.lifecycle.sessionId, isNot(oldSession));
      expect(flow.state.history, [const Second()(), const Fourth()()]);
      expect(flow.state.isAnyOperationInProgress, isFalse);
    });

    test('restart does not publish an outcome', () async {
      final flow = TestFlow();
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      await flow.start(const First()());

      await inAction(flow, (scope) => scope.restart(const Second()()));
      await pumpEventQueue();

      expect(outcomes, isEmpty);
    });

    test('restart does not reuse the user input of the previous step',
        () async {
      final flow = TestFlow();
      await flow.start(const Third()(payload: 'a', userInput: 1));

      await inAction(flow,
          (scope) => scope.restart(const Third()(payload: 'b', userInput: 2)));

      expect(flow.state.currentStep, const Third()(payload: 'b', userInput: 2));
    });

    test('restart clears the recorded action error of the old session',
        () async {
      final flow = TestFlow();
      await flow.start(const First()());
      await flow.run((scope) async => scope.fail('boom'));
      expect(flow.state.error, isNotNull);

      await inAction(flow, (scope) => scope.restart(const Second()()));

      expect(flow.state.error, isNull);
    });
  });
}
