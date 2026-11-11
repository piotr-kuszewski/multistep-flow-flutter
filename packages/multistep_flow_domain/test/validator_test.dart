import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Records the contexts it is called with.
class _Recorder extends UserInputValidator<String, bool> {
  _Recorder(this.contexts);

  final List<ValidationContext<String, bool>> contexts;

  @override
  bool validate(ValidationContext<String, bool> context) {
    contexts.add(context);
    return true;
  }
}

/// Valid when the input equals the input of the first step in the history
/// ("repeat the passcode").
class _MatchesFirstStep extends UserInputValidator<String, bool> {
  const _MatchesFirstStep();

  @override
  bool validate(ValidationContext<String, bool> context) {
    final first = context.flowState.history.first;
    return context.newUserInput == first.userInput;
  }
}

void main() {
  group('CompositeUserInputValidator', () {
    late FormValidator validator;

    Step<void, FormData, FormErrors> formStep(
      FormData input, {
      FormErrors result = const FormErrors(),
    }) =>
        const FormStep()(
            userInput: input, validationResult: result, validator: validator);

    setUp(() {
      validator = FormValidator();
    });

    test('on an update only the changed fields are validated again', () async {
      final flow = TestFlow();
      await flow.start(formStep(const FormData(zip: '12345', city: 'Paris')));

      flow.updateUserInput(
          const FormStep(), (input) => input.copyWith(zip: '1'));

      expect(validator.zipCalls, ['1']);
      expect(validator.cityCalls, isEmpty);
      expect(flow.requireStep(const FormStep()).validationResult,
          const FormErrors(zip: 'Invalid ZIP'));
    });

    test('results of fields that did not change are kept', () async {
      final flow = TestFlow();
      await flow.start(formStep(const FormData(zip: '1', city: ''),
          result: const FormErrors(zip: 'Invalid ZIP', city: 'City required')));

      flow.updateUserInput(
          const FormStep(), (input) => input.copyWith(city: 'Paris'));

      expect(validator.cityCalls, ['Paris']);
      expect(validator.zipCalls, isEmpty);
      expect(flow.requireStep(const FormStep()).validationResult,
          const FormErrors(zip: 'Invalid ZIP'));
    });

    test('an update that changes both fields validates both', () async {
      final flow = TestFlow();
      await flow.start(formStep(const FormData()));

      flow.updateUserInput(const FormStep(),
          (input) => input.copyWith(zip: '12345', city: 'Paris'));

      expect(validator.zipCalls, ['12345']);
      expect(validator.cityCalls, ['Paris']);
      expect(flow.requireStep(const FormStep()).validationResult,
          const FormErrors());
    });

    test('an update that leaves every field as it was validates nothing',
        () async {
      final flow = TestFlow();
      const stale = FormErrors(zip: 'stale');
      await flow.start(
          formStep(const FormData(zip: '12345', city: 'Paris'), result: stale));

      flow.updateUserInput(const FormStep(), (input) => input.copyWith());

      expect(validator.zipCalls, isEmpty);
      expect(validator.cityCalls, isEmpty);
      expect(flow.requireStep(const FormStep()).validationResult, stale);
    });

    test('on a full validation at start all fields are validated', () async {
      final flow = TestFlow();

      await flow.start(
          formStep(const FormData(zip: '12345', city: ''),
              result: const FormErrors(zip: 'stale', city: 'stale')),
          validateUserInput: true);

      expect(validator.zipCalls, ['12345']);
      expect(validator.cityCalls, ['']);
      expect(flow.requireStep(const FormStep()).validationResult,
          const FormErrors(city: 'City required'));
    });

    test('on a full validation in setStep all fields are validated', () async {
      final flow = TestFlow();
      await flow.start(const First()());

      await inAction(
          flow,
          (scope) => scope.setStep(
              formStep(const FormData(zip: '1', city: 'Paris'),
                  result: const FormErrors(city: 'stale')),
              reuseUserInput: false,
              validateUserInput: true));

      expect(validator.zipCalls, ['1']);
      expect(validator.cityCalls, ['Paris']);
      expect(flow.requireStep(const FormStep()).validationResult,
          const FormErrors(zip: 'Invalid ZIP'));
    });

    test('a full validation of a history validates every step', () async {
      final flow = TestFlow();

      await flow.startWithHistory([
        formStep(const FormData(zip: '1', city: 'A')),
        formStep(const FormData(zip: '12345', city: '')),
      ], validateUserInput: true);

      expect(flow.state.history.map((s) => s.validationResult), [
        const FormErrors(zip: 'Invalid ZIP'),
        const FormErrors(city: 'City required'),
      ]);
    });

    test('a validator without fields returns the current result', () {
      final empty = _EmptyComposite();
      final context = ValidationContext<String, int>(
        currentUserInput: 'a',
        newUserInput: 'b',
        currentValidationResult: 7,
        flowState: FlowState<Family>(
            currentStep: const First()(),
            history: const [],
            lifecycle: const FlowStarted('s')),
        isFullValidation: true,
      );

      expect(empty.validate(context), 7);
    });
  });

  group('ValidationContext', () {
    test(
        'an update passes old and new input, the current result and isFullValidation=false',
        () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow();
      await flow.start(const ToValidate()(
          userInput: 'old', validationResult: true, validator: null));
      await inAction(
          flow,
          (scope) => scope.setStep(
              const ToValidate()(
                  userInput: 'old',
                  validationResult: true,
                  validator: _Recorder(contexts)),
              reuseUserInput: false));
      contexts.clear();

      flow.updateUserInput(const ToValidate(), (_) => 'new');

      final context = contexts.single;
      expect(context.currentUserInput, 'old');
      expect(context.newUserInput, 'new');
      expect(context.currentValidationResult, true);
      expect(context.isFullValidation, isFalse);
    });

    test(
        'a full validation passes the same input as old and new and isFullValidation=true',
        () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow();

      await flow.start(
          const ToValidate()(
              userInput: 'x',
              validationResult: false,
              validator: _Recorder(contexts)),
          validateUserInput: true);

      final context = contexts.single;
      expect(context.currentUserInput, 'x');
      expect(context.newUserInput, 'x');
      expect(context.currentValidationResult, false);
      expect(context.isFullValidation, isTrue);
    });

    test('flowState lets a validator read earlier steps on update', () async {
      final flow = TestFlow();
      await flow.start(
          const ToValidate()(userInput: 'secret', validationResult: false));
      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(const ToValidate()(
            userInput: '',
            validationResult: false,
            validator: _MatchesFirstStep()));
      });

      flow.updateUserInput(const ToValidate(), (_) => 'wrong');
      expect(flow.requireStep(const ToValidate()).validationResult, false);

      flow.updateUserInput(const ToValidate(), (_) => 'secret');
      expect(flow.requireStep(const ToValidate()).validationResult, true);
    });

    test(
        'flowState lets a validator read earlier steps when the flow starts with a history',
        () async {
      final flow = TestFlow();

      await flow.startWithHistory(<AnyStep>[
        const ToValidate()(userInput: 'secret', validationResult: false),
        const Second()(),
        const ToValidate()(
            userInput: 'secret',
            validationResult: false,
            validator: _MatchesFirstStep()),
      ], validateUserInput: true);

      expect(flow.state.currentStep.validationResult, true);
    });

    test('while a step is set, flowState is the state as it will be afterwards',
        () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow();
      await flow.start(const First()());
      final step = const ToValidate()(
          userInput: 'abc',
          validationResult: false,
          validator: _Recorder(contexts));

      await inAction(
          flow,
          (scope) => scope.setStep(step,
              reuseUserInput: false, validateUserInput: true));

      final seen = contexts.single.flowState;
      expect(seen.currentStep.type, const ToValidate());
      expect(
          seen.history.map((s) => s.type), [const First(), const ToValidate()]);
      expect(seen.lifecycle, flow.lifecycle);
    });

    test('with history disabled the history in flowState is empty', () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow(historyEnabled: false);

      await flow.start(
          const ToValidate()(
              userInput: 'x',
              validationResult: false,
              validator: _Recorder(contexts)),
          validateUserInput: true);

      expect(contexts.single.flowState.history, isEmpty);
      expect(contexts.single.flowState.currentStep.userInput, 'x');
    });
  });

  group('when the validator runs', () {
    test('not when a step is set without validateUserInput', () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow();
      await flow.start(const First()());

      await inAction(
          flow,
          (scope) => scope.setStep(const ToValidate()(
              userInput: 'x',
              validationResult: false,
              validator: _Recorder(contexts))));

      expect(contexts, isEmpty);
    });

    test('not when a flow is started without validateUserInput', () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow();

      await flow.start(const ToValidate()(
          userInput: 'x',
          validationResult: false,
          validator: _Recorder(contexts)));

      expect(contexts, isEmpty);
    });

    test('not when the history is replaced', () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow();
      await flow.start(const First()());

      await inAction(
          flow,
          (scope) => scope.setHistory(<AnyStep>[
                const ToValidate()(
                    userInput: 'x',
                    validationResult: false,
                    validator: _Recorder(contexts))
              ]));

      expect(contexts, isEmpty);
    });

    test('once per user input update', () async {
      final contexts = <ValidationContext<String, bool>>[];
      final flow = TestFlow();
      await flow.start(const ToValidate()(
          userInput: '',
          validationResult: false,
          validator: _Recorder(contexts)));

      flow.updateUserInput(const ToValidate(), (_) => 'a');
      flow.updateUserInput(const ToValidate(), (_) => 'ab');

      expect(contexts, hasLength(2));
    });
  });
}

class _EmptyComposite extends CompositeUserInputValidator<String, int> {}
