import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestFlow flow;

  Step<String, int, void> third(String payload, int input) =>
      const Third()(payload: payload, userInput: input);

  group('setStep', () {
    test(
        'when set step is called with a step of another step family, IllegalFlowException is thrown',
        () async {
      flow = TestFlow(historyEnabled: false);
      await flow.start(const First()());

      final thrown = await thrownInAction(
          flow, (scope) => scope.setStep(const Foreign()()));

      expect(thrown, isA<IllegalFlowException>());
      expect(flow.state.currentStep, const First()());
    });

    test(
        'when the history is disabled and new step is set then history is empty',
        () async {
      flow = TestFlow(historyEnabled: false);
      await flow.start(const First()());

      await inAction(flow, (scope) => scope.setStep(const Second()()));

      expect(flow.state.currentStep, const Second()());
      expect(flow.state.history, isEmpty);
    });

    test(
        'when the history is enabled and new step is set then history is not empty and contains previous step',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) => scope.setStep(const Second()()));

      expect(flow.state.currentStep, const Second()());
      expect(flow.state.history, [const First()(), const Second()()]);
    });

    test(
        'when history is enabled and new step is set then history has all steps',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5));
      });

      expect(flow.state.currentStep, third('test', 5));
      expect(flow.state.history,
          [const First()(), const Second()(), third('test', 5)]);
    });

    test('when history is disabled and same step is set then history is empty',
        () async {
      flow = TestFlow(historyEnabled: false);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5));
        scope.setStep(third('updated', 10));
      });

      // The user input of the step on screen is reused.
      expect(flow.state.currentStep, third('updated', 5));
      expect(flow.state.history, isEmpty);
    });

    test(
        'when same step is set without reusing user input then step is replaced',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5));
        scope.setStep(third('updated', 10), reuseUserInput: false);
      });

      expect(flow.state.currentStep, third('updated', 10));
      expect(flow.state.history,
          [const First()(), const Second()(), third('updated', 10)]);
    });

    test(
        'when same step is set and reuse input is requested then step is replaced with previous user input',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5));
        scope.setStep(third('updated', 10), reuseUserInput: true);
      });

      expect(flow.state.currentStep, third('updated', 5));
      expect(flow.state.history,
          [const First()(), const Second()(), third('updated', 5)]);
    });

    test(
        'when same step is set and reuse input is not specified then step is replaced with previous user input',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5));
        scope.setStep(third('updated', 10));
      });

      expect(flow.state.currentStep, third('updated', 5));
      expect(flow.state.history,
          [const First()(), const Second()(), third('updated', 5)]);
    });

    test(
        'a step of another type is appended even when reuseUserInput is requested',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(third('test', 5));

      await inAction(flow, (scope) {
        scope.setStep(const Second()(), reuseUserInput: true);
        scope.setStep(third('again', 1), reuseUserInput: true);
      });

      // The previous step is a Second, so nothing is reused from the first Third.
      expect(flow.state.currentStep, third('again', 1));
      expect(flow.state.history,
          [third('test', 5), const Second()(), third('again', 1)]);
    });

    test('setStep during the action is visible to the flow state immediately',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        expect(flow.state.currentStep, const Second()());
        expect(flow.state.isAnyOperationInProgress, isTrue);
      });
    });

    test(
        'when history clear is requested to step that is not in history then error is thrown',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      final thrown = await thrownInAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5),
            clearHistoryTo: const Fourth(), clearHistoryInclusive: false);
      });

      expect(thrown, isA<ArgumentError>());
      // Nothing was changed by the failed call.
      expect(flow.state.history, [const First()(), const Second()()]);
    });

    test(
        'when history clear is requested to a step instance that is not in history then error is thrown',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      final thrown = await thrownInAction(
          flow,
          (scope) => scope.setStep(const Second()(),
              clearHistoryToStep: third('missing', 1)));

      expect(thrown, isA<ArgumentError>());
      expect(flow.state.history, [const First()()]);
    });

    test(
        'when history clear is requested with history disabled then error is thrown',
        () async {
      flow = TestFlow(historyEnabled: false);
      await flow.start(const First()());

      final thrown = await thrownInAction(
          flow,
          (scope) =>
              scope.setStep(const Second()(), clearHistoryTo: const First()));

      expect(thrown, isA<ArgumentError>());
    });

    test(
        'when history clear is requested to step that is in history then history is cleared',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5),
            clearHistoryTo: const First(), clearHistoryInclusive: false);
      });

      expect(flow.state.currentStep, third('test', 5));
      expect(flow.state.history, [const First()(), third('test', 5)]);
    });

    test(
        'when inclusive clear history is requested then history is cleared inclusively',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('test', 5),
            clearHistoryTo: const First(), clearHistoryInclusive: true);
      });

      expect(flow.state.currentStep, third('test', 5));
      expect(flow.state.history, [third('test', 5)]);
    });

    test(
        'when history clear is requested with reusing user input then history is cleared and step has previous user input',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(third('test', 5));

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('updated', 10),
            reuseUserInput: true,
            clearHistoryTo: const Third(),
            clearHistoryInclusive: false);
      });

      expect(flow.state.currentStep, third('updated', 5));
      expect(flow.state.history, [third('updated', 5)]);
    });

    test(
        'when history clear is requested to the same type with inclusive set then history is cleared inclusively and step is added to history',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(third('test', 5));

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('updated', 10),
            clearHistoryTo: const Third(), clearHistoryInclusive: true);
      });

      // The cleared step is gone, so there is nothing to reuse input from.
      expect(flow.state.currentStep, third('updated', 10));
      expect(flow.state.history, [third('updated', 10)]);
    });

    test(
        'when history clear is requested to the same type and reuse input is set to false then history is cleared and step does not have old user input',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(third('test', 5));

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('updated', 10),
            reuseUserInput: false,
            clearHistoryTo: const Third(),
            clearHistoryInclusive: false);
      });

      expect(flow.state.currentStep, third('updated', 10));
      expect(flow.state.history, [third('updated', 10)]);
    });

    test('clearHistoryTo picks the most recent step of that type', () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(third('one', 1));
        scope.setStep(const Second()());
        scope.setStep(third('two', 2));
        scope.setStep(const Fourth()());
        scope.setStep(const Fifth()(payload: 'p', userInput: TextInput('x')),
            clearHistoryTo: const Third(), clearHistoryInclusive: false);
      });

      expect(flow.state.history, [
        const First()(),
        third('one', 1),
        const Second()(),
        third('two', 2),
        const Fifth()(payload: 'p', userInput: TextInput('x')),
      ]);
    });

    test(
        'when history clear is requested to the specific step then history is cleared to the specific step',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(third('test', 5));

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('updated-1', 10));
        scope.setStep(third('updated-2', 15),
            reuseUserInput: false,
            clearHistoryToStep: third('test', 5),
            clearHistoryInclusive: false);
      });

      expect(flow.state.currentStep, third('updated-2', 15));
      expect(flow.state.history, [third('updated-2', 15)]);
    });

    test(
        'when history clear is requested to the specific step and reuse input is requested then history is cleared to the specific step and input is transferred',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(third('test', 5));

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('updated-1', 10));
        scope.setStep(third('updated-2', 15),
            reuseUserInput: true,
            clearHistoryToStep: third('test', 5),
            clearHistoryInclusive: false);
      });

      expect(flow.state.currentStep, third('updated-2', 5));
      expect(flow.state.history, [third('updated-2', 5)]);
    });

    test(
        'when reuse input is not explicitly specified then input is transferred',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(third('test', 5));

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('updated-1', 10));
        scope.setStep(third('updated-2', 15),
            clearHistoryToStep: third('test', 5), clearHistoryInclusive: false);
      });

      expect(flow.state.currentStep, third('updated-2', 5));
      expect(flow.state.history, [third('updated-2', 5)]);
    });

    test(
        'when inclusive history clear is requested to specific step then history is cleared to the specific step along with that step',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(third('test', 5));
        scope.setStep(const Second()());
        scope.setStep(third('updated', 10),
            clearHistoryToStep: const First()(), clearHistoryInclusive: true);
      });

      expect(flow.state.currentStep, third('updated', 10));
      expect(flow.state.history, [third('updated', 10)]);
    });

    test(
        'non-inclusive clear to a specific step keeps the steps before and including it',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('x', 1));
        scope.setStep(const Fourth()(), clearHistoryToStep: const Second()());
      });

      expect(flow.state.history,
          [const First()(), const Second()(), const Fourth()()]);
    });
  });

  group('setStep validation', () {
    test(
        'when step validation is requested and user input NOT reused, validate the new step',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(toValidate(validInput),
            reuseUserInput: false, validateUserInput: true);
      });

      expect(flow.state.currentStep.validationResult, true);
      expect(flow.state.history.last.validationResult, true);
    });

    test(
        'when step validation is requested, user input not reused and steps history disabled, validate the new step',
        () async {
      flow = TestFlow(historyEnabled: false);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(toValidate(validInput),
            reuseUserInput: false, validateUserInput: true);
      });

      expect(flow.state.currentStep.validationResult, true);
      expect(flow.state.history, isEmpty);
    });

    test('an invalid input is validated to false', () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(toValidate(invalidInput, result: true),
            reuseUserInput: false, validateUserInput: true);
      });

      expect(flow.state.currentStep.validationResult, false);
    });

    test(
        'when step validation and history clearing is requested but reusing user input NOT requested, validate the new step',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(toValidate(validInput),
            reuseUserInput: false,
            clearHistoryTo: const First(),
            clearHistoryInclusive: true,
            validateUserInput: true);
      });

      expect(flow.state.currentStep.validationResult, true);
      expect(flow.state.history[0].validationResult, true);
      expect(flow.state.history, hasLength(1));
    });

    test(
        'when step validation is requested and user input should be reused, do not revalidate the new step',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(toValidate(validInput),
            reuseUserInput: true, validateUserInput: true);
      });

      // The previous step was of another type, so nothing is reused and the
      // step is not validated: reuse and validation exclude each other.
      expect(flow.state.currentStep.validationResult, false);
    });

    test('when step validation is not requested the validator does not run',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(const First()());

      await inAction(flow, (scope) {
        scope.setStep(toValidate(validInput), reuseUserInput: false);
      });

      expect(flow.state.currentStep.validationResult, false);
    });

    test(
        'when step validation, reusing user input and history clearing is requested, do not validate the new step but use current validation result',
        () async {
      flow = TestFlow(historyEnabled: true);
      await flow.start(toValidate(validInput));

      await inAction(flow, (scope) {
        scope.setStep(toValidate(validInput, result: true),
            reuseUserInput: true,
            clearHistoryTo: const ToValidate(),
            clearHistoryInclusive: false,
            validateUserInput: true);
      });

      expect(flow.state.currentStep.validationResult, false);
      expect(flow.state.history[0].validationResult, false);
    });
  });
}
