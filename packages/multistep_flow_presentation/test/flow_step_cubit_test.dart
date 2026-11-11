import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

/// A step type with a validation result, outside the sealed test family.
final class Checked extends StepType<void, String, String?> {
  const Checked();
}

class NotEmpty extends UserInputValidator<String, String?> {
  const NotEmpty();

  @override
  String? validate(ValidationContext<String, String?> context) =>
      context.newUserInput.isEmpty ? 'required' : null;
}

FlowStepCubit<void, String, void> cubitA(MultiStepFlow<AnyStepType> flow) =>
    FlowStepCubit<void, String, void>(flow: flow, type: const StepA());

void main() {
  late TestFlow flow;

  setUp(() => flow = TestFlow());

  group('initial state', () {
    test('is current, idle and enabled when the step is the current one',
        () async {
      await flow.start(const StepA()(userInput: 'x'));

      final cubit = cubitA(flow);
      addTearDown(cubit.close);

      expect(cubit.state.isCurrent, isTrue);
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.isEnabled, isTrue);
      expect(cubit.state.userInput, 'x');
      expect(cubit.state.step, flow.state.currentStep);
    });

    test('is not current when the step is only in the history', () async {
      await flow.start(const StepA()(userInput: 'x'));
      await goTo(flow, const StepB()(userInput: 'y'));

      final cubit = cubitA(flow);
      addTearDown(cubit.close);

      expect(cubit.state.isCurrent, isFalse);
      expect(cubit.state.isEnabled, isFalse);
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.userInput, 'x');
    });

    test('throws StateError when the flow is not started', () {
      expect(() => cubitA(flow), throwsStateError);
    });

    test('throws when the step is neither current nor in the history',
        () async {
      await flow.start(const StepB()(userInput: 'y'));

      expect(() => cubitA(flow), throwsArgumentError);
    });
  });

  group('mirroring the flow', () {
    test('follows updates of its step', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);

      flow.updateUserInput(const StepA(), (_) => 'changed');
      await pumpEventQueue();

      expect(cubit.state.userInput, 'changed');
      expect(cubit.state.step, flow.state.currentStep);
    });

    test('follows the payload change of the same step type', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);

      await flow.run((scope) async => scope
          .setStep(const StepA()(userInput: 'server'), reuseUserInput: false));
      await pumpEventQueue();

      expect(cubit.state.userInput, 'server');
      expect(cubit.state.isCurrent, isTrue);
    });

    test('isBusy is true during an action and false afterwards', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      final gate = Completer<void>();

      final running = flow.run((scope) => gate.future);
      await pumpEventQueue();

      expect(cubit.state.isBusy, isTrue);
      expect(cubit.state.isEnabled, isFalse);
      expect(cubit.state.isCurrent, isTrue);

      gate.complete();
      await running;
      await pumpEventQueue();

      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.isEnabled, isTrue);
    });
  });

  group('updateInput', () {
    test('updates the flow and its own state synchronously', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);

      cubit.updateInput((current) => '$current!');

      expect(flow.state.currentStep.userInput, 'x!');
      expect(cubit.state.userInput, 'x!');
      expect(flow.state.history.last.userInput, 'x!');
    });

    test('runs the validator of the step', () async {
      final open = MultiStepFlow<AnyStepType>();
      await open.start(const Checked()(
        userInput: 'abc',
        validator: const NotEmpty(),
      ));
      final cubit = FlowStepCubit<void, String, String?>(
          flow: open, type: const Checked());
      addTearDown(cubit.close);
      expect(cubit.state.validationResult, isNull);

      cubit.updateInput((_) => '');

      expect(cubit.state.validationResult, 'required');
      expect(open.state.currentStep.validationResult, 'required');

      cubit.updateInput((_) => 'ok');

      expect(cubit.state.validationResult, isNull);
    });

    test('is ignored while an action is in progress', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      final gate = Completer<void>();
      final running = flow.run((scope) => gate.future);
      await pumpEventQueue();

      cubit.updateInput((_) => 'ignored');

      expect(flow.state.currentStep.userInput, 'x');
      expect(cubit.state.userInput, 'x');

      gate.complete();
      await running;
    });

    test('is ignored when the step is not current', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      await goTo(flow, const StepB()(userInput: 'y'));
      await pumpEventQueue();

      cubit.updateInput((_) => 'ignored');

      expect(flow.state.currentStep.userInput, 'y');
      expect(flow.state.history.first.userInput, 'x');
      expect(cubit.state.userInput, 'x');
    });
  });

  group('when the flow moves on', () {
    test('the cubit is no longer current and keeps the last seen step',
        () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      cubit.updateInput((_) => 'typed');

      await goTo(flow, const StepB()(userInput: 'y'));
      await pumpEventQueue();

      expect(cubit.state.isCurrent, isFalse);
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.isEnabled, isFalse);
      expect(cubit.state.userInput, 'typed');
    });

    test('is not busy while another step is busy', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      await goTo(flow, const StepB()(userInput: 'y'));
      final gate = Completer<void>();

      final running = flow.run((scope) => gate.future);
      await pumpEventQueue();

      expect(cubit.state.isBusy, isFalse);

      gate.complete();
      await running;
    });

    test('goBack makes the cubit current again', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      cubit.updateInput((_) => 'typed');
      await goTo(flow, const StepB()(userInput: 'y'));
      await pumpEventQueue();
      expect(cubit.state.isCurrent, isFalse);

      await flow.run((scope) async => scope.goBack());
      await pumpEventQueue();

      expect(cubit.state.isCurrent, isTrue);
      expect(cubit.state.isEnabled, isTrue);
      expect(cubit.state.userInput, 'typed');
      cubit.updateInput((_) => 'again');
      expect(flow.state.currentStep.userInput, 'again');
    });

    test('a cubit created from the history becomes current on goBack',
        () async {
      await flow.start(const StepA()(userInput: 'x'));
      await goTo(flow, const StepB()(userInput: 'y'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      expect(cubit.state.isCurrent, isFalse);

      await flow.run((scope) async => scope.goBack());
      await pumpEventQueue();

      expect(cubit.state.isCurrent, isTrue);
    });

    test('clearing the flow makes the cubit not current and keeps the step',
        () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);

      await flow.clear();
      await pumpEventQueue();

      expect(flow.stateOrNull, isNull);
      expect(cubit.state.isCurrent, isFalse);
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.userInput, 'x');
    });
  });

  group('act', () {
    test('runs the body and returns its result when current and idle',
        () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      var runs = 0;

      final result = await cubit.act(() async {
        runs++;
        return 42;
      });

      expect(result, 42);
      expect(runs, 1);
    });

    test('can perform a flow action', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);

      final result = await cubit.act(() => flow
          .run((scope) async => scope.setStep(const StepB()(userInput: 'y'))));

      expect(result, isA<ActionCompleted>());
      expect(flow.state.currentStep.type, const StepB());
      expect(cubit.state.isCurrent, isFalse);
    });

    test('returns null and skips the body while busy', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      final gate = Completer<void>();
      final running = flow.run((scope) => gate.future);
      var runs = 0;

      final result = await cubit.act(() async {
        runs++;
        return 1;
      });

      expect(result, isNull);
      expect(runs, 0);

      gate.complete();
      await running;
    });

    test('returns null and skips the body when the step is not current',
        () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      await goTo(flow, const StepB()(userInput: 'y'));
      var runs = 0;

      final result = await cubit.act(() async {
        runs++;
        return 1;
      });

      expect(result, isNull);
      expect(runs, 0);
    });

    test('a double tap runs the action once', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      addTearDown(cubit.close);
      final gate = Completer<void>();
      var runs = 0;
      Future<ActionResult> tap() => flow.run((scope) async {
            runs++;
            await gate.future;
          });

      final first = cubit.act(tap);
      await pumpEventQueue();
      final second = await cubit.act(tap);
      gate.complete();
      await first;

      expect(second, isNull);
      expect(runs, 1);
    });
  });

  group('close', () {
    test('does not emit after close', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      final emitted = <FlowStepState<void, String, void>>[];
      final subscription = cubit.stream.listen(emitted.add);
      await cubit.close();

      flow.updateUserInput(const StepA(), (_) => 'later');
      await goTo(flow, const StepB()(userInput: 'y'));
      await pumpEventQueue();
      cubit.updateInput((_) => 'ignored');

      expect(emitted, isEmpty);
      expect(cubit.isClosed, isTrue);
      await subscription.cancel();
    });

    test('act after close does not throw', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final cubit = cubitA(flow);
      await cubit.close();

      final result = await cubit.act(() async => 1);

      expect(result, 1);
    });
  });

  group('FlowStepState', () {
    test('equal states are equal', () async {
      await flow.start(const StepA()(userInput: 'x'));
      final a = cubitA(flow);
      final b = cubitA(flow);
      addTearDown(a.close);
      addTearDown(b.close);

      expect(a.state, b.state);
      expect(a.state.hashCode, b.state.hashCode);
    });
  });
}
