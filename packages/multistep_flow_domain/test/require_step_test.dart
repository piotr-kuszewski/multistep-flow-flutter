import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestFlow flow;

  setUp(() {
    flow = TestFlow(historyEnabled: true);
  });

  group('requireStep', () {
    test(
        'when specific current step type is requested and it is current step then it is returned',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      final current = flow.requireStep(const Second());

      expect(current, const Second()());
    });

    test(
        'when specific current step type is requested and it is not current step then exception is thrown',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      expect(
          () => flow.requireStep(const First()), throwsA(isA<ArgumentError>()));
    });

    test(
        'when multiple step types are requested and one of them is current step then it is returned',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(
            const Fifth()(payload: 'payload', userInput: TextInput('a')));
      });

      final current = flow.requireStep(const Fifth(), [const Sixth()]);

      expect(current,
          const Fifth()(payload: 'payload', userInput: TextInput('a')));
      // The parts the requested types have in common are statically typed.
      final String payload = current.payload;
      final TextInput input = current.userInput;
      expect([payload, input.text], ['payload', 'a']);
    });

    test(
        'when none of multiple requested types is current then exception is thrown',
        () async {
      await flow.start(const First()());

      expect(() => flow.requireStep(const Fifth(), [const Sixth()]),
          throwsA(isA<ArgumentError>()));
    });

    test(
        'given flow is not started, requireStep throws IllegalFlowStateException',
        () {
      expect(() => flow.requireStep(const First()),
          throwsA(isA<IllegalFlowStateException>()));
    });

    test('requireStep reflects the user input updates', () async {
      await flow.start(const Third()(payload: 'p', userInput: 1));
      flow.updateUserInput(const Third(), (input) => input + 1);

      expect(flow.requireStep(const Third()).userInput, 2);
    });
  });

  group('stepOrNull', () {
    test('returns the current step when it matches', () async {
      await flow.start(const First()());

      expect(flow.stepOrNull(const First()), const First()());
    });

    test('returns null when another step is current', () async {
      await flow.start(const First()());

      expect(flow.stepOrNull(const Second()), isNull);
    });

    test('returns null when the flow is not started', () {
      expect(flow.stepOrNull(const First()), isNull);
    });

    test('accepts several step types', () async {
      await flow.start(const Sixth()(payload: 'p', userInput: TextInput('t')));

      expect(flow.stepOrNull(const Fifth(), [const Sixth()]),
          const Sixth()(payload: 'p', userInput: TextInput('t')));
    });
  });

  group('whenStep', () {
    test('runs the block with the current step and returns its value',
        () async {
      await flow.start(const Third()(payload: 'p', userInput: 3));

      final result = flow.whenStep(
          const Third(), (step) => '${step.payload}${step.userInput}');

      expect(result, 'p3');
    });

    test('does not run the block when another step is current', () async {
      await flow.start(const First()());
      var ran = false;

      final result = flow.whenStep(const Second(), (step) {
        ran = true;
        return 1;
      });

      expect(result, isNull);
      expect(ran, isFalse);
    });

    test('does not run the block when the flow is not started', () {
      var ran = false;

      flow.whenStep(const First(), (step) => ran = true);

      expect(ran, isFalse);
    });

    test('skips the block while an action is in progress by default', () async {
      await flow.start(const First()());
      final gate = Completer<void>();
      final result = flow.run((scope) async => await gate.future);
      var ran = 0;

      flow.whenStep(const First(), (step) => ran++);
      flow.whenStep(const First(), (step) => ran++,
          skipIfAnyOperationInProgress: false);

      expect(ran, 1);
      gate.complete();
      await result;
      flow.whenStep(const First(), (step) => ran++);
      expect(ran, 2);
    });
  });
}
