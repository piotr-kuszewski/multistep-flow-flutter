import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestFlow flow;

  Step<String, int, void> third(String payload, int input) =>
      const Third()(payload: payload, userInput: input);

  setUp(() {
    flow = TestFlow(historyEnabled: true);
  });

  group('stepFromHistory', () {
    test('when requested step is in history then it is returned', () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(third('Payload', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      final step = flow.stepFromHistory(const Third());

      expect(step, third('Payload', 5));
      final String payload = step.payload;
      expect(payload, 'Payload');
    });

    test('when requested step is not in history then exception is thrown',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      expect(() => flow.stepFromHistory(const Third()),
          throwsA(isA<ArgumentError>()));
    });

    test(
        'when multiple steps of the same type are present in history then last one is returned',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(third('first', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('last', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      expect(flow.stepFromHistory(const Third()), third('last', 5));
    });

    test('when history is disabled then exception is thrown', () async {
      final noHistory = TestFlow(historyEnabled: false);
      await noHistory.start(const First()());
      await inAction(noHistory, (scope) => scope.setStep(third('first', 5)));
      await inAction(noHistory, (scope) => scope.setStep(const Second()()));

      expect(() => noHistory.stepFromHistory(const Third()),
          throwsA(isA<ArgumentError>()));
    });

    test('the current step is part of the history', () async {
      await flow.start(third('p', 1));

      expect(flow.stepFromHistory(const Third()), third('p', 1));
    });

    test('several step types: the most recent of any of them wins', () async {
      await flow.start(const Fifth()(payload: 'a', userInput: TextInput('1')));
      await inAction(flow, (scope) {
        scope.setStep(const Sixth()(payload: 'b', userInput: TextInput('2')));
        scope.setStep(const Second()());
      });

      final step = flow.stepFromHistory(const Fifth(), [const Sixth()]);

      expect(step, const Sixth()(payload: 'b', userInput: TextInput('2')));
    });

    test('the step from history reflects input updated before leaving it',
        () async {
      await flow.start(third('p', 1));
      flow.updateUserInput(const Third(), (_) => 9);
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      expect(flow.stepFromHistory(const Third()).userInput, 9);
    });

    test('given flow is not started, throws IllegalFlowStateException', () {
      expect(() => flow.stepFromHistory(const Third()),
          throwsA(isA<IllegalFlowStateException>()));
    });
  });
}
