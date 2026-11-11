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

  group('goBackTo(type)', () {
    test('when requested step type is not in history then exception is thrown',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      final thrown =
          await thrownInAction(flow, (scope) => scope.goBackTo(const Third()));

      expect(thrown, isA<ArgumentError>());
      expect(flow.state.history, [const First()(), const Second()()]);
    });

    test(
        'when requested step type is in history then flow is taken back to that step',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(third('payload', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      final result =
          await flow.run((scope) async => scope.goBackTo(const Third()));

      expect(result, completedWith(third('payload', 5)));
      expect(flow.state.history, [const First()(), third('payload', 5)]);
      expect(flow.state.currentStep, third('payload', 5));
    });

    test('when requested step type is last in history then flow is unchanged',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('payload', 5)));

      await inAction(flow, (scope) => scope.goBackTo(const Third()));

      expect(flow.state.history,
          [const First()(), const Second()(), third('payload', 5)]);
      expect(flow.state.currentStep, third('payload', 5));
    });

    test(
        'when there are multiple steps of the requested type then history is rolled back to the last step of that type',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('payload-1', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('payload-2', 10)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('payload-3', 15)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      await inAction(flow, (scope) => scope.goBackTo(const Third()));

      expect(flow.state.history, [
        const First()(),
        const Second()(),
        third('payload-1', 5),
        const Second()(),
        third('payload-2', 10),
        const Second()(),
        third('payload-3', 15),
      ]);
      expect(flow.state.currentStep, third('payload-3', 15));
    });

    test('with history disabled the step type is never found', () async {
      final noHistory = TestFlow(historyEnabled: false);
      await noHistory.start(const First()());

      final thrown = await thrownInAction(
          noHistory, (scope) => scope.goBackTo(const First()));

      expect(thrown, isA<ArgumentError>());
    });
  });

  group('goBackToStep(step)', () {
    test('when requested step is not in history then exception is thrown',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      final thrown = await thrownInAction(
          flow, (scope) => scope.goBackToStep(third('test', 5)));

      expect(thrown, isA<ArgumentError>());
      expect(flow.state.history, [const First()(), const Second()()]);
    });

    test('a step of the right type but with other contents is not found',
        () async {
      await flow.start(third('a', 1));
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      final thrown = await thrownInAction(
          flow, (scope) => scope.goBackToStep(third('a', 2)));

      expect(thrown, isA<ArgumentError>());
    });

    test(
        'when requested step is in history then flow is taken back to that step',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(third('a', 1)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(const Fourth()()));

      await inAction(flow, (scope) => scope.goBackToStep(third('a', 1)));

      expect(flow.state.history, [const First()(), third('a', 1)]);
      expect(flow.state.currentStep, third('a', 1));
    });

    test('when the step occurs several times the last occurrence wins',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(const Fourth()());
        scope.setStep(const Second()());
        scope.setStep(third('x', 1));
      });

      await inAction(flow, (scope) => scope.goBackToStep(const Second()()));

      expect(flow.state.history, [
        const First()(),
        const Second()(),
        const Fourth()(),
        const Second()(),
      ]);
    });
  });

  group('goBack()', () {
    test('goes back one step', () async {
      await flow.start(const First()());
      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('x', 1));
      });
      expect(flow.state.canGoBack, isTrue);

      final result = await flow.run((scope) async => scope.goBack());

      expect(result, completedWith(const Second()()));
      expect(flow.state.history, [const First()(), const Second()()]);
      expect(flow.state.currentStep, const Second()());
    });

    test('can step back to the first step and then canGoBack is false',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      await inAction(flow, (scope) => scope.goBack());

      expect(flow.state.currentStep, const First()());
      expect(flow.state.canGoBack, isFalse);
    });

    test('throws IllegalFlowStateException when there is no earlier step',
        () async {
      await flow.start(const First()());

      final thrown = await thrownInAction(flow, (scope) => scope.goBack());

      expect(thrown, isA<IllegalFlowStateException>());
      expect(flow.state.history, [const First()()]);
    });

    test('with history disabled there is nothing to go back to', () async {
      final noHistory = TestFlow(historyEnabled: false);
      await noHistory.start(const First()());
      await inAction(noHistory, (scope) => scope.setStep(const Second()()));
      expect(noHistory.state.canGoBack, isFalse);

      final thrown = await thrownInAction(noHistory, (scope) => scope.goBack());

      expect(thrown, isA<IllegalFlowStateException>());
      expect(noHistory.state.currentStep, const Second()());
    });

    test('the step we return to keeps the user input it had', () async {
      await flow.start(third('p', 0));
      flow.updateUserInput(const Third(), (_) => 42);
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      await inAction(flow, (scope) => scope.goBack());

      expect(flow.requireStep(const Third()).userInput, 42);
    });

    test(
        'going back and setting the same type again reuses the input of the step shown',
        () async {
      await flow.start(const First()());
      await inAction(flow, (scope) {
        scope.setStep(third('a', 1));
        scope.setStep(const Second()());
      });
      await inAction(flow, (scope) => scope.goBack());
      flow.updateUserInput(const Third(), (_) => 7);

      await inAction(flow, (scope) => scope.setStep(third('b', 99)));

      expect(flow.state.currentStep, third('b', 7));
      expect(flow.state.history, [const First()(), third('b', 7)]);
    });
  });

  group('FlowState.canGoBack', () {
    test('tracks the length of the history', () async {
      await flow.start(const First()());
      expect(flow.state.canGoBack, isFalse);

      await inAction(flow, (scope) => scope.setStep(const Second()()));
      expect(flow.state.canGoBack, isTrue);

      await inAction(flow, (scope) => scope.goBack());
      expect(flow.state.canGoBack, isFalse);
    });

    test('a replaced step of the same type does not add an entry', () async {
      await flow.start(third('a', 1));

      await inAction(flow, (scope) => scope.setStep(third('b', 2)));

      expect(flow.state.canGoBack, isFalse);
    });
  });
}
