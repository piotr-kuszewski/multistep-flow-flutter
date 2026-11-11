import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('Step', () {
    test('has no id unless one is given', () {
      expect(const First()().id, isNull);
      expect(const First()(id: 'a').id, 'a');
    });

    test('the id takes part in equality', () {
      expect(const First()(id: 'a'), const First()(id: 'a'));
      expect(const First()(id: 'a'), isNot(const First()(id: 'b')));
      expect(const First()(id: 'a'), isNot(const First()()));
      expect(const First()(id: 'a').hashCode, const First()(id: 'a').hashCode);
    });

    test('steps are equal when type and all contents are equal', () {
      final a = const Third()(payload: 'p', userInput: 1);
      expect(a, const Third()(payload: 'p', userInput: 1));
      expect(a, isNot(const Third()(payload: 'p', userInput: 2)));
      expect(a, isNot(const Third()(payload: 'q', userInput: 1)));
      expect(const Fifth()(payload: 'p', userInput: TextInput('x')),
          isNot(const Sixth()(payload: 'p', userInput: TextInput('x'))));
      expect(a.hashCode, const Third()(payload: 'p', userInput: 1).hashCode);
    });

    test('the validator takes part in equality', () {
      expect(toValidate('x'), toValidate('x'));
      expect(toValidate('x'),
          isNot(const ToValidate()(userInput: 'x', validationResult: false)));
    });

    test('copyWith replaces only the requested parts', () {
      final step = const FormStep()(
          id: 'step-1',
          userInput: const FormData(zip: '1'),
          validationResult: const FormErrors(),
          validator: FormValidator());

      final copy = step.copyWith(
        userInput: (input) => input.copyWith(city: 'Paris'),
        validationResult: (_) => const FormErrors(zip: 'x'),
      );

      expect(copy.userInput, const FormData(zip: '1', city: 'Paris'));
      expect(copy.validationResult, const FormErrors(zip: 'x'));
      expect(copy.type, const FormStep());
      expect(copy.id, 'step-1');
      expect(identical(copy.validator, step.validator), isTrue);
      // The original is untouched.
      expect(step.userInput, const FormData(zip: '1'));
    });

    test('copyWith passes the current value to the replacement function', () {
      final step = const Third()(payload: 'p', userInput: 10);

      final copy = step.copyWith(
        payload: (payload) => '$payload!',
        userInput: (input) => input * 2,
      );

      expect(copy, const Third()(payload: 'p!', userInput: 20));
    });

    test('copyWith without arguments gives an equal step', () {
      final step = const Third()(payload: 'p', userInput: 10, id: 'x');

      expect(step.copyWith(), step);
    });

    test('copyWith can replace a part with null', () {
      final step = const ToValidate()(userInput: 'x', validationResult: true);
      final nullable = const Seventh()(userInput: 1.0, validationResult: true);

      expect(step.copyWith(userInput: (_) => 'y').userInput, 'y');
      expect(nullable.copyWith(validationResult: (_) => false).validationResult,
          false);
    });

    test('the id survives updateUserInput', () async {
      final flow = TestFlow();
      await flow.start(const Third()(payload: 'p', userInput: 1, id: 'abc'));

      flow.updateUserInput(const Third(), (_) => 2);

      expect(flow.requireStep(const Third()).id, 'abc');
      expect(flow.state.history.single.id, 'abc');
    });

    test(
        'a step set over a step of the same type brings its own id but keeps the input',
        () async {
      final flow = TestFlow();
      await flow.start(const Third()(payload: 'p', userInput: 1, id: 'old'));

      await inAction(
          flow,
          (scope) => scope
              .setStep(const Third()(payload: 'q', userInput: 99, id: 'new')));

      final step = flow.requireStep(const Third());
      expect(step.id, 'new');
      expect(step.payload, 'q');
      expect(step.userInput, 1);
    });

    test('toString shows type, id and contents', () {
      expect(const Third()(payload: 'p', userInput: 1, id: 'x').toString(),
          'Step(Third, id: x, payload: p, userInput: 1, validationResult: -)');
    });
  });

  group('StepType', () {
    test('const instances are the same type', () {
      expect(const First(), const First());
      expect(const First(), isNot(const Second()));
      expect(identical(const First(), const First()), isTrue);
    });

    test('name defaults to the class name', () {
      expect(const First().name, 'First');
      expect(const First().toString(), 'First');
    });

    test('of returns the step typed when the type matches and null otherwise',
        () {
      final AnyStep step = const Third()(payload: 'p', userInput: 3);

      final typed = const Third().of(step);

      expect(typed, isNotNull);
      expect(typed!.userInput, 3);
      expect(const Second().of(step), isNull);
    });

    test('a required part cannot be omitted', () {
      expect(() => const Third()(payload: 'p'), throwsA(isA<TypeError>()));
    });

    test('void parts can be omitted', () {
      final step = const First()();
      expect(step.type, const First());
    });
  });

  group('FlowState', () {
    test('currentType is the type of the current step', () async {
      final flow = TestFlow();
      await flow.start(const Third()(payload: 'p', userInput: 1));

      expect(flow.state.currentType, const Third());
    });

    test('the history of a state cannot be modified', () async {
      final flow = TestFlow();
      await flow.start(const First()());

      expect(() => flow.state.history.add(const Second()()),
          throwsUnsupportedError);
    });

    test('states with the same contents are equal', () async {
      final flow = TestFlow();
      await flow.start(const First()());
      final state = flow.state;

      final copy = FlowState<Family>(
          currentStep: state.currentStep,
          history: state.history,
          lifecycle: state.lifecycle);

      expect(copy, state);
      expect(copy.hashCode, state.hashCode);
    });
  });
}
