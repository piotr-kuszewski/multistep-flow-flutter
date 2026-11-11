import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late TestFlow flow;

  /// Subscribes to [stream] and collects its events until the test ends.
  List<T> collect<T>(Stream<T> stream) {
    final events = <T>[];
    final subscription = stream.listen(events.add);
    addTearDown(subscription.cancel);
    return events;
  }

  Step<String, int, void> third(String payload, int input) =>
      const Third()(payload: payload, userInput: input);

  setUp(() {
    flow = TestFlow(historyEnabled: true);
  });

  group('steps', () {
    test('when filtered step is not emitted then result stream is empty',
        () async {
      final collected = collect(flow.steps(const Second()));

      await flow.start(const First()());
      await pumpEventQueue();

      expect(collected, isEmpty);
    });

    test('when filtered step is emitted then result stream contains that step',
        () async {
      final collected = collect(flow.steps(const First()));

      await flow.start(const First()());
      await pumpEventQueue();

      expect(collected, [const First()()]);
    });

    test(
        'when multiple steps are emitted then result stream contains only requested step',
        () async {
      final collected = collect(flow.steps(const Second()));

      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('test', 5)));
      await inAction(flow, (scope) => scope.setStep(const Fourth()()));
      await pumpEventQueue();

      expect(collected, [const Second()()]);
    });

    test('the step that is current at subscription time is delivered first',
        () async {
      await flow.start(const First()());

      final collected = collect(flow.steps(const First()));
      await pumpEventQueue();

      expect(collected, [const First()()]);
    });

    test(
        'when filtered step was set multiple times then result stream contains all instances',
        () async {
      final collected = collect(flow.steps(const Second()));

      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('test', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(const Fourth()()));
      await pumpEventQueue();

      expect(collected, [const Second()(), const Second()()]);
    });

    test(
        'when multiple steps are requested then result stream contains all instances',
        () async {
      final collected = collect(flow.steps(const First(), [const Second()]));

      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('test', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(const Fourth()()));
      await pumpEventQueue();

      expect(collected, [const First()(), const Second()(), const Second()()]);
    });

    test(
        'when requested steps have common user input type then this type is available',
        () async {
      final collected = <Step<String, TextInput, void>>[];
      final subscription =
          flow.steps(const Fifth(), [const Sixth()]).listen(collected.add);
      addTearDown(subscription.cancel);

      await flow.start(const First()());
      await inAction(flow, (scope) {
        scope.setStep(const Second()());
        scope.setStep(third('payload-1', 5));
        scope.setStep(const Second()());
        scope.setStep(const Fourth()());
        scope.setStep(const Fifth()(
            payload: 'payload-2', userInput: TextInput('user-input-1')));
      });
      await inAction(
          flow,
          (scope) => scope.setStep(const Sixth()(
              payload: 'payload-3', userInput: TextInput('user-input-2'))));
      await pumpEventQueue();

      for (final step in collected) {
        expect(step.userInput.text, isNotEmpty);
        expect(step.payload, isNotEmpty);
      }
      expect(collected, [
        const Fifth()(
            payload: 'payload-2', userInput: TextInput('user-input-1')),
        const Sixth()(
            payload: 'payload-3', userInput: TextInput('user-input-2')),
      ]);
    });

    test(
        'when requested steps have common validation type then this type is available',
        () async {
      final collected = <Step<void, num, bool>>[];
      final subscription = flow.steps<void, num, bool>(
          const Seventh(), [const Eighth()]).listen(collected.add);
      addTearDown(subscription.cancel);

      await flow
          .start(const Seventh()(userInput: 5.0, validationResult: false));
      await inAction(
          flow,
          (scope) => scope
              .setStep(const Eighth()(userInput: 10, validationResult: false)));
      await inAction(flow, (scope) => scope.setStep(third('payload-1', 5)));
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await pumpEventQueue();

      expect(collected, [
        const Seventh()(userInput: 5.0, validationResult: false),
        const Eighth()(userInput: 10, validationResult: false),
      ]);
      expect(collected.map((s) => s.validationResult), [false, false]);
    });

    test('later versions of the same step (user input updates) are delivered',
        () async {
      final collected = collect(flow.steps(const Third()));

      await flow.start(third('p', 1));
      flow.updateUserInput(const Third(), (_) => 2);
      flow.updateUserInput(const Third(), (_) => 3);
      await pumpEventQueue();

      expect(collected.map((s) => s.userInput), [1, 2, 3]);
    });

    test('changes that leave the step as it was are not delivered twice',
        () async {
      final collected = collect(flow.steps(const First()));

      await flow.start(const First()());
      // Performing an action changes the state (currentAction) but not the step.
      await flow.run((scope) async {});
      await pumpEventQueue();

      expect(collected, [const First()()]);
    });

    test('steps arrive without skipping any intermediate step of the type',
        () async {
      final collected = collect(flow.steps(const Third()));

      await flow.start(third('a', 1));
      await inAction(flow, (scope) {
        scope.setStep(third('b', 2), reuseUserInput: false);
        scope.setStep(third('c', 3), reuseUserInput: false);
      });
      await pumpEventQueue();

      expect(collected.map((s) => s.payload), ['a', 'b', 'c']);
    });
  });

  group('states', () {
    test('emits nothing while the flow is not started', () async {
      final collected = collect(flow.states);
      await pumpEventQueue();

      expect(collected, isEmpty);
    });

    test('emits the state at subscription time first', () async {
      await flow.start(const First()());

      final collected = collect(flow.states);
      await pumpEventQueue();

      expect(collected, hasLength(1));
      expect(collected.single, same(flow.state));
    });

    test('emits each change of the flow including action progress', () async {
      final collected = collect(flow.states);

      await flow.start(const First()());
      await flow.run((scope) async {
        scope.setStep(const Second()());
      });
      await pumpEventQueue();

      expect(collected.map((s) => s.currentStep.type), [
        const First(), // started
        const First(), // action in progress
        const Second(), // step set, still in progress
        const Second(), // action finished
      ]);
      expect(collected.map((s) => s.isAnyOperationInProgress),
          [false, true, true, false]);
      expect(collected.last.history, [const First()(), const Second()()]);
    });

    test('only flow states with matching step types can be selected', () async {
      final collected = collect(
          flow.states.where((state) => state.currentType == const Third()));

      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await inAction(flow, (scope) => scope.setStep(third('payload', 5)));
      await inAction(flow, (scope) => scope.setStep(const Fourth()()));
      await pumpEventQueue();

      expect(collected.first.currentStep, third('payload', 5));
      expect(collected.first.history,
          [const First()(), const Second()(), third('payload', 5)]);
    });

    test('events are delivered asynchronously while state is always current',
        () async {
      final collected = collect(flow.states);
      await flow.start(const First()());

      expect(flow.state.currentStep, const First()());
      expect(collected, isEmpty);
      await pumpEventQueue();
      expect(collected, hasLength(1));
    });

    test('a second subscriber gets the current state and later changes',
        () async {
      await flow.start(const First()());
      final first = collect(flow.states);
      await pumpEventQueue();
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      final second = collect(flow.states);
      await pumpEventQueue();

      expect(second.first.currentStep, const Second()());
      expect(first.length, greaterThan(second.length));
      expect(first.last, second.last);
    });

    test('consecutive equal states are not repeated', () async {
      await flow.start(const First()());
      final collected = collect(flow.states);

      flow.clearError(); // nothing to clear: no change
      await pumpEventQueue();

      expect(collected, hasLength(1));
    });
  });

  group('stateChanges and lifecycleChanges', () {
    test('stateChanges starts with null for a flow that is not started',
        () async {
      final collected = collect(flow.stateChanges);
      await pumpEventQueue();
      await flow.start(const First()());
      await pumpEventQueue();

      expect(collected.first, isNull);
      expect(collected.last!.currentStep, const First()());
    });

    test('lifecycleChanges reports start and clear', () async {
      final collected = collect(flow.lifecycleChanges);

      await flow.start(const First()());
      await inAction(flow, (scope) => scope.setStep(const Second()()));
      await flow.clear();
      await pumpEventQueue();

      expect(collected.map((l) => l.runtimeType),
          [FlowNotInitialized, FlowStarted, FlowClearing, FlowNotInitialized]);
    });
  });
}
