import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestFlow flow;

  Step<void, TextInput, bool> profile(String text, {bool valid = true}) =>
      const Profile()(userInput: TextInput(text), validationResult: valid);

  setUp(() {
    flow = TestFlow(historyEnabled: false);
  });

  group('updateUserInput', () {
    test(
        'given flow is started, when updateUserInput is called with matching step, update user input',
        () async {
      await flow.start(profile('one'));

      flow.updateUserInput(
          const Profile(), (input) => input.copyWith(text: 'two'));

      expect(flow.requireStep(const Profile()).userInput.text, 'two');
    });

    test('the mutator receives the current input', () async {
      await flow.start(profile('one'));
      final seen = <String>[];

      flow.updateUserInput(const Profile(), (input) {
        seen.add(input.text);
        return TextInput('${input.text}!');
      });
      flow.updateUserInput(const Profile(), (input) {
        seen.add(input.text);
        return input;
      });

      expect(seen, ['one', 'one!']);
    });

    test(
        'given flow is started, when updateUserInput is called with not matching step, throw an exception',
        () async {
      await flow.start(profile('one'));

      expect(() => flow.updateUserInput(const Third(), (input) => input),
          throwsA(isA<ArgumentError>()));
      expect(flow.requireStep(const Profile()).userInput.text, 'one');
    });

    test(
        'given flow is not started, when updateUserInput is called, throw an error',
        () {
      expect(
          () => flow.updateUserInput(
              const Profile(), (input) => input.copyWith(text: 'two')),
          throwsA(isA<IllegalFlowStateException>()));
    });

    test(
        'given flow is started, when updateUserInput is called with not matching but similar step, throw an exception',
        () async {
      // Third and Eighth are both <.., int, ..> but are different types.
      await flow.start(const Third()(payload: 'p', userInput: 1));

      expect(() => flow.updateUserInput(const Eighth(), (input) => input),
          throwsA(isA<ArgumentError>()));
    });

    test(
        'given in whenStep scope, when updateUserInput is called, update user input',
        () async {
      await flow.start(profile('one'));

      flow.whenStep(const Profile(), (step) {
        flow.updateUserInput(
            const Profile(), (input) => input.copyWith(text: 'two'));
      });

      expect(flow.requireStep(const Profile()).userInput.text, 'two');
    });

    test(
        'given in whenStep scope and step has changed in the meantime, when updateUserInput is called, then error is thrown',
        () async {
      await flow.start(profile('one'));
      Object? thrown;
      Future<ActionResult>? change;

      flow.whenStep(const Profile(), (step) {
        // The action runs synchronously up to its first await.
        change = flow.run((scope) async =>
            scope.setStep(const Third()(payload: 'p', userInput: 5)));
        try {
          flow.updateUserInput(
              const Profile(), (input) => input.copyWith(text: 'two'));
        } catch (error) {
          thrown = error;
        }
      }, skipIfAnyOperationInProgress: false);
      await change;

      expect(thrown, isA<ArgumentError>());
      expect(flow.state.currentStep, const Third()(payload: 'p', userInput: 5));
    });

    test(
        'given the step has changed to a different type that looks alike, when updateUserInput is called, then error is thrown',
        () async {
      await flow.start(const Fifth()(payload: 'p', userInput: TextInput('a')));
      await inAction(
          flow,
          (scope) => scope
              .setStep(const Sixth()(payload: 'p', userInput: TextInput('a'))));

      expect(() => flow.updateUserInput(const Fifth(), (input) => input),
          throwsA(isA<ArgumentError>()));
    });

    test('the update is published in the state', () async {
      await flow.start(profile('one'));
      final inputs = <String>[];
      final sub = flow.states.listen((state) =>
          inputs.add((state.currentStep.userInput as TextInput).text));

      flow.updateUserInput(
          const Profile(), (input) => input.copyWith(text: 'two'));
      await pumpEventQueue();
      await sub.cancel();

      expect(inputs, ['one', 'two']);
    });

    test(
        'with history enabled the history entry of the current step is updated too',
        () async {
      final withHistory = TestFlow(historyEnabled: true);
      await withHistory.start(const First()());
      await inAction(withHistory, (scope) => scope.setStep(profile('one')));

      withHistory.updateUserInput(
          const Profile(), (input) => input.copyWith(text: 'two'));

      expect(withHistory.state.history, [const First()(), profile('two')]);
      expect(withHistory.state.currentStep, withHistory.state.history.last);
    });

    test('with history disabled the history stays empty', () async {
      await flow.start(profile('one'));

      flow.updateUserInput(
          const Profile(), (input) => input.copyWith(text: 'two'));

      expect(flow.state.history, isEmpty);
    });

    test('the input can be updated while an action is in progress', () async {
      await flow.start(profile('one'));
      final gate = Completer<void>();
      final result = flow.run((scope) async => await gate.future);

      flow.updateUserInput(
          const Profile(), (input) => input.copyWith(text: 'typed'));
      gate.complete();
      await result;

      expect(flow.requireStep(const Profile()).userInput.text, 'typed');
    });

    test('an update does not touch the action error or the lifecycle',
        () async {
      await flow.start(profile('one'));
      await flow.run((scope) async => scope.fail('boom'));
      final error = flow.state.error;
      final lifecycle = flow.lifecycle;

      flow.updateUserInput(
          const Profile(), (input) => input.copyWith(text: 'two'));

      expect(flow.state.error, same(error));
      expect(flow.lifecycle, lifecycle);
    });
  });

  group('updateUserInput with a validator', () {
    test('runs the validator for the change', () async {
      await flow.start(toValidate(invalidInput));

      flow.updateUserInput(const ToValidate(), (_) => validInput);
      expect(flow.requireStep(const ToValidate()).validationResult, true);

      flow.updateUserInput(const ToValidate(), (_) => invalidInput);
      expect(flow.requireStep(const ToValidate()).validationResult, false);
    });

    test('passes the old and the new input and the old result to the validator',
        () async {
      final contexts = <ValidationContext<String, bool>>[];
      await flow.start(const ToValidate()(
          userInput: 'old',
          validationResult: true,
          validator: _Recording(contexts)));

      flow.updateUserInput(const ToValidate(), (_) => 'new');

      final context = contexts.single;
      expect(context.currentUserInput, 'old');
      expect(context.newUserInput, 'new');
      expect(context.currentValidationResult, true);
      expect(context.isFullValidation, isFalse);
      expect(context.flowState.currentStep.userInput, 'old');
    });

    test('a step without validator keeps its validation result', () async {
      await flow.start(profile('one', valid: true));

      flow.updateUserInput(
          const Profile(), (input) => input.copyWith(text: 'two'));

      expect(flow.requireStep(const Profile()).validationResult, true);
    });

    test('the validator is kept on the updated step', () async {
      await flow.start(toValidate(invalidInput));

      flow.updateUserInput(const ToValidate(), (_) => validInput);

      expect(
          flow.requireStep(const ToValidate()).validator, isA<EqualsValid>());
    });
  });
}

class _Recording extends UserInputValidator<String, bool> {
  const _Recording(this.contexts);

  final List<ValidationContext<String, bool>> contexts;

  @override
  bool validate(ValidationContext<String, bool> context) {
    contexts.add(context);
    return context.newUserInput.isNotEmpty;
  }
}
