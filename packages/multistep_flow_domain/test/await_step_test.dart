import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestFlow flow;

  setUp(() {
    flow = TestFlow(historyEnabled: true);
  });

  group('awaitStep', () {
    test('when requested step is reached then it is returned', () async {
      await flow.start(const First()());
      Step<void, void, void>? step;

      final awaited = flow.awaitStep(const Second()).then((s) => step = s);
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await awaited;

      expect(step, const Second()());
    });

    test('when requested step is not reached then it is suspended', () async {
      await flow.start(const First()());
      var completed = false;

      flow.awaitStep(const Second()).then((_) => completed = true);
      await pumpEventQueue();
      expect(completed, isFalse);

      await inAction(flow,
          (scope) => scope.setStep(const Third()(payload: 'p', userInput: 1)));
      await pumpEventQueue();
      expect(completed, isFalse);
    });

    test('when the requested step is already current it completes immediately',
        () async {
      await flow.start(const First()());

      final step = await flow.awaitStep(const First());

      expect(step, const First()());
    });

    test('when the flow is not started yet it waits for the start', () async {
      Step<void, void, void>? step;
      final awaited = flow.awaitStep(const First()).then((s) => step = s);
      await pumpEventQueue();
      expect(step, isNull);

      await flow.start(const First()());
      await awaited;

      expect(step, const First()());
    });

    test('any of several step types completes the wait', () async {
      await flow.start(const First()());
      final awaited = flow.awaitStep(const Fifth(), [const Sixth()]);

      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(
          flow,
          (scope) => scope
              .setStep(const Sixth()(payload: 'p', userInput: TextInput('t'))));

      final step = await awaited;
      expect(step, const Sixth()(payload: 'p', userInput: TextInput('t')));
      final String payload = step.payload;
      expect(payload, 'p');
    });

    test('completes with the version of the step current at the time',
        () async {
      await flow.start(const Third()(payload: 'p', userInput: 1));
      flow.updateUserInput(const Third(), (_) => 2);

      expect((await flow.awaitStep(const Third())).userInput, 2);
    });
  });
}
